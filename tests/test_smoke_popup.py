"""Portable checks for preview isolation, fixture limits, and failure reporting."""

from datetime import datetime, timezone
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import xml.etree.ElementTree as ET

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import smoke_popup as smoke
from smoke import catalogs, fixture_cli
from smoke.fixture_cli import response, usage


FIXTURE_TIME = datetime(2026, 9, 1, tzinfo=timezone.utc)


class SmokePopupTests(unittest.TestCase):
    def test_blocked_fixture_exits_when_the_preview_closes_its_pipe(self):
        command = [sys.executable, fixture_cli.__file__, "usage", "--provider", "codex",
                   "--format", "json", "--json-only"]
        reader, writer = os.pipe()
        os.close(reader)
        with os.fdopen(writer, "wb") as output:
            subprocess.run(command, stdout=output, start_new_session=True, timeout=3, check=True,
                           env={"CODEXBAR_SMOKE_SCENARIO": "loading"})

    def test_restart_fixture_cannot_respond_before_the_longest_preview_deadline(self):
        for scenario in ("loading", "usage-cache-restart"):
            with self.subTest(scenario=scenario), patch.dict(os.environ, {
                "CODEXBAR_SMOKE_SCENARIO": scenario, "CODEXBAR_SMOKE_RESTART": "1"
            }), patch.object(sys, "argv", ["codexbar", "usage", "--provider", "codex",
                                          "--format", "json", "--json-only"]), \
                    patch.object(fixture_cli.select, "poll") as poll, patch("builtins.print") as output:
                wait = poll.return_value.poll
                wait.return_value = []
                fixture_cli.main()
                self.assertGreater(wait.call_args.args[0], fixture_cli.MAX_SCENARIO_TIMEOUT_SECONDS * 1000)
                output.assert_called_once()

    def test_opengl_preview_does_not_inherit_the_host_renderer(self):
        for renderer in ("software", "opengl"):
            with self.subTest(renderer=renderer), tempfile.TemporaryDirectory() as temporary:
                with patch.dict(os.environ, {"QT_QUICK_BACKEND": "host", "QSG_RHI_BACKEND": "host"}):
                    env = smoke.preview_environment(Path(temporary), "panel-minimal", renderer)
                if renderer == "opengl":
                    self.assertNotIn("QT_QUICK_BACKEND", env)
                    self.assertEqual(env["QSG_RHI_BACKEND"], "opengl")
                else:
                    self.assertEqual(env["QT_QUICK_BACKEND"], "software")
                    self.assertNotIn("QSG_RHI_BACKEND", env)

    def test_environment_drops_host_config_credentials_and_session_bus(self):
        with tempfile.TemporaryDirectory() as temporary, patch.dict(os.environ, {
            "CODEXBAR_CONFIG": "/host/config.json", "XDG_DATA_HOME": "/host/data",
            "DBUS_SESSION_BUS_ADDRESS": "host-bus", "OPENAI_API_KEY": "synthetic-test-value",
            "QML_IMPORT_PATH": "/host/imports", "WAYLAND_DISPLAY": "wayland-test",
            "LANGUAGE": "unknown", "LANG": "unknown", "LC_ALL": "unknown",
        }, clear=True):
            work = Path(temporary)
            env = smoke.preview_environment(work, "normal")
            self.assertEqual(env["CODEXBAR_CONFIG"], str(work / "config/codexbar/config.json"))
            self.assertEqual(env["XDG_DATA_HOME"], str(work / "data"))
            self.assertEqual(env["WAYLAND_DISPLAY"], "wayland-test")
            self.assertEqual(env["LANG"], "C.UTF-8")
            self.assertNotIn("LANGUAGE", env)
            for key in ("DBUS_SESSION_BUS_ADDRESS", "OPENAI_API_KEY", "QML_IMPORT_PATH"):
                self.assertNotIn(key, env)

    def test_localized_previews_use_explicit_language_and_locale(self):
        for language, locale in smoke.LOCALES.items():
            with self.subTest(language=language), tempfile.TemporaryDirectory() as temporary:
                env = smoke.preview_environment(Path(temporary), "localization-" + language)
                self.assertEqual(env["LANG"], locale)
                self.assertEqual(env["LC_ALL"], locale)
                self.assertEqual(env["LANGUAGE"], language)

    def test_staging_uses_separate_id_and_safe_defaults_without_changing_sources(self):
        sources = ("contents/ui/main.qml", "contents/config/main.xml", "metadata.json")
        before = {name: (smoke.ROOT / name).read_bytes() for name in sources}
        with tempfile.TemporaryDirectory(prefix="smoke with spaces '") as temporary:
            work = Path(temporary)
            smoke.preview_environment(work, "normal")
            image = work / 'capture "quoted".png'
            smoke.stage_applet(work, "normal", image)
            helper = work / "data/plasma/plasmoids" / smoke.APPLET_ID / "scripts/ai-insights.py"
            runtime = work / "runtime"
            runtime.mkdir(mode=0o700)
            helper_env = {**os.environ, "TMPDIR": str(work), "XDG_RUNTIME_DIR": str(runtime)}
            prepared = subprocess.run([sys.executable, str(helper), "--action", "prepare"],
                                      capture_output=True, text=True, check=True, timeout=10,
                                      env=helper_env)
            request = json.loads(prepared.stdout)
            self.assertEqual(request["status"], "ready")
            self.assertTrue(Path(request["path"]).is_relative_to(runtime))
            subprocess.run([sys.executable, str(helper), "--action", "discard", "--request", request["request"]],
                           check=True, capture_output=True, timeout=10, env=helper_env)
            package = work / "data/plasma/plasmoids" / smoke.APPLET_ID
            self.assertEqual(json.loads((package / "metadata.json").read_text())["KPlugin"]["Id"], smoke.APPLET_ID)
            for language in smoke.LOCALES:
                self.assertTrue((package / "contents/locale" / language / "LC_MESSAGES"
                                 / ("plasma_applet_" + smoke.APPLET_ID + ".mo")).is_file())
            tree = ET.parse(package / "contents/config/main.xml")
            ns = {"k": "http://www.kde.org/standards/kcfg/1.0"}
            values = {entry.attrib["name"]: entry.find("k:default", ns).text
                      for entry in tree.findall(".//k:entry", ns)}
            self.assertEqual(values["commandPath"], str(work / "codexbar-fixture"))
            for key in ("enableNotifications", "updateChecksEnabled", "autoUpdateEnabled",
                        "updateNotificationsEnabled"):
                self.assertEqual(values[key], "false")
            self.assertIn(json.dumps(str(image)), (package / "contents/ui/main.qml").read_text())
        self.assertEqual(before, {name: (smoke.ROOT / name).read_bytes() for name in sources})

    def test_previews_validate_once_and_receive_independent_catalogs(self):
        catalogs.preview_catalogs.cache_clear()
        self.addCleanup(catalogs.preview_catalogs.cache_clear)
        with patch.object(catalogs, "compile_catalogs", wraps=catalogs.compile_catalogs) as compile_once:
            for index in range(2):
                with tempfile.TemporaryDirectory() as temporary:
                    work = Path(temporary)
                    smoke.preview_environment(work, "normal")
                    smoke.stage_applet(work, "normal", work / "capture.png")
                    locale = work / "data/plasma/plasmoids" / smoke.APPLET_ID / "contents/locale"
                    files = sorted(locale.rglob("*.mo"))
                    self.assertEqual(len(files), len(smoke.LOCALES))
                    actual = {path.relative_to(locale): path.read_bytes() for path in files}
                    if index == 0:
                        expected = actual
                        files[0].write_bytes(b"corrupted by the first preview")
                    else:
                        self.assertEqual(actual, expected)
            compile_once.assert_called_once()

    def test_missing_cli_preview_uses_a_nonexistent_isolated_command(self):
        with tempfile.TemporaryDirectory() as temporary:
            work = Path(temporary)
            smoke.preview_environment(work, "cli-missing")
            smoke.stage_applet(work, "cli-missing", work / "capture.png")
            tree = ET.parse(work / "data/plasma/plasmoids" / smoke.APPLET_ID / "contents/config/main.xml")
            ns = {"k": "http://www.kde.org/standards/kcfg/1.0"}
            command = tree.find(".//k:entry[@name='commandPath']/k:default", ns).text
            self.assertEqual(command, str(work / "codexbar-not-installed"))
            self.assertFalse(Path(command).exists())

    def test_wayland_only_preview_selects_a_graphical_backend(self):
        for display in (None, ""):
            host = {"WAYLAND_DISPLAY": "wayland-test", "QT_QPA_PLATFORM": "offscreen"}
            if display is not None:
                host["DISPLAY"] = display
            with self.subTest(display=display), tempfile.TemporaryDirectory() as temporary:
                with patch.dict(os.environ, host, clear=True):
                    env = smoke.preview_environment(Path(temporary), "normal")
                self.assertEqual(env.get("QT_QPA_PLATFORM"), "wayland")

    def test_x11_available_preview_keeps_qt_platform_autodetection(self):
        for wayland_display in (None, "wayland-test"):
            host = {"DISPLAY": ":1", "QT_QPA_PLATFORM": "offscreen"}
            if wayland_display is not None:
                host["WAYLAND_DISPLAY"] = wayland_display
            with self.subTest(wayland_display=wayland_display), tempfile.TemporaryDirectory() as temporary:
                with patch.dict(os.environ, host, clear=True):
                    env = smoke.preview_environment(Path(temporary), "normal")
                self.assertNotIn("QT_QPA_PLATFORM", env)

    def test_partial_failure_preserves_healthy_usage(self):
        healthy = usage("codex", "partial-error", FIXTURE_TIME)
        failed = usage("claude", "partial-error", FIXTURE_TIME)
        self.assertEqual(healthy["usage"]["primary"]["usedPercent"], 43)
        self.assertNotIn("error", healthy)
        self.assertIn("error", failed)
        self.assertNotIn("usage", failed)

    def test_setup_and_error_fixtures_do_not_invent_provider_data(self):
        command = ["config", "providers", "--format", "json", "--json-only"]
        self.assertEqual(response(command, "empty-providers", FIXTURE_TIME), [])
        with self.assertRaisesRegex(ValueError, "Synthetic connection failure"):
            response(command, "usage-error", FIXTURE_TIME)

    def test_fixture_refuses_commands_outside_the_preview_contract(self):
        for args in (["config", "set-api-key"], ["usage", "--provider", "unexpected"], []):
            with self.subTest(args=args), self.assertRaisesRegex(ValueError, "unsupported"):
                response(args, "normal", FIXTURE_TIME)

    def test_project_fixture_changes_totals_with_the_requested_range(self):
        command = ["cost", "--format", "json", "--json-only", "--days"]
        month = response(command + ["30"], "project-costs", FIXTURE_TIME)[0]
        range_month = response(command + ["30"], "project-range", FIXTURE_TIME)[0]
        self.assertEqual(range_month["historyDays"], 30)
        self.assertEqual(range_month["projects"][0]["totalCost"], 5.5)
        week = response(command + ["7"], "project-range", FIXTURE_TIME)[0]
        self.assertEqual(month["projects"][0]["totalCost"], 5.5)
        self.assertEqual(week["projects"][0]["totalCost"], 2.75)
        self.assertEqual(week["historyDays"], 7)
        self.assertNotIn("totalCost", month["projects"][2])
        self.assertEqual(month["projects"][3]["totalCost"], 0)
        self.assertNotIn("projects", response(command + ["30"], "normal", FIXTURE_TIME)[0])

    def test_readme_history_covers_the_range_with_consistent_totals(self):
        command = ["cost", "--format", "json", "--json-only", "--days"]
        month = response(command + ["30"], "readme-spend", FIXTURE_TIME)
        for days in (7, 30, 90):
            snapshots = response(command + [str(days)], "readme-spend", FIXTURE_TIME)
            self.assertEqual([item["provider"] for item in snapshots], ["codex", "claude"])
            for snapshot, month_snapshot in zip(snapshots, month):
                with self.subTest(days=days, provider=snapshot["provider"]):
                    daily = snapshot["daily"]
                    self.assertEqual(len({day["date"] for day in daily}), days)
                    self.assertEqual(daily[-1]["date"], FIXTURE_TIME.date().isoformat())
                    self.assertGreater(len({day["totalCost"] for day in daily}), 1)
                    self.assertAlmostEqual(snapshot["totals"]["totalCost"],
                                           sum(day["totalCost"] for day in daily))
                    self.assertEqual(snapshot["totals"]["totalTokens"],
                                     sum(day["totalTokens"] for day in daily))
                    self.assertEqual(snapshot["sessionCostUSD"], daily[-1]["totalCost"])
                    self.assertEqual(snapshot["sessionTokens"], daily[-1]["totalTokens"])
                    shared_days = min(days, 30)
                    self.assertEqual(daily[-shared_days:], month_snapshot["daily"][-shared_days:])

    def test_qml_failure_wins_even_if_capture_marker_is_present(self):
        for error in ("TypeError: synthetic failure",
                      "QML ProjectCostSection: Qt Quick Layouts: Detected recursive rearrange. Aborting after two iterations.",
                      "QJSValue::call() failed: cannot call function with argument created in a different engine"):
            with self.subTest(error=error), tempfile.TemporaryDirectory() as temporary:
                work = Path(temporary)
                command = [sys.executable, "-c", f"print({('SMOKE_CAPTURED:normal' + chr(10) + error)!r}, flush=True)"]
                with self.assertRaisesRegex(RuntimeError, "QML or fixture error"):
                    smoke.run_preview(command, {}, work, work / "preview.log", "normal", 2)

    def test_early_exit_cannot_be_reported_as_a_pass(self):
        for code in (0, 17):
            with self.subTest(code=code), tempfile.TemporaryDirectory() as temporary:
                work = Path(temporary)
                with self.assertRaisesRegex(RuntimeError, rf"exited before capture \(exit code {code}\)"):
                    smoke.run_preview([sys.executable, "-c", f"raise SystemExit({code})"],
                                      {}, work, work / "preview.log", "normal", 2)

    def test_timeout_stops_delayed_child_processes(self):
        with tempfile.TemporaryDirectory() as temporary:
            work = Path(temporary)
            command = [sys.executable, "-c",
                       "import subprocess, sys, time; "
                       "subprocess.Popen([sys.executable, '-c', "
                       "\"import time; from pathlib import Path; time.sleep(0.7); Path('leaked').touch()\"]); "
                       "time.sleep(5)"]
            with self.assertRaisesRegex(RuntimeError, "Timed out"):
                smoke.run_preview(command, {}, work, work / "preview.log", "normal", 0.2)
            subprocess.run([sys.executable, "-c", "import time; time.sleep(0.8)"], check=True)
            self.assertFalse((work / "leaked").exists())


if __name__ == "__main__":
    unittest.main()

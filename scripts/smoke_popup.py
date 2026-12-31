#!/usr/bin/env python3
"""Run the real applet in plasmawindowed with isolated synthetic CLI data."""

import argparse
import configparser
import io
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET

from smoke.fixture_cli import MAX_SCENARIO_TIMEOUT_SECONDS, SCENARIOS
from compile_translations import compile_catalogs

ROOT = Path(__file__).resolve().parent.parent
APPLET_ID = "app.codexbar.smoke"
LOCALES = {"it": "it_IT.UTF-8", "fr": "fr_FR.UTF-8", "de": "de_DE.UTF-8", "es": "es_ES.UTF-8",
           "pt_BR": "pt_BR.UTF-8"}
QML_ERRORS = re.compile(
    r"ReferenceError|TypeError|SyntaxError|RangeError|SMOKE_FAILED|"
    r"is not a type|is not installed|Error loading QML|"
    r"Cannot assign|Unable to assign|Binding loop detected|Detected recursive rearrange|"
    r"QJSValue::call\(\) failed", re.IGNORECASE
)


def preview_environment(work, scenario, renderer="software", language=None):
    # Do not inherit CLI credentials, config overrides, Qt import paths, or the
    # desktop session bus. Keep only access to the existing display socket.
    env = {key: os.environ[key] for key in
           ("DISPLAY", "WAYLAND_DISPLAY", "XDG_RUNTIME_DIR", "XAUTHORITY") if key in os.environ}
    env.update(PATH="/usr/bin:/bin", LANG="C.UTF-8", LC_ALL="C.UTF-8", TZ="UTC",
               XDG_CONFIG_HOME=str(work / "config"), XDG_DATA_HOME=str(work / "data"),
               XDG_CACHE_HOME=str(work / "cache"), XDG_STATE_HOME=str(work / "state"),
               XDG_CONFIG_DIRS=str(work / "system-config"), XDG_DATA_DIRS="/usr/local/share:/usr/share",
               CODEXBAR_CONFIG=str(work / "config/codexbar/config.json"),
               CODEXBAR_SMOKE_SCENARIO=scenario, CODEXBAR_SMOKE_SOURCE_STATE=str(work / "source-state.json"),
               QT_QUICK_BACKEND="software",
               QT_FORCE_STDERR_LOGGING="1", XDG_CURRENT_DESKTOP="KDE",
               QT_QPA_PLATFORMTHEME="kde", QT_QUICK_CONTROLS_STYLE="org.kde.desktop")
    if renderer == "opengl":
        # Kirigami's icon masking needs the scene graph to render its colors.
        env.pop("QT_QUICK_BACKEND")
        env["QSG_RHI_BACKEND"] = "opengl"
    if scenario.startswith("localization-"):
        language = scenario.removeprefix("localization-")
    if language:
        env.update(LANG=LOCALES[language], LC_ALL=LOCALES[language], LANGUAGE=language)
    if scenario == "ai-insights-it":
        # Italian interface with C numeric, time, and money formats.
        env.pop("LC_ALL")
        env.update(LANG=LOCALES["it"], LANGUAGE="it", LC_NUMERIC="C.UTF-8", LC_TIME="C.UTF-8",
                   LC_MONETARY="C.UTF-8")
    elif scenario == "ai-insights-mismatch":
        # Qt.locale() follows LANGUAGE here while gettext ignores it under a C
        # locale, so the two disagree; the insight must match the displayed text.
        env.pop("LC_ALL")
        env.update(LANG="C.UTF-8", LANGUAGE="it")
    # Qt builds can default to xcb even with WAYLAND_DISPLAY set. Select the
    # available backend when X11 is absent without inheriting host Qt overrides.
    if env.get("WAYLAND_DISPLAY") and not env.get("DISPLAY"):
        env["QT_QPA_PLATFORM"] = "wayland"
    for name in ("config", "data", "cache", "state", "system-config"):
        (work / name).mkdir()
    return env


def apply_palette(work, theme):
    """Append a Breeze color scheme to the isolated kdeglobals."""
    palette = configparser.ConfigParser()
    palette.optionxform = str
    name = "BreezeDark" if theme == "dark" else "BreezeLight"
    if not palette.read("/usr/share/color-schemes/" + name + ".colors"):
        raise RuntimeError("Missing " + name + " color scheme")
    for section in list(palette.sections()):
        if not section.startswith(("Colors:", "ColorEffects:")):
            palette.remove_section(section)
    colors = io.StringIO()
    palette.write(colors)
    with (work / "config/kdeglobals").open("a") as config:
        config.write("\n" + colors.getvalue())


def stage_applet(work, scenario, image_path, theme=None):
    """Stage an isolated applet and synthetic capture fixture without changing sources."""
    package = work / "data/plasma/plasmoids" / APPLET_ID
    package.mkdir(parents=True)
    shutil.copytree(ROOT / "contents", package / "contents")
    if scenario.startswith("share-usage"):
        # Native window roots lack a QML engine on some supported Qt versions.
        # Capture a QML-owned background containing the unchanged content/footer.
        share_path = package / "contents/ui/components/ShareUsageWindow.qml"
        share_source = share_path.read_text()
        share_path.write_text(share_source.replace(
            "id: window\n", """id: window
    background: Rectangle {
        color: window.color
        Component.onCompleted: {
            window.contentItem.parent = this;
            window.footer.parent = this;
        }
    }
""", 1))
    metadata = json.loads((ROOT / "metadata.json").read_text())
    metadata["KPlugin"].update(Id=APPLET_ID, Name="CodexBar smoke test")
    (package / "metadata.json").write_text(json.dumps(metadata, indent=2) + "\n")
    compile_catalogs(package / "contents/locale", applet_id=APPLET_ID)

    # Every scenario gets the synthetic AI helper, so no smoke run can reach a
    # real AI service or the desktop wallet even if the feature is enabled.
    (package / "scripts").mkdir()
    shutil.copyfile(ROOT / "scripts/smoke/fixture_ai_insights.py", package / "scripts/ai-insights.py")
    (package / "scripts/lib").mkdir(exist_ok=True)
    shutil.copyfile(ROOT / "scripts/lib/ai_insights_input.py", package / "scripts/lib/ai_insights_input.py")

    shutil.copyfile(ROOT / "scripts/smoke/fixture_support_report.py", package / "scripts/collect-support-report.py")

    fixture_cli = work / "codexbar-fixture"
    fixture_source = (ROOT / "scripts/smoke/fixture_cli.py").read_text()
    fixture_cli.write_text("#!" + sys.executable + "\n" + fixture_source.split("\n", 1)[1])
    fixture_cli.chmod(0o700)
    shutil.copyfile(ROOT / "scripts/smoke/fixture_managed_cli.py", package / "scripts/manage-cli.py")
    shutil.copyfile(fixture_cli, package / "scripts/fixture-cli")
    # Change defaults before the QML engine creates bindings or runs startup
    # handlers. Disabling effects after Component.onCompleted would be too late.
    config_path = package / "contents/config/main.xml"
    ns = {"k": "http://www.kde.org/standards/kcfg/1.0"}
    ET.register_namespace("", ns["k"])
    config = ET.parse(config_path)
    defaults = {"commandPath": str(fixture_cli), "refreshInterval": "0",
                "enableNotifications": "false", "updateChecksEnabled": "false",
                "autoUpdateEnabled": "false", "updateNotificationsEnabled": "false"}
    if scenario in ("cli-missing", "cli-setup", "cli-setup-unusable"):
        defaults["commandPath"] = str(work / "codexbar-not-installed")
    if scenario.startswith("identified-"):
        defaults.update(identifiedTokensEnabled="true", identifiedTokensSshHost="build@host",
                        identifiedTokensHistoryDays="7")
        if scenario == "identified-only":
            defaults["costUsageEnabled"] = "false"
    if scenario.startswith("ai-insights"):
        defaults.update(aiInsightsEnabled="true", aiInsightsModel="fixture-model")
    defaults.update({"ai-insights-no-history": {
        "costUsageEnabled": "false", "identifiedTokensEnabled": "false"}}.get(scenario, {}))
    for key, value in defaults.items():
        entry = config.find(f".//k:entry[@name='{key}']/k:default", ns)
        if entry is None:
            raise RuntimeError(f"Missing smoke configuration entry: {key}")
        entry.text = value
    config.write(config_path, encoding="utf-8", xml_declaration=True)

    ui = package / "contents/ui"
    capture_source = "PopupScrollProbe.qml" if scenario in ("popup-scroll", "popup-scroll-large") else "Capture.qml"
    shutil.copyfile(ROOT / "scripts/smoke" / capture_source, ui / "SmokeCapture.qml")
    shutil.copyfile(ROOT / "scripts/smoke/SettingsPreview.qml", ui / "SettingsPreview.qml")
    main_path = ui / "main.qml"
    main = main_path.read_text().rstrip()
    if scenario.startswith("panel-vertical"):
        # plasmawindowed has no panel containment. Supply its form-factor input
        # while exercising the unchanged compact renderer and applet adapters.
        expression = "Plasmoid.formFactor === PlasmaCore.Types.Vertical"
        if expression not in main:
            raise RuntimeError("Missing vertical panel adapter")
        main = main.replace(expression, "true")
    if not main.endswith("}"):
        raise RuntimeError("Cannot attach capture to the applet root")
    # The capture alone follows private lifecycle state for synthetic clock probes;
    # the production controller and its read-only API stay unchanged.
    main_path.write_text(main[:-1] + "\n    SmokeCapture {\n        applet: root\n"
                        + "        usageLifecycle: usageController.children[0]\n"
                        + "        cacheRestart: false\n"
                        + "        scenario: " + json.dumps(scenario) + "\n"
                        + "        imagePath: " + json.dumps(str(image_path)) + "\n    }\n}\n")
    # Stable default typography; long-text exercises the same doubled text size
    # used in the existing visual review, and narrow settings pages use 130%
    # text, without changing the desktop settings.
    size = 20 if scenario in ("long-text", "project-long-text", "provider-header-large", "popup-scroll-large") else 10
    if scenario.startswith(("settings-", "usage-analysis")) and scenario.endswith("-narrow"):
        size = 13
    (work / "config/kdeglobals").write_text(
        f"[General]\nfont=Noto Sans,{size},-1,5,50,0,0,0,0,0\n"
        f"smallestReadableFont=Noto Sans,{size - 2},-1,5,50,0,0,0,0,0\n"
        "[Icons]\nTheme=breeze\n")
    # README and share-usage captures always use Breeze Dark; others follow --theme.
    if scenario.startswith("readme-") or scenario == "share-usage":
        apply_palette(work, "dark")
    elif theme:
        apply_palette(work, theme)


def stop_preview(process):
    # Stop the whole preview group even when plasmawindowed exited first.
    try:
        os.killpg(process.pid, signal.SIGTERM)
        process.wait(timeout=2)
    except ProcessLookupError:
        pass
    except subprocess.TimeoutExpired:
        pass
    finally:
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        process.wait()


def run_preview(command, env, work, log_path, scenario, timeout):
    marker = "SMOKE_CAPTURED:" + scenario
    with log_path.open("w") as log:
        process = subprocess.Popen(command, env=env, cwd=work, stdout=log,
                                   stderr=subprocess.STDOUT, start_new_session=True)
        try:
            deadline = time.monotonic() + timeout
            while time.monotonic() < deadline:
                output = log_path.read_text(errors="replace")
                if QML_ERRORS.search(output):
                    raise RuntimeError("QML or fixture error; see " + str(log_path))
                if marker in output:
                    break
                if process.poll() is not None:
                    raise RuntimeError(f"Preview exited before capture (exit code {process.returncode}); see {log_path}")
                time.sleep(0.1)
            else:
                raise RuntimeError("Timed out waiting for the scenario; see " + str(log_path))
        finally:
            stop_preview(process)
    if QML_ERRORS.search(log_path.read_text(errors="replace")):
        raise RuntimeError("QML or fixture error; see " + str(log_path))


def argument_parser():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--scenario", choices=("all",) + SCENARIOS, default="all")
    parser.add_argument("--output", type=Path, help="New artifact directory; default: dist/smoke/run-*")
    parser.add_argument("--timeout", type=int, default=30,
                        help=f"Seconds per scenario, 1–{MAX_SCENARIO_TIMEOUT_SECONDS}")
    parser.add_argument("--renderer", choices=("software", "opengl"), default="software",
                        help="Use opengl for visual review of masked provider icons")
    parser.add_argument("--theme", choices=("light", "dark"),
                        help="Apply a Breeze color scheme; default: the toolkit palette")
    parser.add_argument("--language", choices=tuple(LOCALES),
                        help="Run every selected scenario in this translation")
    return parser


def main():
    parser = argument_parser()
    args = parser.parse_args()
    if not 1 <= args.timeout <= MAX_SCENARIO_TIMEOUT_SECONDS:
        parser.error(f"--timeout must be between 1 and {MAX_SCENARIO_TIMEOUT_SECONDS}")
    if not os.environ.get("DISPLAY") and not os.environ.get("WAYLAND_DISPLAY"):
        parser.error("A graphical Plasma session is required (DISPLAY or WAYLAND_DISPLAY).")
    for tool in ("plasmawindowed", "dbus-run-session"):
        if not shutil.which(tool):
            parser.error(f"Required command not found: {tool}")
    output = output_directory(parser, args)
    scenarios = SCENARIOS if args.scenario == "all" else (args.scenario,)
    print(f"Smoke artifacts: {output}", flush=True)
    results = run_scenarios(scenarios, output, args)
    (output / "results.json").write_text(json.dumps(results, indent=2) + "\n")
    return 0 if all(result["passed"] for result in results) else 1


def output_directory(parser, args):
    if args.output:
        output = args.output.resolve()
        if output.exists():
            parser.error("--output must name a new directory; existing artifacts are never overwritten")
        output.mkdir(parents=True, exist_ok=False)
    else:
        parent = ROOT / "dist/smoke"
        parent.mkdir(parents=True, exist_ok=True)
        output = Path(tempfile.mkdtemp(prefix="run-", dir=parent))
    return output


def capture_scenario(scenario, output, args):
    with tempfile.TemporaryDirectory(prefix="codexbar-smoke-") as temporary:
        work = Path(temporary)
        env = preview_environment(work, scenario, args.renderer, args.language)
        image_path = output / (scenario + ".png")
        stage_applet(work, scenario, image_path, args.theme)
        command = [shutil.which("dbus-run-session"), "--", shutil.which("plasmawindowed"), APPLET_ID]
        run_preview(command, env, work, output / (scenario + ".log"), scenario, args.timeout)
        if scenario == "usage-cache-restart":
            shutil.copyfile(image_path, output / (scenario + "-before.png"))
            main_path = work / "data/plasma/plasmoids" / APPLET_ID / "contents/ui/main.qml"
            staged_main = main_path.read_text()
            if staged_main.count("cacheRestart: false") != 1:
                raise RuntimeError("usage-cache-restart fixture lost its staged marker")
            main_path.write_text(staged_main.replace("cacheRestart: false", "cacheRestart: true"))
            env["CODEXBAR_SMOKE_RESTART"] = "1"
            image_path.unlink()
            run_preview(command, env, work, output / (scenario + "-restarted.log"), scenario, args.timeout)
        if not image_path.is_file() or image_path.read_bytes()[:8] != b"\x89PNG\r\n\x1a\n":
            raise RuntimeError("Missing or invalid screenshot")


def run_scenarios(scenarios, output, args):
    results = []
    for scenario in scenarios:
        started = time.monotonic()
        try:
            capture_scenario(scenario, output, args)
            elapsed = round(time.monotonic() - started, 3)
            results.append({"scenario": scenario, "passed": True, "seconds": elapsed})
            print(f"PASS {scenario} ({elapsed:.3f}s)", flush=True)
        except (OSError, RuntimeError, ValueError, subprocess.CalledProcessError) as error:
            results.append({"scenario": scenario, "passed": False, "error": str(error),
                            "seconds": round(time.monotonic() - started, 3)})
            print(f"FAIL {scenario}: {error}", file=sys.stderr, flush=True)
    return results


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, lambda signum, frame: sys.exit(128 + signum))
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(130)

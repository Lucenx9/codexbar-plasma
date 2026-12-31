"""Offline release checks, provenance and bounded executable probes."""
import http.client
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
SPEC = importlib.util.spec_from_file_location("cli_update", Path(__file__).resolve().parents[1] / "scripts/lib/cli_release.py")
cli = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(cli)


def release(tag="v0.62.0"):
    return dict(tag_name=tag, draft=False, prerelease=False, html_url=cli.RELEASE_PREFIX + tag)

CLI_UPDATE_WIRING_QML = """import QtQuick
import QtTest
import "SOURCE_URL/controllers" as Controllers
TestCase {
    name: "CliUpdateNotificationWiring"

    QtObject {
        id: root
        property bool enableNotifications: true
        property alias pendingUpdateReleaseUrls: updateNotifications.pendingUpdateReleaseUrls
        property var sentNotifications: []
        property int sentSerial: 0

        property QtObject plasmoid: QtObject {
            property QtObject configuration: QtObject {
                property bool updateNotificationsEnabled: true
                property string lastNotifiedUpdateVersion: ""
                property bool cliUpdateNotificationsEnabled: true
                property string cliUpdateLastNotifiedVersion: ""
            }
        }

        function sendPlasmaNotification(title, body, urgency, actionLabel, onStarted) {
            sentSerial += 1
            var source = "source-" + sentSerial
            sentNotifications = sentNotifications.concat([{
                actionLabel: actionLabel
            }])
            if (onStarted) onStarted(source)
            return source
        }

        SOURCE_HANDLER
    }

    Controllers.UpdateNotificationsController {
        id: updateNotifications
        configuration: root.plasmoid.configuration
        enableNotifications: root.enableNotifications
        dispatcher: ({ send: root.sendPlasmaNotification })
    }
    function i18n(text, first) { return text.replace("%1", first === undefined ? "%1" : first); }

    function init() {
        root.enableNotifications = true
        root.pendingUpdateReleaseUrls = ({})
        root.sentNotifications = []
        root.sentSerial = 0
        root.plasmoid.configuration.cliUpdateNotificationsEnabled = true
        root.plasmoid.configuration.cliUpdateLastNotifiedVersion = ""
    }

    function test_trustedReleaseUrlIsActionableAndEnqueued() {
        root.onUpdateAvailable("0.62.0", "https://github.com/steipete/CodexBar/releases/tag/v0.62.0")
        compare(root.sentNotifications.length, 1)
        compare(root.sentNotifications[0].actionLabel, "Open release page")
        compare(root.plasmoid.configuration.cliUpdateLastNotifiedVersion, "0.62.0")
        compare(root.pendingUpdateReleaseUrls["source-1"], "https://github.com/steipete/CodexBar/releases/tag/v0.62.0")
    }

    function test_untrustedOrEmptyReleaseUrlStaysNonActionable() {
        root.onUpdateAvailable("0.63.0", "")
        compare(root.sentNotifications.length, 1)
        compare(root.sentNotifications[0].actionLabel, "")
        compare(root.plasmoid.configuration.cliUpdateLastNotifiedVersion, "0.63.0")
        compare(Object.keys(root.pendingUpdateReleaseUrls).length, 0)

        root.onUpdateAvailable("0.64.0", "https://example.com/releases/tag/v0.64.0")
        compare(root.sentNotifications.length, 2)
        compare(root.sentNotifications[1].actionLabel, "")
        compare(root.plasmoid.configuration.cliUpdateLastNotifiedVersion, "0.64.0")
        compare(Object.keys(root.pendingUpdateReleaseUrls).length, 0)
    }

    function test_disabledOrDuplicateNotificationsAreSkipped() {
        root.enableNotifications = false
        root.onUpdateAvailable("0.65.0", "https://github.com/steipete/CodexBar/releases/tag/v0.65.0")
        compare(root.sentNotifications.length, 0)

        root.enableNotifications = true
        root.plasmoid.configuration.cliUpdateNotificationsEnabled = false
        root.onUpdateAvailable("0.65.0", "https://github.com/steipete/CodexBar/releases/tag/v0.65.0")
        compare(root.sentNotifications.length, 0)

        root.plasmoid.configuration.cliUpdateNotificationsEnabled = true
        root.plasmoid.configuration.cliUpdateLastNotifiedVersion = "0.65.0"
        root.onUpdateAvailable("0.65.0", "https://github.com/steipete/CodexBar/releases/tag/v0.65.0")
        compare(root.sentNotifications.length, 0)
    }
}
"""



class CliUpdateTests(unittest.TestCase):
    def test_version_comparison(self):
        for version, expected in [("0.9.0", "available"), ("0.62.0", "current"),
                                  ("0.100.0", "current"), ("0.62.0-beta.1", "uncomparable"),
                                  ("", "uncomparable")]:
            with self.subTest(version=version):
                result = cli.compare_release({"version": version}, release())
                self.assertEqual(result["status"], expected)

    def test_invalid_release(self):
        for value in [[], None, {}, release("v01.2.3"), release("v1.2.3-beta"),
                      {**release(), "draft": True}, {**release(), "prerelease": True},
                      {**release(), "html_url": "https://example.test"}]:
            with self.subTest(value=value), self.assertRaises(ValueError):
                cli.compare_release({"version": "0.60.4"}, value)

    def test_local_probe_and_argument_quoting(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "cli ' $(touch nope)"
            path.write_text('#!/bin/sh\n[ "$1" = --version ] || exit 1\nprintf "CodexBar 0.60.4\\r\\n"\n')
            path.chmod(0o700)
            with patch.object(cli, "installation_manager", return_value="external"), \
                    patch.object(cli, "latest_release") as remote:
                result = cli.check(str(path), local_only=True)
            remote.assert_not_called()
            self.assertEqual(result["version"], "0.60.4")
            self.assertEqual(result["path"], str(path.resolve()))

    def test_probe_reports_canonical_path_through_symlinked_dir(self):
        with tempfile.TemporaryDirectory() as directory:
            real = Path(directory) / "real"
            real.mkdir()
            target = real / "codexbar"
            target.write_text('#!/bin/sh\nprintf "CodexBar 0.60.4\\n"\n')
            target.chmod(0o700)
            linked = Path(directory) / "linked"
            linked.symlink_to(real, target_is_directory=True)
            with patch.object(cli, "installation_manager", return_value="external"), \
                    patch.object(cli.shutil, "which", return_value=str(linked / "codexbar")):
                result = cli.local_record("codexbar")
            self.assertEqual(result["status"], "local")
            self.assertEqual(result["path"], str(target.resolve()))

    def test_missing_does_not_fetch(self):
        with patch.object(cli.shutil, "which", return_value=None), patch.object(cli, "latest_release") as remote:
            self.assertEqual(cli.check("missing")["status"], "missing")
            remote.assert_not_called()

    def test_unidentified_installation_does_not_fetch(self):
        record = dict(status="unknown", version="", path="/usr/bin/codexbar", manager="external")
        with patch.object(cli, "local_record", return_value=dict(record)), \
                patch.object(cli, "latest_release") as remote:
            self.assertEqual(cli.check("codexbar")["status"], "unknown")
            remote.assert_not_called()

    def test_network_failure_preserves_local_facts(self):
        record = dict(status="local", version="0.60.4", path="/usr/bin/codexbar", manager="pacman")
        for failure in (OSError, http.client.IncompleteRead(b"")):
            with self.subTest(failure=failure), \
                    patch.object(cli, "local_record", return_value=dict(record)), \
                    patch.object(cli, "latest_release", side_effect=failure):
                result = cli.check("codexbar")
            self.assertEqual(result["status"], "network_error")
            self.assertEqual(result["manager"], "pacman")
            self.assertEqual(result["version"], "0.60.4")

    def test_package_owner_is_not_called_aur(self):
        with patch.object(cli.shutil, "which", side_effect=lambda name: "/usr/bin/" + name), \
                patch.object(cli, "bounded_command", return_value=(0, "codexbar-cli")) as command:
            self.assertEqual(cli.installation_manager("/usr/bin/codexbar"), "pacman")
            command.assert_called_once_with(["/usr/bin/pacman", "-Qqo", "/usr/bin/codexbar"])

    def test_local_helper_skips_only_requested_package_queries(self):
        helper = Path(__file__).resolve().parents[1] / "scripts/check-cli-update.py"
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name, output in (("codexbar", "CodexBar 0.60.4"), ("pacman", "codexbar-cli")):
                tool = root / name
                tool.write_text(f'#!/bin/sh\necho "{name} $1" >> "$XDG_DATA_HOME/calls"\necho "{output}"\n')
                tool.chmod(0o700)
            args = [sys.executable, str(helper), "--command", "codexbar", "--local-only"]
            env = {**os.environ, "PATH": directory, "XDG_DATA_HOME": directory}
            normal = json.loads(subprocess.check_output(args, env=env))
            self.assertEqual(normal["manager"], "pacman")
            self.assertEqual(normal["status"], "local")
            skipped = json.loads(subprocess.check_output([*args, "--skip-package-lookup"], env=env))
            self.assertEqual(skipped, {**normal, "manager": "external"})
            self.assertEqual((root / "calls").read_text().splitlines(),
                             ["pacman -Qqo", "codexbar --version", "codexbar --version"])

    def test_automatic_check_still_validates_the_banner_before_fetching(self):
        with patch.object(cli.shutil, "which", return_value="/usr/bin/codexbar"), \
                patch.object(cli, "bounded_command", side_effect=[(0, "wrapper"), (0, "CodexBar 0.60.4")]) as run, \
                patch.object(cli, "latest_release", return_value=release()) as remote:
            self.assertEqual(cli.check("codexbar", skip_package_lookup=True)["status"], "unknown")
            remote.assert_not_called()
            self.assertEqual(cli.check("codexbar", skip_package_lookup=True)["status"], "available")
            remote.assert_called_once_with()
            self.assertEqual(run.call_count, 2)

    def test_unknown_origin_is_external(self):
        with patch.object(cli.shutil, "which", return_value=None):
            self.assertEqual(cli.installation_manager("/opt/custom-cli"), "external")

    def test_output_and_time_limits(self):
        with self.assertRaises(ValueError):
            cli.bounded_command(["python3", "-c", "print('x' * 20000)"])
        with self.assertRaises(ValueError):
            cli.bounded_command(["sleep", "5"], seconds=0.05)

    def test_dpkg_ownership_and_symlink_target(self):
        with patch.object(cli.shutil, "which", side_effect=lambda name: "/bin/dpkg-query" if name == "dpkg-query" else None), \
                patch.object(cli.os.path, "realpath", return_value="/opt/cli"), \
                patch.object(cli, "bounded_command", side_effect=[(1, ""), (0, "package: /opt/cli")]):
            self.assertEqual(cli.installation_manager("/usr/local/bin/codexbar"), "dpkg")

    def test_unrecognized_banner_is_not_displayed(self):
        with patch.object(cli.shutil, "which", return_value="/usr/bin/codexbar"), \
                patch.object(cli, "installation_manager", return_value="external"), \
                patch.object(cli, "bounded_command", return_value=(0, "private wrapper diagnostics")):
            result = cli.local_record("codexbar")
        self.assertEqual(result["status"], "unknown")
        self.assertEqual(result["version"], "")
        self.assertNotIn("private", str(result))

    def test_homebrew_requires_formula_receipt(self):
        with tempfile.TemporaryDirectory() as directory:
            formula = Path(directory) / "Cellar/codexbar/0.62.0"
            formula.mkdir(parents=True)
            with patch.object(cli.shutil, "which", side_effect=lambda name: "/bin/brew" if name == "brew" else None), \
                    patch.object(cli, "bounded_command", return_value=(0, str(formula))):
                self.assertEqual(cli.installation_manager(str(formula / "bin/codexbar")), "external")
                (formula / "INSTALL_RECEIPT.json").write_text('{}')
                self.assertEqual(cli.installation_manager(str(formula / "bin/codexbar")), "homebrew")
                self.assertEqual(cli.installation_manager("/opt/other/codexbar"), "external")

    def test_release_reads_are_bounded_and_do_not_redirect(self):
        from unittest.mock import MagicMock
        opener = MagicMock()
        opener.open.return_value.__enter__.return_value.read.return_value = b'x' * (1024 * 1024 + 1)
        with patch.object(cli.urllib.request, "build_opener", return_value=opener), self.assertRaises(ValueError):
            cli.latest_release()
        opener.open.return_value.__enter__.return_value.read.assert_called_once_with(1024 * 1024 + 1)
        request = opener.open.call_args.args[0]
        self.assertEqual(request.full_url, cli.RELEASE_API)
        self.assertIsNone(cli.NoRedirect().redirect_request(None, None, 302, "", {}, "https://example.test"))

    def test_notification_and_settings_ownership(self):
        root = Path(__file__).resolve().parents[1]
        main = (root / "contents/ui/main.qml").read_text()
        controller = main.split("Controllers.CliUpdateController {", 1)[1].split("Controllers.WidgetUpdateController {", 1)[0]
        self.assertIn("skipPackageLookup: true", controller)
        self.assertIn("updateNotifications.notifyAvailableCliUpdate(version, releaseUrl, managedSelected)", controller)
        owner = (root / "contents/ui/controllers/UpdateNotificationsController.qml").read_text()
        for guard in ("!enableNotifications", "cliUpdateNotificationsEnabled === false",
                      "cliUpdateLastNotifiedVersion === version", "UpdateNotificationState.usableSource(sourceName)",
                      "UpdateNotificationState.safeReleaseUrl(releaseUrl)"):
            self.assertIn(guard, owner)
        for page in ("configGeneral.qml", "configDiagnostics.qml"):
            text = (root / "contents/ui" / page).read_text()
            self.assertNotIn("cfg_cliUpdateLastCheck", text)
            self.assertNotIn("cfg_cliUpdateLastNotifiedVersion", text)

    def test_cli_update_notification_wiring(self):
        root = Path(__file__).resolve().parents[1]
        main = (root / "contents/ui/main.qml").read_text()
        controller = main.split("Controllers.CliUpdateController {", 1)[1].split("Controllers.WidgetUpdateController {", 1)[0]
        match = re.search(r"onUpdateAvailable:\s*function\s*\(([^)]*)\)\s*\{", controller)
        self.assertIsNotNone(match)
        depth = 1
        index = match.end()
        while index < len(controller) and depth > 0:
            if controller[index] == "{":
                depth += 1
            elif controller[index] == "}":
                depth -= 1
            index += 1
        self.assertEqual(depth, 0)
        body = controller[match.end():index - 1]
        handler = f"function onUpdateAvailable({match.group(1)}) {{{body}}}".replace("Plasmoid.", "root.plasmoid.")

        qml = CLI_UPDATE_WIRING_QML.replace("SOURCE_URL", (root / "contents/ui").as_uri()).replace("SOURCE_HANDLER", handler)
        with tempfile.TemporaryDirectory(prefix="cli-notif-") as temporary:
            fixture = Path(temporary) / "tst_cli_notif.qml"
            fixture.write_text(qml, encoding="utf-8")
            result = subprocess.run(
                [os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
                env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
                capture_output=True, text=True, timeout=30
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

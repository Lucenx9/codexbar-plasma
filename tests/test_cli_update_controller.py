"""Exercise the shared release/Versions process owner without network requests."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
QML = '''import QtQuick
import QtTest
TestCase {
    id: testCase
    name: "CliUpdateController"
    property var subject: null
    function i18n(text, first, second) {
        return text.replace("%1", first === undefined ? "%1" : first)
                   .replace("%2", second === undefined ? "%2" : second)
    }
    SignalSpy { id: available; target: subject; signalName: "updateAvailable" }
    SignalSpy { id: succeeded; target: subject; signalName: "checkedRelease" }
    function create(options) {
        var factory = Qt.createComponent("CONTROLLER");
        if (factory.status === Component.Error && /module "org\\.kde\\.[^"]+" is not installed/.test(factory.errorString())) {
            skip("CliUpdateController needs the optional KDE QML modules");
            return null;
        }
        compare(factory.status, Component.Ready, factory.errorString());
        subject = createTemporaryObject(factory, testCase, Object.assign({scriptUrl: "FIXTURE", commandPath: "normal"}, options || {}));
        verify(subject !== null);
        available.clear(); succeeded.clear();
        return subject;
    }
    function test_exitStatusValidation_data() {
        return [{tag: "numeric-zero", code: 0, success: true},
                {tag: "string-zero", code: "0", success: true},
                {tag: "padded-zero", code: " 0 ", success: true},
                {tag: "nonzero", code: 1, success: false},
                {tag: "missing", code: undefined, success: false},
                {tag: "null", code: null, success: false},
                {tag: "false", code: false, success: false},
                {tag: "empty", code: "", success: false},
                {tag: "blank", code: " ", success: false},
                {tag: "array", code: [], success: false},
                {tag: "array-zero", code: [0], success: false},
                {tag: "decimal-string", code: "0.0", success: false}];
    }
    function test_exitStatusValidation(data) {
        var updater = create(); if (!updater) return;
        updater.activeSource = "synthetic-exit-status";

        updater.accept(updater.activeSource, {"exit code": data.code, stdout: JSON.stringify({status: "available", version: "0.60.4", latest: "0.62.0", tag: "v0.62.0"})});
        compare(updater.result.status, data.success ? "available" : "error");
        compare(updater.busy, false);
        compare(succeeded.count, data.success ? 1 : 0);
        compare(available.count, data.success ? 1 : 0);
        compare(updater.forceNextCheck, !data.success);
    }
    function test_blankPathDoesNotUsePathExecutable() {
        var updater = create({commandPath: "   "}); if (!updater) return;
        updater.checkNow();
        verify(!updater.busy);
        verify(updater.checked);
        compare(updater.result.status, "missing");
        compare(updater.result.path, "");
        compare(available.count, 0);
        compare(succeeded.count, 0);
    }
    function test_manualAndLocalChecks() {
        var updater = create(); if (!updater) return;
        wait(50); verify(!updater.busy);
        updater.checkNow(); updater.checkNow();
        verify(updater.busy);
        tryCompare(succeeded, "count", 1);
        compare(available.count, 1);
        compare(updater.result.manager, "pacman");
        updater.localOnly = true;
        updater.checkNow();
        tryCompare(updater, "busy", false);
        compare(updater.result.status, "local");
        compare(updater.result.manager, "pacman");
        compare(available.count, 1);
    }
    function test_skipPackageLookupIsIndependentOfLocalMode() {
        var updater = create({skipPackageLookup: true, automaticChecks: true});
        if (!updater) return;
        tryCompare(available, "count", 1);
        compare(updater.result.manager, "external");
        updater.localOnly = true;
        updater.checkNow();
        tryCompare(updater, "busy", false);
        compare(updater.result.status, "local");
        compare(updater.result.manager, "external");
    }
    function test_recentCheckAndRetarget() {
        var updater = create({automaticChecks: true, lastCheck: new Date().toISOString()});
        if (!updater) return;
        wait(100); verify(!updater.busy); compare(succeeded.count, 0);
        updater.commandPath = "changed";
        tryCompare(succeeded, "count", 1);
        updater.checkIfDue(); wait(50); verify(!updater.busy);
    }
    function test_interruptedRetargetResumesDespitePreviousCommandTimestamp() {
        var updater = create({automaticChecks: true, lastCheck: new Date().toISOString()});
        if (!updater) return;
        updater.commandPath = "changed";
        tryCompare(updater, "busy", true);
        updater.automaticChecks = false;
        verify(!updater.busy);
        compare(succeeded.count, 0);

        updater.automaticChecks = true;
        tryCompare(succeeded, "count", 1);
        compare(available.count, 1);
        updater.checkIfDue();
        verify(!updater.busy);
    }
    function test_clockRollbackResumesChecks_data() {
        return [{tag: "successful-check", command: "normal", status: "available"},
                {tag: "failed-check", command: "network", status: "network_error"}];
    }
    function test_clockRollbackResumesChecks(data) {
        var updater = create({automaticChecks: true, commandPath: data.command});
        if (!updater) return;
        tryCompare(updater, "checked", true);
        compare(updater.result.status, data.status);
        updater.checkIfDue();
        verify(!updater.busy, "A recent check should respect its cooldown");

        // Model a 24-hour correction by moving the recorded wall-clock times
        // forward relative to the controller's current clock.
        var dayMs = 24 * 60 * 60 * 1000;
        updater.retryAfter += dayMs;
        if (updater.completedCheck.length > 0)
            updater.completedCheck = new Date(Date.parse(updater.completedCheck) + dayMs).toISOString();

        updater.checkIfDue();
        verify(updater.busy, "A wall-clock rollback should allow a new release check");
        tryCompare(updater, "busy", false);
        compare(updater.result.status, data.status);
    }
    function test_disabledRetiresAndIgnoresLateReplies() {
        var updater = create({automaticChecks: true}); if (!updater) return;
        tryCompare(updater, "busy", true);
        var source = updater.activeSource;
        updater.automaticChecks = false;
        verify(!updater.busy);
        updater.accept(source, {"exit code": 0, stdout: '{}'});
        compare(updater.checked, false);
        wait(300); compare(available.count, 0);
        updater.checkNow(); tryCompare(succeeded, "count", 1);
    }
    function test_timeoutThenRecovery() {
        var updater = create(); if (!updater) return;
        updater.checkNow();
        var oldSource = updater.activeSource;
        findChild(updater, "cliUpdateDeadline").triggered();
        verify(!updater.busy); verify(updater.checked);
        compare(updater.result.status, "error");
        updater.checkNow();
        updater.accept(oldSource, {"exit code": 0, stdout: '{}'});
        verify(updater.busy);
        tryCompare(succeeded, "count", 1);
    }
    // Diagnostics names the General page; General itself hosts the managed
    // CLI controls and must point to that section instead of to itself.
    function test_managedGuidanceNamesTheOwningSection() {
        var updater = create({commandPath: "managed"}); if (!updater) return;
        updater.checkNow(); tryCompare(succeeded, "count", 1);
        compare(updater.result.manager, "managed");
        compare(updater.guidanceText,
            "Managed by this widget. Install updates or restore the previous version in General.");
        compare(available.signalArguments[0][2], true);
        updater.managedControlsOnPage = true;
        compare(updater.guidanceText,
            "Managed by this widget. Install updates or restore the previous version in Managed CLI below.");
    }
    function test_managedAliasRequiresLauncherSelection() {
        var updater = create({commandPath: "alias"}); if (!updater) return;
        updater.checkNow(); tryCompare(available, "count", 1);
        compare(available.signalArguments[0][2], false);
        compare(updater.result.manager, "managed");
        compare(updater.guidanceText, "Managed by this widget. Choose “Use managed CLI” in General to enable updates and rollback.");
    }
    function test_invalidOutputDoesNotNotify() {
        var updater = create({commandPath: "bad"}); if (!updater) return;
        updater.checkNow(); tryCompare(updater, "checked", true);
        compare(updater.result.status, "error");
        compare(available.count, 0); compare(succeeded.count, 0);
    }
    function test_failedRetargetRetriesBeforeTheOldDailyTimestampIsDue_data() {
        return [{tag: "network", command: "network", status: "network_error"},
                {tag: "malformed", command: "bad", status: "error"},
                {tag: "timeout", command: "changed", status: "error", timeout: true}];
    }
    function test_failedRetargetRetriesBeforeTheOldDailyTimestampIsDue(data) {
        var updater = create({automaticChecks: true, lastCheck: new Date().toISOString()});
        if (!updater) return;
        wait(100); verify(!updater.busy);
        updater.commandPath = data.command;
        if (data.timeout) {
            tryCompare(updater, "busy", true);
            findChild(updater, "cliUpdateDeadline").triggered();
        }
        tryCompare(updater, "checked", true);
        compare(updater.result.status, data.status);
        compare(succeeded.count, 0);
        updater.checkIfDue(); verify(!updater.busy);
        // Advance the retry gate; the prior command's daily timestamp is still recent.
        updater.retryAfter = 0;
        updater.checkIfDue();
        verify(updater.busy);
        tryCompare(updater, "busy", false);
        compare(updater.result.status, data.timeout ? "available" : data.status);
        compare(succeeded.count, data.timeout ? 1 : 0);
        compare(available.count, data.timeout ? 1 : 0);
    }
}
'''


class CliUpdateControllerTests(unittest.TestCase):
    def test_lifecycle(self):
        with tempfile.TemporaryDirectory(prefix="cli updater 'test-") as directory:
            path = Path(directory)
            script = path / "fixture.py"
            script.write_text('''import sys, time, json
time.sleep(0.2)
if "bad" in sys.argv:
    print("malformed")
elif "network" in sys.argv:
    print(json.dumps(dict(status="network_error", version="0.60.4", path="/usr/bin/codexbar", manager="external")))
else:
    manager = "external" if "--skip-package-lookup" in sys.argv else "pacman"
    print(json.dumps(dict(status="local" if "--local-only" in sys.argv else "available",
        version="0.60.4", path="/usr/bin/codexbar", manager="managed" if sys.argv[2] in ("managed", "alias") else manager,
        managedSelected=sys.argv[2] == "managed",
        latest="0.62.0", tag="v0.62.0")))
''')
            qml = QML.replace("CONTROLLER", (ROOT / "contents/ui/controllers/CliUpdateController.qml").as_uri()).replace("FIXTURE", script.as_uri())
            (path / "tst_cli.qml").write_text(qml)
            result = subprocess.run([os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(path / "tst_cli.qml")],
                                    env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
                                    capture_output=True, text=True, timeout=20)
            output = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, output)
            if "SKIP" in output:
                if os.environ.get("QML_TEST_REQUIRE_NO_SKIPS") == "1":
                    self.fail(output)
                self.skipTest("KDE QML modules unavailable")
            warnings = [line for line in output.splitlines() if "QWARN" in line and "QProcess: Destroyed while process" not in line]
            self.assertEqual(warnings, [], output)

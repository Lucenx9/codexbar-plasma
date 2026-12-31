"""Managed CLI process lifecycle with isolated synthetic responses."""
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
    name: "ManagedCliController"
    property var subject: null
    readonly property string launcher: "/home/test/.local/share/codexbar-plasma/cli/current/codexbar"
    function i18n(text, arg) { return text.replace("%1", arg === undefined ? "%1" : arg) }
    SignalSpy { id: selected; target: subject; signalName: "installed" }
    SignalSpy { id: changed; target: subject; signalName: "changed" }
    SignalSpy { id: results; target: subject; signalName: "resultChanged" }
    function create(options) {
        var factory = Qt.createComponent("CONTROLLER");
        compare(factory.status, Component.Ready, factory.errorString());
        subject = createTemporaryObject(factory, testCase, Object.assign({scriptUrl: "FIXTURE", commandPath: "codexbar"}, options || {}));
        verify(subject !== null); selected.clear(); changed.clear(); results.clear();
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
        updater.activeAction = "install";
        updater.accept(updater.activeSource, {"exit code": data.code, stdout: JSON.stringify({status: "installed", version: "0.62.0", path: "/home/test/.local/share/codexbar-plasma/cli/current/codexbar"})});
        compare(updater.result.status, data.success ? "installed" : "error");
        compare(updater.busy, false);
        compare(selected.count, data.success ? 1 : 0);
        compare(changed.count, data.success ? 1 : 0);
    }
    function test_statusDoesNotSelectOrMutate() {
        var updater = create();
        updater.run("status"); tryCompare(updater, "busy", false);
        compare(updater.result.version, "0.62.0");
        compare(selected.count, 0); compare(changed.count, 0);
        verify(!updater.selected);
        updater.commandPath = launcher;
        verify(updater.selected);
        compare(updater.result.status, "ready");
        updater.run("status"); tryCompare(updater, "busy", false);
        verify(updater.selected);
    }
    function test_installSelectsOnlyOnSuccess() {
        var updater = create({automaticUpdates: true});
        updater.run("install"); updater.run("install");
        tryCompare(selected, "count", 1); compare(changed.count, 1);
        compare(selected.signalArguments[0][0], updater.result.path);
    }
    function test_retiredReplyCannotSelectChangedCommand() {
        var updater = create();
        updater.run("install"); var oldSource = updater.activeSource;
        updater.commandPath = "external";
        verify(!updater.busy);
        updater.accept(oldSource, {"exit code": 0, stdout: '{}'});
        wait(300); compare(selected.count, 0); compare(changed.count, 0);
    }
    function test_timeoutAllowsRetry() {
        var updater = create(); updater.run("install");
        findChild(updater, "managedCliDeadline").triggered();
        verify(!updater.busy); compare(updater.result.status, "error");
        updater.run("install"); tryCompare(selected, "count", 1);
    }
    function test_automaticSchedule_data() {
        return [{tag: "default", path: "codexbar", launches: 0},
                {tag: "custom", path: "/opt/local/bin/codexbar", launches: 0},
                {tag: "pinned", path: launcher.replace("/current/", "/releases/0.62.0/"), launches: 0},
                {tag: "managed", path: "  " + launcher + "  ", launches: 1}];
    }
    function test_automaticSchedule(data) {
        var updater = create({automaticUpdates: true, commandPath: data.path});
        var started = false;
        Qt.callLater(function() { started = true; });
        tryVerify(function() { return started && !updater.busy; });
        compare(updater.serial, data.launches);
        var poll = findChild(updater, "managedCliPoll");
        compare(poll.running, data.launches > 0);
        updater.checkIfDue();
        compare(updater.serial, data.launches);
        updater.nextAttempt = 0;
        // Even a queued tick must recheck the selected path.
        poll.triggered();
        tryCompare(updater, "busy", false);
        compare(updater.serial, 2 * data.launches);
        compare(results.count, 2 * data.launches);
        compare(updater.nextAttempt > 0, data.launches > 0);
    }
    function test_switchingCommandsRetiresAndRestartsAutomaticChecks() {
        var updater = create({automaticUpdates: true});
        var poll = findChild(updater, "managedCliPoll");
        updater.commandPath = launcher;
        tryCompare(updater, "busy", true);
        compare(updater.activeAction, "automatic");
        verify(poll.running);
        updater.commandPath = "codexbar";
        verify(!updater.busy);
        verify(!poll.running);
        compare(updater.nextAttempt, 0);
        updater.commandPath = launcher;
        tryCompare(updater, "serial", 2);
        tryCompare(updater, "busy", false);
        compare(results.count, 1);
    }
    function test_automaticDoesNotSelectAndRetiresOnDisable() {
        var updater = create({automaticUpdates: true, commandPath: launcher});
        tryCompare(updater, "busy", true); updater.automaticUpdates = false;
        verify(!updater.busy); wait(300); compare(selected.count, 0);
        updater.nextAttempt = 0; updater.automaticUpdates = true;
        tryCompare(updater, "busy", true); tryCompare(updater, "busy", false);
        compare(selected.count, 0);
        updater.checkIfDue(); verify(!updater.busy);
    }
    function test_clockRollbackDoesNotPostponeAutomaticCheck() {
        var updater = create({commandPath: launcher});
        // Scheduled while the wall clock ran a day ahead, then corrected.
        updater.nextAttempt = Date.now() + 24 * 60 * 60 * 1000;
        updater.automaticUpdates = true;
        tryCompare(updater, "busy", true); tryCompare(updater, "busy", false);
        verify(updater.nextAttempt <= Date.now() + 60 * 60 * 1000);
        updater.checkIfDue(); verify(!updater.busy);
    }
    function test_rollbackUsesTheDisplayedVersion() {
        var updater = create();
        updater.run("status"); tryCompare(updater, "busy", false);
        var displayed = updater.result.previous;
        updater.run("rollback");
        verify(!updater.busy);
        updater.run("rollback", displayed);
        tryCompare(changed, "count", 1);
        compare(updater.result.status, "restored");
        compare(updater.result.version, displayed);
        compare(selected.count, 0);
    }
    function test_backgroundStatusRefreshWaitsForTheActiveAction() {
        var updater = create();
        updater.run("install");
        updater.refreshStatus(); updater.refreshStatus();
        tryVerify(function() { return !updater.busy && updater.result.status === "ready"; });
        compare(results.count, 2);
        compare(selected.count, 1);
        compare(changed.count, 1);
    }
    function test_queuedStatusKeepsTheRejectedRollbackNotice() {
        var updater = create();
        updater.run("rollback", "0.60.0");
        updater.refreshStatus();
        tryVerify(function() { return !updater.busy && updater.serial === 2; });
        compare(updater.result.status, "stale");
        compare(updater.result.version, "0.62.0");
        compare(updater.result.previous, "0.61.0");
        verify(updater.statusText.indexOf("0.62.0") >= 0);
        updater.run("rollback", updater.result.previous);
        tryCompare(updater, "busy", false);
        compare(updater.result.status, "restored");
    }
}
'''

class ManagedCliControllerTests(unittest.TestCase):
    def test_lifecycle(self):
        with tempfile.TemporaryDirectory(prefix="cli updater 'test-") as directory:
            path = Path(directory)
            script = path / "fixture.py"
            script.write_text('''import sys, time, json
time.sleep(0.2)
action = sys.argv[sys.argv.index("--action") + 1]
restored = action == "rollback" and "--expected-previous" in sys.argv and sys.argv[sys.argv.index("--expected-previous") + 1] == "0.61.0"
print(json.dumps(dict(status="restored" if restored else "stale" if action == "rollback" else "installed" if action == "install" else "ready",
    version="0.61.0" if restored else "0.62.0", previous="0.62.0" if restored else "0.61.0",
    path="/home/test/.local/share/codexbar-plasma/cli/current/codexbar")))
''')
            qml = QML.replace("CONTROLLER", (ROOT / "contents/ui/controllers/ManagedCliController.qml").as_uri()).replace("FIXTURE", script.as_uri())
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

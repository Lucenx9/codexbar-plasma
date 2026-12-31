"""Exercise the production AI Insights controller through real executable requests.

A synthetic helper replaces scripts/ai-insights.py. It records every invocation,
so the tests count actual processes instead of trusting controller state.
"""

import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]

HELPER = '''import json, os, signal, sys, time
from lib.ai_insights_input import consume, discard, prepare
arguments = sys.argv[1:]
values = {name: arguments[index + 1] for index, name in enumerate(arguments[:-1])
          if name.startswith("--") and name not in ("--supervised", "--no-zdr")}
if values.get("--action") == "prepare":
    with open(LOG_PATH, "a") as log:
        log.write(json.dumps(["prepare"]) + "\\n")
    if os.path.exists(LOG_PATH + ".slow-prepare"):
        os.unlink(LOG_PATH + ".slow-prepare")
        time.sleep(2)
    print(json.dumps(prepare()))
    sys.exit(0)
if values.get("--action") == "discard":
    discard(values.get("--request", ""))
    sys.exit(0)
if values.get("--action") == "generate":
    snapshot = consume(values.get("--request", ""))
    pid = os.getpid()
    for _ in range(3):
        assert snapshot.encode() not in open(f"/proc/{pid}/cmdline", "rb").read()
        pid = int(open(f"/proc/{pid}/stat").read().rsplit(")", 1)[1].split()[1])
        if pid <= 1:
            break
    assert "--snapshot" not in arguments
    arguments += ["--received-snapshot", snapshot]
with open(LOG_PATH, "a") as log:
    log.write(json.dumps(arguments) + "\\n")
model = values.get("--model", "")
if model == "killed-model":
    os.killpg(os.getpgrp(), signal.SIGKILL)
if model == "slow-model":
    time.sleep(1.5)
if model == "cancellation-model":
    while not os.path.exists(LOG_PATH + ".release"):
        time.sleep(0.02)
    with open(LOG_PATH, "a") as log:
        log.write(json.dumps(["completed"]) + "\\n")
if model == "arm-slow-prepare-model":
    open(LOG_PATH + ".slow-prepare", "w").close()
if model == "release-model":
    open(LOG_PATH + ".release", "w").close()
if model == "auth-model":
    print(json.dumps({"status": "error", "reason": "auth"}))
elif model == "rate-model":
    print(json.dumps({"status": "error", "reason": "rate_limited", "retryAfter": 600}))
elif model == "net-model":
    print(json.dumps({"status": "error", "reason": "network"}))
elif model == "garbage-model":
    print("{not json")
else:
    print(json.dumps({"status": "ok", "summary": "Insight [" + values.get("--language", "") + "] <b>plain</b>",
                      "highlights": ["One", 2, "Two"]}))
if model == "failed-success-model":
    sys.exit(1)
'''

QML = '''import QtQuick
import QtTest
import "INSIGHTS_URL" as AiInsights
import "PROTOCOL_URL" as AiInsightsProtocol
TestCase {
    id: testCase
    name: "AiInsightsController"
    property var subject: null
    property int callBaseline: 0
    readonly property string snapshot: JSON.stringify({version: 1, providers: [{id: "codex", state: "current",
        quotas: [{window: "primary", usedPercent: 40}]}], signals: []})

    SignalSpy { id: generated; target: subject; signalName: "generated" }
    SignalSpy { id: attempts; target: subject; signalName: "attemptStarted" }

    function init() {
        var probe = Qt.createComponent("CONTROLLER_URL");
        if (probe.status === Component.Error && /module "org\\.kde\\.[^"]+" is not installed/.test(probe.errorString())) {
            skip("AiInsightsController needs the optional KDE QML modules");
            return;
        }
        subject = null;
        callBaseline = 0;
        callBaseline = invocations().length;
        generated.clear();
        attempts.clear();
    }
    function calls() {
        return invocations().filter(function(call) { return call[0] !== "prepare"; });
    }
    function invocations() {
        var request = new XMLHttpRequest();
        request.open("GET", "LOG_URL", false);
        try { request.send(); } catch (error) { return []; }
        return request.responseText.split("\\n").filter(function(line) { return line.length > 0; })
            .map(function(line) { return JSON.parse(line); }).slice(callBaseline);
    }
    function create(options) {
        var factory = Qt.createComponent("CONTROLLER_URL");
        compare(factory.status, Component.Ready, factory.errorString());
        subject = createTemporaryObject(factory, testCase, Object.assign({
            scriptUrl: "HELPER_URL",
            insightsEnabled: true,
            provider: "openrouter",
            model: "ok-model",
            language: "it",
            intervalHours: 0,
            snapshotText: snapshot,
            snapshotId: "0000abcd"
        }, options || {}));
        verify(subject !== null);
        subject.attemptStarted.connect(function(timestamp) { subject.lastAttempt = timestamp; });
        subject.generated.connect(function(text) { subject.cacheText = text; });
        subject.rateLimitStored.connect(function(text) { subject.rateLimit = text; });
        return subject;
    }
    function argument(call, name) {
        var index = call.indexOf(name);
        return index >= 0 ? call[index + 1] : undefined;
    }

    function test_guidedQuestionUsesPrivateInputAndPersistsIntent() {
        var controller = create();
        verify(controller.generate("changes"));
        tryCompare(generated, "count", 1, 10000);
        var value = JSON.parse(argument(calls()[0], "--received-snapshot"));
        compare(value.question, "changes");
        compare(JSON.parse(controller.cacheText).question, "changes");
        verify(calls()[0].indexOf("--question") < 0);
        var cached = JSON.parse(controller.cacheText);
        compare(cached.snapshot, controller.snapshotId);
        cached.generatedAt = new Date(Date.now() - 7 * 3600000).toISOString();
        controller.cacheText = JSON.stringify(cached);
        controller.lastAttempt = cached.generatedAt;
        controller.intervalHours = 6;
        wait(400);
        verify(!controller.busy);
        compare(attempts.count, 1);
        compare(calls().length, 1, "unchanged evidence must preserve the guided answer after the interval");
        controller.snapshotId = "0000ffff";
        tryCompare(generated, "count", 2, 10000);
        compare(calls().length, 2, "new evidence may generate the scheduled summary");
        compare(JSON.parse(controller.cacheText).question, "summary");
    }
    function test_1_disabledStartsNothing() {
        var controller = create({insightsEnabled: false, intervalHours: 6});
        verify(!controller.generate());
        wait(400);
        verify(!controller.busy);
        compare(calls().length, 0);
        compare(attempts.count, 0);
    }
    function test_2_manualGenerationRunsOnceAndCarriesTheLanguage() {
        var controller = create();
        wait(400);
        compare(calls().length, 0, "manual mode must not start on its own");
        verify(controller.generate());
        verify(controller.busy);
        tryCompare(generated, "count", 1, 10000);
        var call = calls()[0];
        compare(argument(call, "--action"), "generate");
        compare(argument(call, "--language"), "it");
        compare(argument(call, "--provider"), "openrouter");
        compare(JSON.parse(argument(call, "--received-snapshot")), JSON.parse(snapshot));
        verify(call.indexOf("--snapshot") < 0);
        verify(call.indexOf("--no-zdr") < 0);
        var cache = JSON.parse(generated.signalArguments[0][0]);
        compare(cache.summary, "Insight [it] <b>plain</b>");
        compare(cache.highlights, ["One", "Two"]);
        compare(cache.language, "it");
        compare(cache.context, controller.contextKey);
        compare(cache.snapshot, "0000abcd");
        compare(attempts.count, 1);
    }
    function test_3_duplicateRequestsAreCoalesced() {
        var controller = create({model: "slow-model"});
        verify(controller.generate());
        verify(!controller.generate());
        verify(!controller.generate());
        tryCompare(generated, "count", 1, 10000);
        compare(calls().length, 1);
        compare(attempts.count, 1);
    }

    function test_privateHandoffKeepsTheCapturedSnapshot() {
        var controller = create();
        verify(controller.generate());
        controller.snapshotText = JSON.stringify({providers: [{id: "changed"}]});
        controller.snapshotId = "changed";
        tryCompare(generated, "count", 1, 10000);
        compare(invocations()[0], ["prepare"]);
        compare(JSON.parse(argument(calls()[0], "--received-snapshot")), JSON.parse(snapshot));
        compare(JSON.parse(generated.signalArguments[0][0]).snapshot, "0000abcd");
    }

    function test_oversizedSnapshotStartsNoPreparation() {
        var controller = create({snapshotText: "x".repeat(16385)});
        verify(!controller.generate());
        compare(controller.errorReason, "invalid_input");
        verify(!controller.busy);
        wait(400);
        compare(invocations().length, 0);
        compare(attempts.count, 0);
    }
    function test_failedSuccessReplyPreservesTheConfirmedInsight() {
        var controller = create({model: "failed-success-model"});
        var cached = AiInsights.cacheText({summary: "Previously confirmed insight", highlights: [],
            generatedAtMs: Date.now() - 60000, contextKey: controller.contextKey,
            provider: controller.provider, model: controller.model, language: controller.language,
            snapshotId: "0000abcd"});
        verify(cached.length > 0);
        controller.cacheText = cached;
        verify(controller.generate());
        tryCompare(controller, "errorReason", "unavailable", 10000);
        verify(!controller.busy);
        compare(generated.count, 0);
        compare(controller.cacheText, cached);
        compare(calls().length, 1);
    }
    function test_4_automaticGenerationRespectsTheScheduleAndRestarts() {
        var recent = create({intervalHours: 6, lastAttempt: new Date(Date.now() - 60000).toISOString()});
        wait(400);
        compare(calls().length, 0, "a recent persisted attempt must block a restart request");
        recent.destroy();
        var cached = create({intervalHours: 6, cacheText: JSON.stringify({version: 1, summary: "Old",
            generatedAt: new Date(Date.now() - 3600000).toISOString(), context: "other"})});
        wait(400);
        compare(calls().length, 0, "an insight younger than the interval is not regenerated");
        cached.destroy();
        var due = create({intervalHours: 6});
        tryCompare(generated, "count", 1, 10000);
        compare(calls().length, 1);
        // The snapshot changing every minute does not start another request.
        due.snapshotId = "0000ffff";
        wait(400);
        compare(calls().length, 1);
    }
    function test_5_languageChangeRetiresTheRequestInFlight() {
        var controller = create({model: "slow-model"});
        verify(controller.generate());
        controller.language = "de";
        verify(!controller.busy);
        wait(2500);
        compare(generated.count, 0, "a late Italian reply must not be stored for German");
        // Some Plasma5Support versions stop a retired process before the
        // helper logs it, so the retired request may or may not appear.
        var made = calls();
        verify(made.length <= 1, "changing the language must not start a paid request");
        verify(made.every(function(call) { return argument(call, "--language") === "it"; }),
            "no request may run in the new language");
    }
    function test_6_modelChangeAndDisableRetireTheRequestInFlight() {
        var controller = create({model: "slow-model"});
        verify(controller.generate());
        controller.model = "other-model";
        verify(!controller.busy);
        verify(controller.generate());
        controller.insightsEnabled = false;
        verify(!controller.busy);
        wait(2500);
        compare(generated.count, 0);
        // Retired processes may be stopped before they log; none may repeat.
        var models = calls().map(function(call) { return argument(call, "--model"); });
        verify(models.length <= 2, "disabling must not start another request");
        verify(models.filter(function(model) { return model === "slow-model"; }).length <= 1);
        verify(models.filter(function(model) { return model === "other-model"; }).length <= 1);
    }
    function test_7_failuresAreReportedWithoutRetryLoops_data() {
        return [{tag: "auth", model: "auth-model", reason: "auth", manualRetry: true},
                {tag: "rate limit", model: "rate-model", reason: "rate_limited", manualRetry: false},
                {tag: "killed owner", model: "killed-model", reason: "timeout", manualRetry: true},
                {tag: "success JSON from failed process", model: "failed-success-model", reason: "unavailable", manualRetry: true},
                {tag: "malformed", model: "garbage-model", reason: "format", manualRetry: true}];
    }
    function test_7_failuresAreReportedWithoutRetryLoops(data) {
        var controller = create({model: data.model, intervalHours: 6});
        tryCompare(controller, "errorReason", data.reason, 10000);
        verify(!controller.busy);
        compare(generated.count, 0);
        verify(controller.retryAtMs > Date.now());
        // Automatic generation never retries on its own within the delay.
        wait(400);
        compare(calls().length, 1);
        // An explicit retry waits only for a provider's Retry-After.
        compare(controller.generate(), data.manualRetry);
        if (data.manualRetry)
            tryCompare(controller, "busy", false, 10000);
        wait(200);
        compare(calls().length, data.manualRetry ? 2 : 1);
    }
    function test_8_failedAttemptsWaitTheWholeIntervalAcrossRestarts_data() {
        return [{tag: "network", model: "net-model", reason: "network"},
                {tag: "malformed", model: "garbage-model", reason: "format"}];
    }
    function test_8_failedAttemptsWaitTheWholeIntervalAcrossRestarts(data) {
        var first = create({model: data.model, intervalHours: 6});
        tryCompare(first, "errorReason", data.reason, 10000);
        compare(calls().length, 1);
        verify(first.retryAtMs >= Date.now() + 6 * 3600000 - 60000, "automatic retry waits the interval");
        var attempt = first.lastAttempt;
        first.destroy();
        // A restart 31 minutes later still counts the failed, possibly billed attempt.
        var restarted = create({model: data.model, intervalHours: 6,
            lastAttempt: new Date(Date.parse(attempt) - 31 * 60000).toISOString()});
        wait(400);
        compare(calls().length, 1);
        restarted.destroy();
        var later = create({model: data.model, intervalHours: 6,
            lastAttempt: new Date(Date.parse(attempt) - 6 * 3600000).toISOString()});
        tryCompare(later, "errorReason", data.reason, 10000);
        compare(calls().length, 2, "the next interval generates again");
    }
    function test_11_rateLimitSurvivesRestarts() {
        var first = create({model: "rate-model"});
        verify(first.generate());
        tryCompare(first, "errorReason", "rate_limited", 10000);
        var stored = first.rateLimit;
        verify(stored.length > 0, "the Retry-After deadline is persisted");
        first.destroy();
        var restarted = create({model: "rate-model", rateLimit: stored, intervalHours: 6,
            lastAttempt: new Date(Date.now() - 7 * 3600000).toISOString()});
        wait(400);
        compare(calls().length, 1, "a restart cannot lift the rate limit for automatic generation");
        compare(restarted.errorReason, "");
        verify(!restarted.generate(), "nor for an explicit request");
        compare(restarted.errorReason, "rate_limited");
        compare(calls().length, 1);
        restarted.destroy();
        // The deadline belongs to the settings that were limited.
        var other = create({model: "ok-model", rateLimit: stored});
        verify(other.generate());
        tryCompare(generated, "count", 1, 10000);
        compare(calls().length, 2);
        compare(other.rateLimit, "", "a success clears the persisted deadline");
    }
    function test_10_destructionDuringGeneration() {
        var controller = create({model: "slow-model"});
        verify(controller.generate());
        controller.destroy();
        wait(2500);
        compare(generated.count, 0);
    }
    function test_12_contextChangesRetirePendingReplies_data() {
        return [{tag: "endpoint", provider: "ollama", field: "endpoint", value: "http://localhost:12345"},
                {tag: "privacy routing", provider: "openrouter", field: "zdr", value: false},
                {tag: "provider", provider: "openrouter", field: "provider", value: "openai"}];
    }
    function test_12_contextChangesRetirePendingReplies(data) {
        var controller = create({provider: data.provider, model: "slow-model"});
        verify(controller.generate());
        tryVerify(function() { return calls().length === 1; }, 10000);
        controller[data.field] = data.value;
        verify(!controller.busy);
        wait(2000);
        compare(generated.count, 0);
        compare(calls().length, 1, "a settings change never starts another manual request");
        controller.model = "ok-model";
        verify(controller.generate());
        tryCompare(generated, "count", 1, 10000);
        verify(controller.cacheText.indexOf("ok-model") >= 0);
    }
    function test_13_retirementStopsTheHelper() {
        var controller = create({model: "cancellation-model"});
        verify(controller.generate());
        tryVerify(function() { return calls().length === 1; }, 10000);
        controller.insightsEnabled = false;
        compare(generated.count, 0);
        controller.model = "release-model";
        controller.insightsEnabled = true;
        verify(controller.generate());
        tryCompare(generated, "count", 1, 10000);
        wait(500);
        compare(calls().length, 2, "a retired helper must not continue when its gate opens");
    }
    function test_14_deadlineRetiresAndAllowsManualRecovery() {
        var controller = create({model: "slow-model"});
        verify(controller.generate());
        tryVerify(function() { return calls().length === 1; }, 10000);
        var deadline = findChild(controller, "aiInsightsDeadline");
        verify(deadline !== null);
        deadline.interval = 100;
        deadline.restart();
        tryCompare(controller, "errorReason", "timeout", 10000);
        verify(!controller.busy);
        deadline.interval = 185000;
        controller.model = "ok-model";
        verify(controller.generate());
        tryCompare(generated, "count", 1, 10000);
        wait(2000);
        compare(generated.count, 1, "an expired reply cannot replace the recovered request");
        compare(controller.errorReason, "");
    }
    function test_14_deadlineCoversOnlyTheGenerationPhase() {
        var controller = create({model: "arm-slow-prepare-model"});
        verify(controller.generate());
        tryCompare(generated, "count", 1, 10000);
        var deadline = findChild(controller, "aiInsightsDeadline");
        verify(deadline !== null);
        // A 2-second preparation and a 1.5-second generation each fit a
        // 3-second deadline; together they do not.
        deadline.interval = 3000;
        controller.model = "slow-model";
        verify(controller.generate());
        tryCompare(generated, "count", 2, 10000);
        compare(controller.errorReason, "");
    }
    function test_15_supervisedGnuTimeoutReportsNativeCrash() {
        var source = Qt.createQmlObject('import QtQuick; import org.kde.plasma.plasma5support; DataSource { engine: "executable"; interval: 0 }', testCase);
        var reply = null;
        source.newData.connect(function(name, data) { reply = data; source.disconnectSource(name); });
        var command = (AiInsightsProtocol.command("HELPER_URL", "models", {provider: "openrouter"})
            + " --model slow-model").replace(" 45s ", " 1s ");
        source.connectSource(command);
        tryVerify(function() { return reply !== null; }, 10000);
        compare(Number(reply["exit code"]), 9);
        compare(Number(reply["exit status"]), 1);
        compare(AiInsightsProtocol.generationReply(reply.stdout, Number(reply["exit code"]), Number(reply["exit status"])).reason, "timeout");
        compare(AiInsightsProtocol.modelsReply(reply.stdout, Number(reply["exit code"]), Number(reply["exit status"])).reason, "timeout");
        source.destroy();
    }
    function test_16_clockRollbackResumesRateLimitedAndAutomaticGeneration() {
        var dayMs = 24 * 60 * 60 * 1000;
        var rateLimited = create({model: "rate-model"});
        verify(rateLimited.generate());
        tryCompare(rateLimited, "errorReason", "rate_limited", 10000);
        compare(calls().length, 1);
        verify(!rateLimited.generate(), "an active rate limit blocks manual retries");
        var rateLifecycle = findChild(rateLimited, "aiInsightsLifecycle");
        verify(rateLifecycle !== null);
        // Model a 24-hour clock rollback by shifting recorded deadlines forward.
        rateLifecycle.retryAtMs += dayMs;
        rateLifecycle.rateLimitedUntilMs += dayMs;
        rateLimited.rateLimit = AiInsights.rateLimitText(rateLifecycle.rateLimitedUntilMs, rateLimited.contextKey);
        verify(rateLimited.generate(), "a clock rollback should lift stale rate limits for manual generation");
        tryCompare(rateLimited, "busy", false, 10000);
        compare(calls().length, 2);
        rateLimited.destroy();

        var autoFailed = create({model: "net-model", intervalHours: 6});
        tryCompare(autoFailed, "errorReason", "network", 10000);
        compare(calls().length, 3);
        var autoLifecycle = findChild(autoFailed, "aiInsightsLifecycle");
        verify(autoLifecycle !== null);
        autoLifecycle.checkIfDue();
        verify(!autoFailed.busy, "an active failure delay blocks automatic retries");
        autoLifecycle.retryAtMs += dayMs;
        autoFailed.lastAttempt = new Date(Date.parse(autoFailed.lastAttempt) + dayMs).toISOString();
        autoLifecycle.checkIfDue();
        verify(autoFailed.busy, "a clock rollback should resume automatic generation after a failure");
        tryCompare(autoFailed, "busy", false, 10000);
        compare(calls().length, 4);
    }
    function test_9_unbuildableCommandSurfacesInvalidInput() {
        var controller = create({provider: "ollama", model: "llama3",
            endpoint: "http://" + new Array(2050).join("x"), intervalHours: 6});
        verify(!controller.generate());
        compare(controller.errorReason, "invalid_input");
        verify(controller.retryAtMs > Date.now());
        verify(!controller.busy);
        wait(400);
        compare(calls().length, 0, "an invalid command must not start a helper process");
        compare(attempts.count, 0);
        compare(generated.count, 0);
    }
}
'''


class AiInsightsControllerTests(unittest.TestCase):
    def test_production_lifecycle_with_synthetic_helper(self):
        with tempfile.TemporaryDirectory(prefix="codexbar ai 'test-") as temporary:
            directory = Path(temporary)
            runtime = directory / "runtime"
            runtime.mkdir(mode=0o700)
            log = directory / "calls.jsonl"
            helper = directory / "ai-insights.py"
            helper.write_text("import sys\nsys.path.insert(0, " + json.dumps(str(ROOT / "scripts"))
                              + ")\nfrom lib.ai_insights import supervise_parent\n"
                              + "assert supervise_parent()\nLOG_PATH = " + json.dumps(str(log)) + "\n" + HELPER)
            qml = (QML.replace("CONTROLLER_URL", (ROOT / "contents/ui/controllers/AiInsightsController.qml").as_uri())
                   .replace("INSIGHTS_URL", (ROOT / "contents/ui/AiInsights.js").as_uri())
                   .replace("PROTOCOL_URL", (ROOT / "contents/ui/AiInsightsProtocol.js").as_uri())
                   .replace("HELPER_URL", helper.as_uri()).replace("LOG_URL", log.as_uri()))
            fixture = directory / "tst_ai_insights_controller.qml"
            fixture.write_text(qml)
            result = subprocess.run(
                [os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
                env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software",
                     "QML_XHR_ALLOW_FILE_READ": "1",
                     "XDG_RUNTIME_DIR": str(runtime),
                     "PATH": os.path.dirname(sys.executable) + ":" + os.environ.get("PATH", "")},
                capture_output=True, text=True, timeout=120)
            output = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, output)
            if os.environ.get("QML_TEST_REQUIRE_NO_SKIPS") == "1" and "SKIP" in output:
                self.fail("QML tests were skipped; the CI environment must provide the KDE QML modules.")
            if "SKIP" in output:
                self.skipTest("AiInsightsController needs the optional KDE QML modules")
            # Plasma destroys a retired QProcess while the slow helper still runs.
            warnings = [line for line in output.splitlines() if "QWARN" in line
                        and "QProcess: Destroyed while process" not in line]
            self.assertEqual(warnings, [], output)


if __name__ == "__main__":
    unittest.main()

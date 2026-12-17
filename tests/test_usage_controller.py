"""Exercise the usage controller with real DataSource processes and deadlines."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]

QML = '''import QtQuick
import QtTest
TestCase {
    id: testCase
    name: "UsageController"
    function i18n(text, first) { return text.replace("%1", first === undefined ? "%1" : first); }
    Component {
        id: observation
        QtObject {
            property var subject
            property var snapshots: []
            property var failures: []
            property int emptyRosters: 0
        }
    }
    function init() {
        var factory = Qt.createComponent("CONTROLLER_URL");
        if (factory.status === Component.Error && /module "org\\.kde\\.[^"]+" is not installed/.test(factory.errorString()))
            skip("UsageController needs the optional KDE QML modules");
    }
    function create(script, options) {
        var factory = Qt.createComponent("CONTROLLER_URL");
        compare(factory.status, Component.Ready, factory.errorString());
        var subject = createTemporaryObject(factory, testCase, Object.assign({
            commandPath: "FIXTURE_PATH/" + script, refreshIntervalSec: 0, providerConfigStamp: "synthetic-stamp"
        }, options || {}));
        verify(subject !== null);
        var observed = createTemporaryObject(observation, testCase, {subject: subject});
        subject.snapshotReceived.connect(function(items) { observed.snapshots = observed.snapshots.concat([items]); });
        subject.failed.connect(function(message) { observed.failures = observed.failures.concat(message); });
        subject.emptyRoster.connect(function() { observed.emptyRosters++; });
        return observed;
    }
    function completed(observed, count) {
        tryVerify(function() { return observed.snapshots.length === count && !observed.subject.loading; }, 8000);
    }
    function latest(observed) { return observed.snapshots[observed.snapshots.length - 1]; }

    function test_repeatedRefreshesReleaseExecutableSources() {
        var first = create("normal", {sourceMode: "cli"});
        var second = create("normal", {provider: "both"});
        for (var run = 1; run <= 3; run++) {
            if (run > 1) {
                first.subject.refresh(false);
                second.subject.refresh(false);
                verify(findChild(first.subject, "DataSource") !== null);
            }
            completed(first, run);
            completed(second, run);
            compare(latest(first)[0].account, "run " + run);
            compare(latest(second)[1].account, "run " + (run * 2));
            // Even an idle executable DataSource retains other widgets' removed keys.
            for (var o of [first, second])
                tryVerify(() => findChild(o.subject, "DataSource") === null, 1000);
        }
    }
    function test_rosterCacheAndManualBypass() {
        var o = create("normal");
        completed(o, 1);
        compare(latest(o).map(function(item) { return item.provider; }), ["codex", "claude"]);
        compare(latest(o)[0].account, "run 2");
        compare(o.subject.providerDisplayNames.codex, "Synthetic Codex");
        o.subject.refresh(false);
        completed(o, 2);
        compare(latest(o)[0].account, "run 4");
        o.subject.refresh(true);
        completed(o, 3);
        compare(latest(o)[0].account, "run 7");
        o.subject.providerConfigRevision++;
        completed(o, 4);
        compare(latest(o)[0].account, "run 10");
    }
    function test_firstChecksumDoesNotCacheAnOlderRoster() {
        var o = create("slow-roster", {providerConfigStamp: ""});
        tryCompare(o.subject, "loading", true);
        wait(50);
        o.subject.providerConfigStamp = "arrived-during-discovery";
        completed(o, 1);
        compare(latest(o)[0].account, "run 3");
        o.subject.refresh(false);
        completed(o, 2);
        compare(latest(o)[0].account, "run 5");
    }
    function test_scopedArgumentsKeepExactAccountAndSource() {
        var o = create("flags", {provider: "claude", sourceMode: "source'; literal",
            includeStatus: true, selectedAccounts: {claude: "Work  Team'; literal"}});
        completed(o, 1);
        compare(latest(o)[0].accountKey, "Work  Team'; literal");
        compare(latest(o)[0].provider, "claude");
        compare(latest(o)[0].rows[0].usedPercent, 0);
        verify(latest(o)[0].rows[0].paceObservedAtMs > 0);
    }
    function test_scopedProviderUsesCliArgument() {
        // A source without account overrides has no per-provider fallback.
        var o = create("mapped", {provider: "groq", sourceMode: "cli"});
        completed(o, 1);
        compare(latest(o)[0].provider, "groq");
    }
    function test_invalidProviderOverrideFailsBeforeDispatch_data() {
        return [{tag: "scoped", sourceMode: ""}, {tag: "direct", sourceMode: "cli"}];
    }
    function test_invalidProviderOverrideFailsBeforeDispatch(data) {
        var o = create("normal", {provider: "__proto__", sourceMode: data.sourceMode});
        tryVerify(function() { return o.emptyRosters + o.failures.length + o.snapshots.length > 0; });
        compare(o.emptyRosters, 0);
        compare(o.snapshots.length, 0);
        compare(o.failures, ["Invalid provider override in widget settings."]);
        compare(o.subject.errorText, o.failures[0]);
        verify(!o.subject.loading && !o.subject.commandPathFailed);
        o.subject.provider = "codex";
        completed(o, 1);
        compare(latest(o)[0].account, "run 1");
    }
    function test_directProviderScopeRejectsForeignRecords() {
        var o = create("foreign-provider", {provider: "codex", sourceMode: "cli"});
        tryVerify(function() { return o.failures.length === 1 && !o.subject.loading; });
        compare(o.snapshots.length, 0);
        verify(o.subject.errorText.length > 0);
    }
    function test_directProviderScopeKeepsOnlyMatchingRecords_data() {
        return [{tag: "mixed", script: "mixed-providers"},
            {tag: "legacy", script: "missing-provider"},
            {tag: "alias", script: "mapped", provider: "groq"}];
    }
    function test_directProviderScopeKeepsOnlyMatchingRecords(data) {
        var provider = data.provider || "codex";
        var o = create(data.script, {provider: provider, sourceMode: "cli"});
        completed(o, 1);
        compare(latest(o).length, 1);
        compare(latest(o)[0].provider, provider);
        compare(latest(o)[0].rows[0].usedPercent, 0);
        compare(o.failures, []);
    }
    function test_directAggregateSelectorsKeepAllProviders_data() {
        return [{tag: "default", provider: ""}, {tag: "all", provider: "all"},
            {tag: "both", provider: "both"}];
    }
    function test_directAggregateSelectorsKeepAllProviders(data) {
        var o = create("mixed-providers", {provider: data.provider, sourceMode: "cli"});
        completed(o, 1);
        compare(latest(o).map(function(item) { return item.provider; }), ["claude", "codex"]);
        compare(o.failures, []);
    }
    function test_aggregateFallbackPreservesSelectorAndAccount_data() {
        var rows = [];
        for (var provider of ["", "all", "both"])
            for (var selected of [false, true])
                rows.push({tag: (provider || "default") + (selected ? "-account" : "-auto"),
                    provider: provider, selected: selected});
        return rows;
    }
    function test_aggregateFallbackPreservesSelectorAndAccount(data) {
        var o = create("aggregate-selectors", {provider: data.provider,
            sourceMode: data.selected ? "cli" : "",
            selectedAccounts: data.selected ? {claude: "Work  Team"} : {}});
        completed(o, 1);
        compare(latest(o).map(function(item) { return item.provider; }),
            data.provider === "all" ? ["codex", "claude", "gemini"] : ["codex", "claude"]);
        verify(latest(o).every(function(item) { return !item.commandFailed && item.rows.length === 1; }));
        if (data.selected)
            compare(latest(o)[1].accountKey, "Work  Team");
        compare(o.failures, []);
    }
    function test_aggregateSelectorChangesDoNotReuseAnotherRoster() {
        var o = create("aggregate-selectors");
        completed(o, 1);
        for (var provider of ["all", "", "both", "all"]) {
            var count = o.snapshots.length + 1;
            o.subject.provider = provider;
            completed(o, count);
            compare(latest(o).map(function(item) { return item.provider; }),
                provider === "all" ? ["codex", "claude", "gemini"] : ["codex", "claude"]);
            verify(latest(o).every(function(item) { return !item.commandFailed; }));
        }
    }
    function test_batchedInputsStartOneReplacementAndRejectOldReply_data() {
        return [{tag: "aggregate", provider: "", sourceMode: "cli"},
            {tag: "scoped", provider: "claude", sourceMode: ""}];
    }
    function test_batchedInputsStartOneReplacementAndRejectOldReply(data) {
        var o = create("slow-first", {provider: data.provider, sourceMode: data.sourceMode});
        tryCompare(o.subject, "loading", true);
        wait(50);
        o.subject.selectedAccounts = {claude: "new account"};
        o.subject.sourceMode = "cli";
        o.subject.includeStatus = true;
        verify(!o.subject.loading);
        completed(o, 1);
        compare(latest(o).filter(function(item) { return item.provider === "claude"; })[0].accountKey, "new account");
        var snapshot = o.snapshots;
        wait(1300);
        compare(o.snapshots, snapshot);
        compare(o.failures, []);
    }
    function test_refreshCoalescesExplicitSchedulingWithAccountChanges() {
        var o = create("normal", {provider: "claude"});
        completed(o, 1);
        o.subject.reset();
        o.subject.selectedAccounts = {claude: "target"};
        o.subject.scheduleRefresh();
        o.subject.scheduleRefresh();
        completed(o, 2);
        compare(latest(o)[0].accountKey, "target");
        wait(400);
        compare(o.snapshots.length, 2);
        compare(latest(o)[0].version, "2");
    }
    function test_queueContinuesAfterScopedFailuresAndPreservesOrder() {
        var o = create("queue");
        completed(o, 1);
        compare(latest(o).length, 11);
        compare(latest(o)[0].provider, "synthetic0");
        compare(latest(o)[0].commandFailed, true);
        compare(latest(o)[1].provider, "synthetic1");
        compare(latest(o)[1].commandFailed, true);
        compare(latest(o)[10].provider, "synthetic10");
        compare(latest(o)[10].rows[0].usedPercent, 0);
        verify(latest(o).every(function(item) { return !item.version || Number(item.version) <= 8; }));
        compare(o.failures, []);
    }
    function test_failuresReleaseLoadingAndManualRetryRecovers_data() {
        return [{tag: "malformed", script: "malformed"}, {tag: "empty", script: "empty"},
            {tag: "no-records", script: "no-records"}, {tag: "too-large", script: "too-large"}];
    }
    function test_failuresReleaseLoadingAndManualRetryRecovers(data) {
        var o = create(data.script, {sourceMode: "cli"});
        tryVerify(function() { return o.failures.length === 1 && !o.subject.loading; });
        compare(o.snapshots.length, 0);
        verify(o.subject.errorText.length > 0);
        o.subject.refresh(true);
        completed(o, 1);
        compare(o.subject.errorText, "");
    }
    function test_failedValidJsonCannotPublishOrCache_data() {
        return [{tag: "aggregate", script: "failed-valid", options: {sourceMode: "cli"}},
            {tag: "rejected-arguments", script: "rejected-arguments", options: {sourceMode: "cli"}},
            {tag: "roster", script: "failed-roster", options: {}},
            {tag: "timeout", script: "failed-timeout", options: {sourceMode: "cli"}}];
    }
    function test_failedValidJsonCannotPublishOrCache(data) {
        var o = create(data.script, data.options);
        tryVerify(function() { return o.failures.length === 1 && !o.subject.loading; });
        compare(o.snapshots, []);
        compare(o.subject.lastCompletedAtMs, -1);
        verify(o.subject.errorText.length > 0);
        o.subject.refresh(false);
        completed(o, 1);
    }
    function test_failedScopedJsonBecomesAnErrorSnapshot() {
        var o = create("failed-valid", {provider: "claude", selectedAccounts: {claude: "Work"}});
        completed(o, 1);
        verify(latest(o)[0].commandFailed);
        compare(latest(o)[0].rows, []);
        compare(o.subject.lastCompletedAtMs, -1);
    }
    function test_unrunnableCliUsesGlobalFailure_data() {
        return [
            {tag: "roster", script: "missing", options: {}},
            {tag: "direct", script: "missing", options: {provider: "codex", sourceMode: "api"}},
            {tag: "single provider", script: "missing", options: {provider: "codex"}},
            {tag: "both providers", script: "missing", options: {provider: "both"}},
            {tag: "non-executable", script: "non-executable", options: {provider: "codex"}}
        ];
    }
    function test_unrunnableCliUsesGlobalFailure(data) {
        var o = create(data.script, data.options);
        tryVerify(function() { return o.failures.length + o.snapshots.length + o.emptyRosters > 0; });
        verify(!o.subject.loading);
        verify(o.subject.commandPathFailed);
        compare(o.snapshots, []);
        compare(o.emptyRosters, 0);
        compare(o.failures.length, 1);
        verify(o.subject.errorText.length > 0);
        compare(o.subject.lastCompletedAtMs, -1);
        o.subject.commandPath = "";
        tryVerify(function() { return o.failures.length === 2; });
        verify(!o.subject.loading && !o.subject.commandPathFailed);
    }
    function test_scopedLaunchErrorKeepsOtherProviderResults() {
        var o = create("partial-launch-error", {provider: "both"});
        completed(o, 1);
        compare(latest(o).map(function(item) { return item.provider; }), ["codex", "claude"]);
        compare(latest(o)[0].rows[0].usedPercent, 0);
        verify(latest(o)[1].commandFailed);
        verify(!o.subject.commandPathFailed);
        compare(o.failures, []);
    }
    function test_emptyRosterIsDistinctFromBrokenDiscovery() {
        var empty = create("empty-roster");
        var broken = create("broken-roster");
        tryCompare(empty, "emptyRosters", 1);
        tryVerify(function() { return broken.failures.length === 1; });
        compare(empty.snapshots.length, 0);
        compare(empty.subject.errorText, "");
        compare(empty.subject.lastCompletedAtMs, -1);
        compare(broken.emptyRosters, 0);
    }
    function test_emptyAggregateClearsFreshnessAndRecovers() {
        var o = create("empty-aggregate", {sourceMode: "api"});
        completed(o, 1);
        verify(o.subject.lastCompletedAtMs > 0);
        o.subject.refresh(false);
        tryCompare(o, "emptyRosters", 1);
        compare(o.subject.loading, false);
        compare(o.subject.errorText, "");
        compare(o.subject.lastCompletedAtMs, -1);
        compare(o.failures, []);
        compare(o.snapshots.length, 1);
        o.subject.refresh(false);
        completed(o, 2);
        verify(o.subject.lastCompletedAtMs > 0);
    }
    function test_initialEmptyAggregateUsesProviderSetup() {
        var o = create("initial-empty-aggregate", {sourceMode: "api"});
        tryCompare(o, "emptyRosters", 1);
        compare(o.subject.loading, false);
        compare(o.subject.errorText, "");
        compare(o.subject.lastCompletedAtMs, -1);
        compare(o.failures, []);
        compare(o.snapshots, []);
    }
    function test_expiredMeasurementsDoNotAdvanceFreshness() {
        var o = create("ancient", {sourceMode: "cli"});
        completed(o, 1);
        verify(o.subject.lastAttemptAtMs > 0);
        compare(o.subject.lastCompletedAtMs, -1);
    }
    function test_resetAndMissingCommandRetireOldReplies() {
        var o = create("slow-first", {sourceMode: "cli"});
        tryCompare(o.subject, "loading", true);
        wait(50);
        o.subject.reset();
        verify(!o.subject.loading);
        wait(1300);
        compare(o.snapshots.length, 0);
        o.subject.commandPath = "";
        tryVerify(function() { return o.failures.length === 1; });
        verify(!o.subject.loading);
    }
    function test_popupFreshnessAndPendingRequestsSuppressDuplicateFetches() {
        var o = create("slow-first", {sourceMode: "cli", refreshOnOpen: true});
        tryCompare(o.subject, "loading", true);
        o.subject.popupVisible = true;
        o.subject.popupVisible = false;
        o.subject.popupVisible = true;
        completed(o, 1);
        var at = o.subject.lastAttemptAtMs;
        o.subject.popupVisible = false;
        o.subject.popupVisible = true;
        wait(300);
        compare(o.subject.lastAttemptAtMs, at);
        compare(o.snapshots.length, 1);
    }
    function test_failedPopupRetryAfterClockRollbackHasCooldown() {
        var o = create("fail-second", {sourceMode: "cli", refreshOnOpen: true});
        completed(o, 1);
        // Move the successful run's timestamps ahead to simulate a rollback.
        var lifecycle = o.subject.children.find(function(child) {
            return child.usageLastCompletedAtMs !== undefined;
        });
        var future = Date.now() + 3600000;
        lifecycle.usageLastRefreshAttemptAtMs = future;
        lifecycle.usageLastCompletedAtMs = future;
        o.subject.popupVisible = true;
        tryVerify(function() { return o.failures.length === 1 && !o.subject.loading; });
        var retryAt = o.subject.lastAttemptAtMs;
        o.subject.popupVisible = false;
        o.subject.popupVisible = true;
        wait(300);
        compare(o.subject.lastAttemptAtMs, retryAt);
        compare(o.snapshots.length, 1);
    }
    function test_periodicRefreshWaitsForPendingWork() {
        var o = create("slow-first", {sourceMode: "cli", refreshIntervalSec: 1});
        completed(o, 1);
        compare(latest(o)[0].account, "run 1");
        completed(o, 2);
        o.subject.refreshIntervalSec = 0;
        compare(latest(o)[0].account, "run 2");
    }
    // Reachability uses QNetworkInformation values: 0 unknown, 1 disconnected,
    // 2 local, 4 online. A returned route refreshes once after it settles.
    function test_reconnectRefreshesOnceAfterTheRouteSettles() {
        var o = create("normal", {sourceMode: "cli", reachability: 1});
        completed(o, 1);
        o.subject.reachability = 4;
        o.subject.reachability = 2;
        o.subject.reachability = 4;
        wait(1000);
        compare(o.snapshots.length, 1);
        completed(o, 2);
        compare(latest(o)[0].account, "run 2");
        o.subject.reachability = 1;
        o.subject.reachability = 4;
        o.subject.reachability = 1;
        wait(3500);
        compare(o.snapshots.length, 2);
        // A refresh started after the route returned already covers it; the
        // settle timer must not retire it and start another run.
        o.subject.reachability = 4;
        wait(500);
        o.subject.refresh(false);
        completed(o, 3);
        wait(2500);
        compare(o.snapshots.length, 3);
        var unknown = create("normal", {sourceMode: "cli"});
        completed(unknown, 1);
        unknown.subject.reachability = 4;
        wait(3500);
        compare(unknown.snapshots.length, 1);
    }
    function test_reconnectRefreshesAfterClockRollback() {
        var o = create("normal", {sourceMode: "cli", reachability: 1});
        completed(o, 1);
        var lifecycle = o.subject.children.find(function(child) {
            return child.usageLastRefreshAttemptAtMs !== undefined;
        });
        lifecycle.usageLastRefreshAttemptAtMs = Date.now() + 3600000;
        o.subject.reachability = 4;
        completed(o, 2);
        compare(latest(o)[0].account, "run 2");
    }
    function test_reconnectRetriesEarlyTransportFailure_data() {
        return [{tag: "aggregate", provider: "", sourceMode: "cli"},
            {tag: "scoped", provider: "codex", sourceMode: ""}];
    }
    function test_reconnectRetriesEarlyTransportFailure(data) {
        var o = create("network-fail-second", {
            provider: data.provider, sourceMode: data.sourceMode, reachability: 1
        });
        completed(o, 1);
        o.subject.reachability = 4;
        o.subject.refresh(false);
        if (data.provider) {
            completed(o, 2);
            verify(latest(o)[0].commandFailed);
        } else {
            tryVerify(function() { return o.failures.length === 1 && !o.subject.loading; });
        }
        completed(o, data.provider ? 3 : 2);
        compare(latest(o)[0].account, "run 3");
    }
    function test_reconnectKeepsInterveningWork_data() {
        return [{tag: "pending", script: "slow-second", options: {sourceMode: "cli"}, snapshots: 2},
            {tag: "non-network-failure", script: "fail-second", options: {sourceMode: "cli"}, snapshots: 1},
            {tag: "mixed-provider-results", script: "partial-network-failure", options: {provider: "both"}, snapshots: 2}];
    }
    function test_reconnectKeepsInterveningWork(data) {
        var o = create(data.script, Object.assign({reachability: 1}, data.options));
        completed(o, 1);
        o.subject.reachability = 4;
        o.subject.refresh(false);
        if (data.snapshots === 1) {
            tryVerify(function() { return o.failures.length === 1 && !o.subject.loading; });
        } else {
            completed(o, data.snapshots);
            compare(latest(o)[0].account, data.options.provider ? "run 3" : "run 2");
        }
        if (data.options.provider)
            verify(latest(o)[1].commandFailed);
        if (data.tag !== "pending")
            wait(2500);
        compare(o.snapshots.length, data.snapshots);
    }
    function test_productionTimeoutsReleaseEveryKindAndRejectLateReplies() {
        var aggregate = create("timeout-aggregate", {sourceMode: "cli"});
        var roster = create("timeout-roster");
        var scoped = create("timeout-scoped", {provider: "codex"});
        tryVerify(function() { return aggregate.failures.length === 1 && roster.failures.length === 1
            && scoped.snapshots.length === 1; }, 123000);
        verify(!aggregate.subject.loading && !roster.subject.loading && !scoped.subject.loading);
        compare(latest(scoped)[0].commandFailed, true);
        for (var o of [aggregate, roster, scoped]) o.subject.refresh(true);
        completed(aggregate, 1);
        completed(roster, 1);
        completed(scoped, 2);
        wait(4500);
        compare(aggregate.snapshots.length, 1);
        compare(roster.snapshots.length, 1);
        compare(scoped.snapshots.length, 2);
        compare(latest(aggregate)[0].account, "run 2");
        compare(latest(scoped)[0].account, "run 2");
    }
}
'''

QML_SHRUNK = '''import QtQuick
import QtTest
TestCase {
    id: testCase
    name: "UsageControllerShrunkTimeouts"
    function i18n(text, first) { return text.replace("%1", first === undefined ? "%1" : first); }
    Component {
        id: observation
        QtObject {
            property var subject
            property var snapshots: []
            property var failures: []
        }
    }
    function init() {
        var factory = Qt.createComponent("SHRUNK_URL");
        if (factory.status === Component.Error && /module "org\\.kde\\.[^"]+" is not installed/.test(factory.errorString()))
            skip("UsageController needs the optional KDE QML modules");
    }
    function create(script, options) {
        var factory = Qt.createComponent("SHRUNK_URL");
        compare(factory.status, Component.Ready, factory.errorString());
        var subject = createTemporaryObject(factory, testCase, Object.assign({
            commandPath: "FIXTURE_PATH/" + script, refreshIntervalSec: 0, providerConfigStamp: "synthetic-stamp"
        }, options || {}));
        verify(subject !== null);
        var observed = createTemporaryObject(observation, testCase, {subject: subject});
        subject.snapshotReceived.connect(function(items) { observed.snapshots = observed.snapshots.concat([items]); });
        subject.failed.connect(function(message) { observed.failures = observed.failures.concat(message); });
        return observed;
    }
    function completed(observed, count) {
        tryVerify(function() { return observed.snapshots.length === count && !observed.subject.loading; }, 8000);
    }
    function failed(observed) {
        tryVerify(function() { return observed.failures.length === 1 && !observed.subject.loading; }, 8000);
    }
    function latest(observed) { return observed.snapshots[observed.snapshots.length - 1]; }

    // The shrunk fixture keeps every production code path and only shortens
    // the deadline and the sweeper, so pending work must fail or degrade on
    // schedule, late replies must be dropped, and a manual retry recovers.
    function test_pendingCommandsExpireOnScheduleAndLateRepliesAreDropped() {
        var aggregate = create("slow-first", {sourceMode: "cli"});
        failed(aggregate);
        verify(aggregate.failures[0].indexOf("usage timed out") >= 0);
        compare(aggregate.snapshots.length, 0);
        aggregate.subject.refresh(true);
        completed(aggregate, 1);
        compare(latest(aggregate)[0].account, "run 2");
        wait(2500);
        compare(aggregate.snapshots.length, 1);
        compare(aggregate.failures.length, 1);

        var roster = create("slow-first");
        failed(roster);
        verify(roster.failures[0].indexOf("provider configuration timed out") >= 0);
        compare(roster.snapshots.length, 0);
        roster.subject.refresh(true);
        completed(roster, 1);
        compare(latest(roster)[0].account, "run 3");
        wait(2500);
        compare(roster.snapshots.length, 1);
        compare(roster.failures.length, 1);

        var scoped = create("slow-first", {provider: "codex"});
        completed(scoped, 1);
        compare(scoped.failures.length, 0);
        compare(latest(scoped)[0].commandFailed, true);
        scoped.subject.refresh(true);
        completed(scoped, 2);
        compare(latest(scoped)[0].account, "run 2");
        wait(2500);
        compare(scoped.snapshots.length, 2);
        compare(scoped.failures.length, 0);
    }
}
'''

CLI = '''#!/usr/bin/env python3
import fcntl
import json
import os
from pathlib import Path
import sys
import time
name = Path(sys.argv[0]).name
args = sys.argv[1:]
run = int(os.environ["CODEXBAR_PLASMA_RUN"])
assert args[0] in ("usage", "config")
assert "--json-only" in args and args[args.index("--format") + 1] == "json"
assert all(flag in ("--json-only", "--format", "--provider", "--source", "--status", "--account")
           for flag in args if flag.startswith("--"))
if name.startswith("timeout-") and run == 1: time.sleep(124)
if name == "slow-first" and run == 1: time.sleep(1.2)
if name == "slow-second" and run == 2: time.sleep(2.5)
if args[0] == "config":
    assert args == ["config", "providers", "--format", "json", "--json-only"]
    if name == "slow-roster": time.sleep(0.3)
    if name == "broken-roster": print("null"); sys.exit(0)
    ids = ["synthetic" + str(i) for i in range(11)] if name == "queue" else ["codex", "claude"]
    if name == "aggregate-selectors": ids.append("gemini")
    print(json.dumps([] if name == "empty-roster" else [
        {"provider": key, "displayName": "Synthetic Codex" if key == "codex" else key,
         "enabled": key != "gemini"} for key in ids]))
    sys.exit(1 if name == "failed-roster" and run == 1 else 0)
provider = args[args.index("--provider") + 1] if "--provider" in args else "codex"
if name == "partial-launch-error" and provider == "claude":
    time.sleep(0.3)
    print("Synthetic scoped launch failure", file=sys.stderr)
    sys.exit(127)
if name == "fail-second" and run == 2: raise SystemExit("Synthetic usage failure")
if (name == "network-fail-second" and run == 2
        or name == "partial-network-failure" and provider == "claude" and run == 4):
    message = "Could not resolve host: synthetic.example.test"
    if "--provider" in args:
        print(json.dumps({"provider": provider,
                          "error": {"kind": "provider", "code": 1, "message": message}}))
    else:
        print(message, file=sys.stderr)
    sys.exit(1)
if name == "initial-empty-aggregate" or (name == "empty-aggregate" and run == 2):
    assert "--provider" not in args and args[args.index("--source") + 1] == "api"
    print("[]")
    sys.exit(0)
account = args[args.index("--account") + 1] if "--account" in args else "run " + str(run)
if name == "aggregate-selectors" and provider in ("all", "both"):
    ids = ["codex", "claude", "gemini"] if provider == "all" else ["codex", "claude"]
    print(json.dumps([{"provider": key, "usage": {"primary": {"usedPercent": 0}}} for key in ids]))
    sys.exit(0)
if name == "mapped": assert provider == "groqcloud"
if name in ("foreign-provider", "mixed-providers", "missing-provider"):
    matching = {"provider": "codex" if provider in ("all", "both") else provider,
                "usage": {"primary": {"usedPercent": 0}}}
    foreign = {"provider": "claude", "usage": {"primary": {"usedPercent": 99}}}
    if name == "missing-provider":
        del matching["provider"]
    print(json.dumps([foreign, matching] if name == "mixed-providers"
                     else [foreign] if name == "foreign-provider" else [matching]))
    sys.exit(0)
if name == "flags":
    assert args[args.index("--source") + 1] == "source'; literal"
    assert account == "Work  Team'; literal" and "--status" in args
if run == 1:
    if name == "rejected-arguments":
        print(json.dumps([{"provider": "cli", "source": "cli",
                           "error": {"kind": "args", "code": 1, "message": "Invalid source"}}]))
        sys.exit(1)
    if name == "malformed": print("{"); sys.exit(0)
    if name == "empty": raise SystemExit("Synthetic usage failure")
    if name == "no-records": print("null"); sys.exit(0)
    if name == "too-large": print("x" * (4 * 1024 * 1024 + 1)); sys.exit(0)
version = str(run)
if name == "queue":
    state = Path(sys.argv[0]).with_suffix(".state")
    with state.open("a+") as file:
        fcntl.flock(file, fcntl.LOCK_EX)
        file.seek(0)
        active, maximum = json.loads(file.read() or "[0, 0]")
        active += 1
        maximum = max(active, maximum)
        file.seek(0); file.truncate(); json.dump([active, maximum], file)
    time.sleep(0.3)
    with state.open("r+") as file:
        fcntl.flock(file, fcntl.LOCK_EX)
        active, maximum = json.load(file)
        file.seek(0); file.truncate(); json.dump([active - 1, maximum], file)
    version = str(maximum)
    if provider == "synthetic0": print("{"); sys.exit(0)
    if provider == "synthetic1": print("[]"); sys.exit(0)
else:
    time.sleep(0.1)
print(json.dumps({"provider": provider, "account": account, "version": version,
    "usage": {"primary": {"usedPercent": 0}, "updatedAt": "2000-01-01T00:00:00Z" if name == "ancient" else ""},
    "pace": {"primary": {"willLastToReset": False, "etaSeconds": 1800}}}))
if run == 1 and name in ("failed-valid", "failed-timeout"): sys.exit(124 if name == "failed-timeout" else 1)
'''


class UsageControllerTests(unittest.TestCase):
    def test_production_lifecycle_with_synthetic_cli(self):
        with tempfile.TemporaryDirectory(prefix="codexbar usage 'test-") as temporary:
            directory = Path(temporary)
            for name in ("fail-second", "network-fail-second", "partial-network-failure", "foreign-provider", "mixed-providers", "missing-provider", "failed-valid", "failed-timeout", "failed-roster", "ancient", "normal", "slow-roster", "flags", "mapped", "slow-first", "slow-second", "queue", "malformed", "empty",
                         "aggregate-selectors", "empty-aggregate", "initial-empty-aggregate", "rejected-arguments",
                         "no-records", "too-large", "empty-roster", "broken-roster", "partial-launch-error", "timeout-aggregate",
                         "timeout-roster", "timeout-scoped"):
                script = directory / name
                script.write_text(CLI)
                script.chmod(0o700)
            (directory / "non-executable").write_text(CLI)
            fixture = directory / "tst_usage.qml"
            fixture.write_text(QML.replace("CONTROLLER_URL", (ROOT / "contents/ui/controllers/UsageController.qml").as_uri())
                               .replace("FIXTURE_PATH", str(directory)))
            result = subprocess.run([os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
                                    env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
                                    capture_output=True, text=True, timeout=300)
            output = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, output)
            if os.environ.get("QML_TEST_REQUIRE_NO_SKIPS") == "1" and "SKIP" in output:
                self.fail("QML tests were skipped; the test environment must provide the KDE QML modules.")
            if "SKIP" in output:
                self.skipTest("UsageController needs the optional KDE QML modules")
            warnings = [line for line in output.splitlines() if "QWARN" in line
                        and 'QProcess: Destroyed while process ("/bin/sh") is still running.' not in line]
            self.assertEqual(warnings, [])

    def test_shrunk_timeouts_expire_pending_work_and_drop_late_replies(self):
        # Same production file with only the deadline and the sweeper
        # shortened, so the timeout path is observable in seconds instead of
        # minutes. The derivation reads the committed file, so a production
        # mutation propagates into the shrunk copy.
        with tempfile.TemporaryDirectory(prefix="codexbar usage shrunk 'test-") as temporary:
            directory = Path(temporary)
            script = directory / "slow-first"
            script.write_text(CLI)
            script.chmod(0o700)
            shrunk_ui = directory / "ui"
            shutil.copytree(ROOT / "contents/ui", shrunk_ui)
            controller = shrunk_ui / "controllers/UsageController.qml"
            text = controller.read_text()
            # Both rewrites tolerate whitespace and property order: pinning the
            # committed layout would make this test fail on a reformat that
            # changes no behavior, which is the defect this suite exists to
            # remove.
            shrunk, count = re.subn(
                r"(readonly\s+property\s+int\s+defaultCommandTimeoutMs\s*:\s*)\d+",
                r"\g<1>600", text)
            self.assertEqual(count, 1)
            # The sweeper is the Timer whose running: binding asks the ledger
            # for pending timeouts; scope the interval rewrite to that block.
            anchor = shrunk.index("lifecycle.hasPendingCommandTimeouts()")
            intervals = list(re.finditer(r"interval\s*:\s*\d+", shrunk[:anchor]))
            self.assertTrue(intervals, "no interval precedes the sweeper binding")
            start, end = intervals[-1].span()
            self.assertNotIn("Timer", shrunk[end:anchor],
                             "the nearest interval belongs to another Timer")
            controller.write_text(shrunk[:start] + "interval: 50" + shrunk[end:])
            fixture = directory / "tst_usage_shrunk.qml"
            fixture.write_text(QML_SHRUNK.replace("SHRUNK_URL", controller.as_uri())
                               .replace("FIXTURE_PATH", str(directory)))
            result = subprocess.run([os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
                                    env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
                                    capture_output=True, text=True, timeout=120)
            output = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, output)
            if "SKIP" in output:
                self.skipTest("UsageController needs the optional KDE QML modules")
            warnings = [line for line in output.splitlines() if "QWARN" in line
                        and 'QProcess: Destroyed while process ("/bin/sh") is still running.' not in line]
            self.assertEqual(warnings, [])


if __name__ == "__main__":
    unittest.main()

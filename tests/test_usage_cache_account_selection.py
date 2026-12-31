"""Exercise the applet's quota-cache adapters across an in-memory account selection."""

import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts/lib"))
from qml_surfaces import Surface

FUNCTIONS = (
    "copyObject", "providerMapKey", "providerIndexForID", "accountKey", "accountOptionsForProvider",
    "usageCacheContext", "applyUsageTransition", "invalidateUsageData", "restoreUsageCache",
    "commitUsageSnapshot", "failUsageRefresh", "selectAccount", "replaceProviderSnapshot",
    "providerErrorPayload", "handleProviderConfigObservation",
)

QML = '''import QtQuick
import QtTest
import "SOURCE_URL/Guards.js" as Guards
import "SOURCE_URL/ProviderNormalizer.mjs" as Normalizer
import "SOURCE_URL/ProviderOrder.js" as ProviderOrder
import "SOURCE_URL/ProviderSnapshot.js" as ProviderSnapshot
import "SOURCE_URL/UsageCache.js" as UsageCache
import "SOURCE_URL/UsageState.js" as UsageState
TestCase {
    name: "UsageCacheAccountSelection"
    // Plasma configuration survives a restart; selectedAccounts does not.
    QtObject {
        id: hostConfiguration
        property string usageCache: ""
    }
    Component {
        id: harness
        QtObject {
            id: root
            property string commandPath: "codexbar"
            property string provider: ""
            property string source: ""
            property int providerConfigRevision: 0
            property string commandSource: "codexbar usage"
            property string providerConfigStamp: "stamp"
            property var usageRestoreExclusions: ({})
            property string providerOrderRaw: ""
            property bool usageLifecycleInitialized: true
            property var providers: []
            property var selectedAccounts: ({})
            property var accountOptions: ({})
            property string lastUpdatedText: ""
            property double panelClockMs: 0
            property QtObject usageController: QtObject { function reset() {} }
            property QtObject accountsController: QtObject { function reset() {} }
            property QtObject timeLabels: QtObject { function clockTime(ms) { return String(ms) } }
            USAGE_IDENTITY_BINDING
            function i18n(text, first) { return text.replace("%1", first === undefined ? "%1" : first) }
            function normalizeProvider(item) { return ProviderSnapshot.normalize(item, Date.now()) }
            function presentProviderSnapshot(snapshot) { return snapshot }
            function markNotificationProvidersFresh(items) {}
            function markUsageSnapshotReceived(nowMs) {}
            function setNotificationProviderRefreshPending(key, value) {}
            function scheduleUsageRefresh() {}
            function providerTokenCost(providerID) { return null }
            SOURCE_FUNCTIONS
        }
    }

    function snapshot(provider, used, account) {
        var item = { provider: provider, usage: { updatedAt: new Date().toISOString(),
            primary: { usedPercent: used } } }
        if (account)
            item.account = account
        return ProviderSnapshot.normalize(item, Date.now())
    }

    function quotas(applet) {
        return applet.providers.map(function(item) {
            return item.provider + ":" + (UsageCache.hasQuota(item) ? item.rows[0].usedPercent : "-")
        }).join(",")
    }

    function restart(selection, live) {
        var applet = createTemporaryObject(harness, this, { selectedAccounts: selection || ({}) })
        if (live)
            applet.providers = live
        applet.restoreUsageCache()
        return applet
    }

    function launchWithDefaults() {
        hostConfiguration.usageCache = ""
        var applet = createTemporaryObject(harness, this)
        applet.commitUsageSnapshot([snapshot("codex", 40), snapshot("claude", 10)])
        compare(quotas(restart()), "codex:40,claude:10")
        return applet
    }

    function test_selectedAccountRefreshKeepsSiblingsAndNeverRestoresAsDefault() {
        var applet = launchWithDefaults()
        applet.selectAccount("codex", "work@example.test")
        compare(quotas(restart()), "claude:10")
        applet.commitUsageSnapshot([snapshot("codex", 80, "work@example.test"), snapshot("claude", 12)])
        compare(quotas(applet), "codex:80,claude:12")
        compare(quotas(restart()), "claude:12")
        verify(hostConfiguration.usageCache.indexOf("work@example.test") < 0)
        applet.failUsageRefresh("offline")
        compare(quotas(restart()), "claude:12")
    }

    function test_reselectKeepsLatestMeasurement_data() {
        return [
            {tag: "older-quota", used: 44, age: 120, expected: 81},
            {tag: "expired-empty", age: 25 * 60 * 60, expected: 81},
            {tag: "same-time", used: 44, age: 60, expected: 81},
            {tag: "failed-discovery", error: "unavailable", age: 10, expected: 81},
            {tag: "missing-option", missing: true, expected: 81},
            {tag: "newer-zero", used: 0, age: 10, expected: 0},
            {tag: "newer-empty", age: 10, expected: "-"}
        ]
    }

    function test_reselectKeepsLatestMeasurement(data) {
        var applet = launchWithDefaults()
        applet.selectAccount("codex", "Work")
        var now = Date.now()
        var live = snapshot("codex", 81, "Work")
        live.updatedAt = new Date(now - 60000).toISOString()
        applet.commitUsageSnapshot([live, snapshot("claude", 12)])
        if (!data.missing) {
            var usage = {updatedAt: new Date(now - data.age * 1000).toISOString()}
            if (data.used !== undefined)
                usage.primary = {usedPercent: data.used}
            var option = ProviderSnapshot.normalize({provider: "codex", account: "Work",
                usage: usage, error: data.error ? {message: data.error} : null}, now)
            applet.accountOptions = {codex: [option]}
        }
        applet.selectAccount("codex", "Work")
        compare(quotas(applet), "codex:" + data.expected + ",claude:12")
        applet.failUsageRefresh("offline")
        compare(quotas(applet), "codex:" + data.expected + ",claude:12")
        compare(applet.providers[0].usageStale, data.expected !== "-")
        compare(quotas(restart()), "claude:12")
    }

    function test_reselectAfterFailedRetryCannotUndoAnEmptyResult() {
        var applet = launchWithDefaults()
        var old = snapshot("codex", 44, "Work")
        old.updatedAt = new Date(Date.now() - 60000).toISOString()
        applet.accountOptions = {codex: [old]}
        applet.selectAccount("codex", "Work")
        compare(quotas(applet), "codex:44,claude:10")
        var cleared = ProviderSnapshot.normalize({provider: "codex", account: "Work", usage: {}}, Date.now())
        applet.commitUsageSnapshot([cleared, snapshot("claude", 12)])
        applet.failUsageRefresh("offline")
        applet.selectAccount("codex", "Work")
        compare(quotas(applet), "codex:-,claude:12")
        applet.failUsageRefresh("offline")
        compare(quotas(applet), "codex:-,claude:12")

        var failedAt = applet.providers[0].usageReceivedAtMs
        tryVerify(function() { return Date.now() > failedAt })
        applet.accountOptions = {codex: [snapshot("codex", 0, "Work")]}
        applet.selectAccount("codex", "Work")
        compare(quotas(applet), "codex:0,claude:12")
    }

    function test_emptyStartupSuccessCannotBeUndoneByDelayedCacheRestore_data() {
        return [{tag: "empty-success", failAfterSuccess: false},
            {tag: "failed-retry-after-empty-success", failAfterSuccess: true}]
    }

    function test_emptyStartupSuccessCannotBeUndoneByDelayedCacheRestore(data) {
        launchWithDefaults()
        var applet = createTemporaryObject(harness, this, {providerConfigStamp: ""})
        applet.commitUsageSnapshot([])
        if (data.failAfterSuccess)
            applet.failUsageRefresh("offline")
        applet.handleProviderConfigObservation("stamp", true)
        compare(quotas(applet), "")
        compare(hostConfiguration.usageCache, "")
        compare(applet.lastUpdatedText, "")
        compare(quotas(restart()), "")
    }

    function test_failedStartupStillRestoresCachedQuotas() {
        launchWithDefaults()
        var applet = createTemporaryObject(harness, this, {providerConfigStamp: ""})
        applet.failUsageRefresh("offline")
        applet.handleProviderConfigObservation("stamp", true)
        compare(quotas(applet), "codex:40,claude:10")
        verify(applet.providers.every(function(item) { return item.usageStale }))
    }

    function test_failedRetriesCannotRestoreAQuotaRemovedBeforeTheFirstChecksum() {
        launchWithDefaults()
        var applet = createTemporaryObject(harness, this, {providerConfigStamp: ""})
        var empty = ProviderSnapshot.normalize({provider: "codex", usage: {}}, Date.now())
        applet.commitUsageSnapshot([empty, snapshot("claude", 0)])
        applet.failUsageRefresh("offline")
        applet.failUsageRefresh("offline")
        compare(quotas(applet), "codex:-,claude:0")
        applet.handleProviderConfigObservation("stamp", true)
        compare(quotas(applet), "codex:-,claude:0")
        compare(applet.providers[0].error, "offline")
        verify(!applet.providers[0].usageStale)
        verify(applet.providers[1].usageStale)
        compare(quotas(restart()), "claude:0")
    }

    function test_failedRefreshUnderSelectionKeepsSiblings() {
        var applet = launchWithDefaults()
        applet.selectAccount("codex", "work@example.test")
        applet.failUsageRefresh("offline")
        compare(quotas(restart()), "claude:10")
    }

    function test_partialRefreshCannotReviveClearedQuota() {
        launchWithDefaults()
        var applet = createTemporaryObject(harness, this, {providerConfigStamp: ""})
        var empty = ProviderSnapshot.normalize({provider: "codex", usage: {}}, Date.now())
        applet.commitUsageSnapshot([empty])
        applet.commitUsageSnapshot([snapshot("claude", 1)])
        applet.handleProviderConfigObservation("stamp", true)
        compare(quotas(applet), "claude:1")
        compare(quotas(restart()), "claude:1")
    }

    function test_retryBeforeChecksumRespectsAccountEvidence_data() {
        return [
            {tag: "anonymous", account: "", expected: "codex:40,claude:10"},
            {tag: "identified", account: "work@example.test", expected: "codex:-,claude:10"}
        ]
    }

    function test_retryBeforeChecksumRespectsAccountEvidence(data) {
        launchWithDefaults()
        var applet = createTemporaryObject(harness, this, {providerConfigStamp: ""})
        var failure = ProviderSnapshot.normalize({provider: "codex", account: data.account,
            error: {message: "offline"}}, Date.now())
        applet.commitUsageSnapshot([failure])
        applet.failUsageRefresh("retry failed")
        applet.handleProviderConfigObservation("stamp", true)
        compare(quotas(applet), data.expected)
        compare(applet.providers[0].error, "retry failed")
        verify(applet.providers[1].usageStale)
        compare(quotas(restart()), data.account ? "claude:10" : data.expected)
    }

    function test_returnToDefaultBeforeChecksumKeepsInvalidation() {
        launchWithDefaults()
        var applet = createTemporaryObject(harness, this, {providerConfigStamp: ""})
        applet.selectAccount("codex", "work@example.test")
        applet.selectAccount("codex", "")
        applet.failUsageRefresh("offline")
        applet.handleProviderConfigObservation("stamp", true)
        compare(quotas(applet), "claude:10")
        compare(quotas(restart()), "claude:10")
    }

    function test_returningToDefaultPersistsTheProviderAgain() {
        var applet = launchWithDefaults()
        applet.selectAccount("codex", "work@example.test")
        applet.commitUsageSnapshot([snapshot("codex", 80, "work@example.test"), snapshot("claude", 12)])
        applet.selectAccount("codex", "")
        compare(quotas(restart()), "claude:12")
        applet.commitUsageSnapshot([snapshot("codex", 45), snapshot("claude", 13)])
        compare(quotas(restart()), "codex:45,claude:13")
    }

    function test_lateRestoreNeverLeaksDefaultQuotaIntoSelectedAccount() {
        launchWithDefaults()
        var failure = ProviderSnapshot.normalize({ provider: "codex",
            error: { code: 1, kind: "provider", message: "offline" } }, Date.now())
        var applet = restart({ codex: "work@example.test" }, [failure])
        compare(quotas(applet), "codex:-,claude:10")
        verify(applet.providers[1].usageStale)
        compare(quotas(restart()), "claude:10")
        // Start again with both defaults cached, this time without a live result.
        launchWithDefaults()
        compare(quotas(restart({ codex: "work@example.test" })), "claude:10")
        // The late restore republishes without the override's default quota.
        compare(quotas(restart()), "claude:10")
    }
}
'''


class UsageCacheAccountSelectionTests(unittest.TestCase):
    def test_root_cache_adapters_survive_account_selection_restart(self):
        surface = Surface("applet", ROOT)
        main = ROOT / "contents/ui/main.qml"
        source = surface.texts[main]
        surface.texts = {main: source}
        functions = []
        for name in FUNCTIONS:
            signature = re.search(r"function " + name + r"\([^)]*\)", source).group(0)
            functions.append(signature + " {" + surface.function_body(name) + "}")
        binding = re.search(r"^ *readonly property string usageIdentityContext:[^\n]*\n[^\n]*$",
                            source, re.M).group(0)
        qml = QML.replace("SOURCE_URL", (ROOT / "contents/ui").as_uri())
        qml = qml.replace("USAGE_IDENTITY_BINDING", binding.strip())
        qml = qml.replace("SOURCE_FUNCTIONS", "\n".join(functions))
        qml = qml.replace("Plasmoid.configuration", "hostConfiguration")
        with tempfile.TemporaryDirectory(prefix="codexbar-cache-selection-") as temporary:
            fixture = Path(temporary) / "tst_usage_cache_account_selection.qml"
            fixture.write_text(qml)
            result = subprocess.run(
                [os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
                env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
                capture_output=True, text=True, timeout=30)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()

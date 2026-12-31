"""Keep cached account forecasts tied to the time their rows were received."""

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
    "presentUsageWindow", "replaceProviderSnapshot", "runOutTextForRow", "paceEtaText",
    "selectAccount", "providerMapKey", "providerIndexForID", "copyObject",
    "accountKey", "accountOptionsForProvider", "markUsageSnapshotReceived",
)

QML = '''import QtQuick
import QtTest
import "SOURCE_URL/components" as Components
import "SOURCE_URL/ProviderNormalizer.mjs" as Normalizer
import "SOURCE_URL/ProviderSnapshot.js" as ProviderSnapshot
import "SOURCE_URL/Guards.js" as Guards
import "SOURCE_URL/PanelDisplay.js" as PanelDisplay
import "SOURCE_URL/ProviderOrder.js" as ProviderOrder
import "SOURCE_URL/UsageCache.js" as UsageCache
import "SOURCE_URL/PrivacyPresentation.js" as PrivacyPresentation
TestCase {
    name: "ForecastClock"
    Component {
        id: harness
        QtObject {
            id: root
            property QtObject usageWindowText: Components.UsageWindowText {
                function i18n() { return root.i18n.apply(root, arguments); }
                function i18np(one, many, count) { return root.i18np(one, many, count); }
            }
            property var providers: []
            property var selectedAccounts: ({})
            property var accountOptions: ({})
            property string providerOrderRaw: ""
            property double testNowMs: Date.UTC(2026, 8, 12, 12)
            property double panelClockMs: testNowMs

            SOURCE_FUNCTIONS

            function i18n(text, value) {
                return value === undefined ? text : text.replace("%1", value);
            }
            function i18np(one, many, count) { return i18n(count === 1 ? one : many, count); }
            function resetText() { return ""; }
            function paceSummaryPartsText() { return ""; }
            function providerTokenCost() { return null; }
            function presentProviderSnapshot(snapshot) {
                var row = presentUsageWindow(snapshot.rows[0], snapshot.provider);
                return Object.assign({}, snapshot, {rows: [row], primaryRow: row});
            }
            function invalidateUsageData() { providers = []; }
            function setNotificationProviderRefreshPending() {}
            function scheduleUsageRefresh() {}
        }
    }

    function test_cachedAccountKeepsItsForecastClock_data() {
        return [
            {tag: "cached-account", elapsedMinutes: 15, privateMode: false, expected: "15 minutes"},
            {tag: "private-account", elapsedMinutes: 15, privateMode: true, expected: "15 minutes"},
            {tag: "expired-forecast", elapsedMinutes: 35, privateMode: false, expected: "now"},
            {tag: "fresh-account", elapsedMinutes: 0, privateMode: false, expected: "30 minutes"}
        ];
    }

    function test_cachedAccountKeepsItsForecastClock(data) {
        var applet = createTemporaryObject(harness, this);
        // Account discovery normalizes rows before storing the picker options.
        var row = ProviderSnapshot.windowSnapshot({usedPercent: 85}, {
            expectedUsedPercent: 60, willLastToReset: false, etaSeconds: 1800
        }, true, "primary", "Session", applet.testNowMs);
        applet.accountOptions = {codex: [{
            provider: "codex", account: "Synthetic account", accountKey: "Synthetic account",
            rows: [row], updatedAt: "", error: ""
        }]};
        // A newer usage refresh belongs to another account; it cannot restart
        // the forecast stored by the earlier account-discovery response.
        applet.testNowMs += data.elapsedMinutes * 60000;
        applet.markUsageSnapshotReceived();
        applet.selectAccount("codex", "Synthetic account");
        compare(applet.providers.length, 1);
        compare(applet.providers[0].accountKey, "Synthetic account");
        var selectedRow = applet.providers[0].rows[0];
        compare(selectedRow.usedPercent, 85);
        compare(selectedRow.paceEtaSeconds, 1800);
        var presented = PrivacyPresentation.quota(selectedRow, data.privateMode, "Usage");
        compare(applet.runOutTextForRow(presented), data.expected);
        // Further updates elsewhere must not restart the same row's timer.
        applet.testNowMs += 60000;
        applet.markUsageSnapshotReceived();
        compare(applet.runOutTextForRow(presented), data.elapsedMinutes >= 30
            ? "now" : (29 - data.elapsedMinutes) + " minutes");
    }
}
'''

POPUP_PACE_QML = '''import QtQuick
import QtTest
import "SOURCE_URL/components" as Components
import "SOURCE_URL/CostTrust.mjs" as CostTrust
import "SOURCE_URL/ProviderNormalizer.mjs" as Normalizer
import "SOURCE_URL/ProviderSnapshot.js" as ProviderSnapshot
import "SOURCE_URL/PacePresentation.js" as PacePresentation
import "SOURCE_URL/PrivacyPresentation.js" as PrivacyPresentation
import "SOURCE_URL/Guards.js" as Guards
TestCase {
    name: "PopupPaceClock"
    when: windowShown
    visible: true
    width: 540
    height: 200
    property list<var> nativePaceParts: [
        {kind: "expected", percent: 40}, {kind: "runsOut", seconds: 7200}
    ]
    Component {
        id: usageComponent
        Components.ProviderUsageRow {
            required property var clockOwner
            showPace: true
            hideable: false
            percentText: ""
            paceText: clockOwner.usagePaceText(rowData)
            resetText: ""
            confidenceText: ""
            shownPercent: 0
            markerPercent: -1
            meterColor: "blue"
            warningMarkers: []
            meterTrackHeight: 8
            secondaryTextOpacity: 0.7
            function i18n(text, value) { return value === undefined ? text : text.replace("%1", value); }
        }
    }
    function findItem(item, name) {
        if (item.objectName === name) return item;
        for (var child of item.children) {
            var found = findItem(child, name);
            if (found) return found;
        }
        return null;
    }
    Component {
        id: harness
        QtObject {
            id: root
            property QtObject usageWindowText: Components.UsageWindowText {
                function i18n() { return root.i18n.apply(root, arguments); }
                function i18np(one, many, count) { return root.i18np(one, many, count); }
            }
            property double receivedAtMs: Date.UTC(2026, 8, 24, 12)
            property double panelClockMs: receivedAtMs
            property bool privacyMode: false
            property QtObject rateWindowLabels: QtObject {
                function labelForLane() { return "Usage"; }
            }

            SOURCE_FUNCTIONS

            function i18n(text, value) {
                return value === undefined ? text : text.replace("%1", value);
            }
            function i18np(one, many, count) { return i18n(count === 1 ? one : many, count); }
            function resetText() { return ""; }
            function providerDisplayTitle() { return "Claude"; }
            function statusBadgeText() { return ""; }
            function costHistoryWindowLabel(item, days) { return days + " days"; }
            function costLine(label, cost, tokens) { return label + " " + tokens; }
            function costValueLine(cost, tokens) { return String(tokens); }
            function tokenCostHint(provider) { return provider; }
            function providerKey(value) { return value; }
        }
    }

    function test_popupRunOutFollowsTheClock_data() {
        return [
            {tag: "later", elapsedMinutes: 90, expected: "Expected so far: 40% · Limit expected in 30 minutes"},
            {tag: "passed", elapsedMinutes: 150, expected: "Expected so far: 40% · Limit expected now"},
            {tag: "private later", privateMode: true, elapsedMinutes: 90, expected: "Expected so far: 40% · Limit expected in 30 minutes"},
            {tag: "private passed", privateMode: true, elapsedMinutes: 150, expected: "Expected so far: 40% · Limit expected now"},
            {tag: "native sequence", nativeParts: true, elapsedMinutes: 90, expected: "Expected so far: 40% · Limit expected in 30 minutes"},
            {tag: "private native sequence", nativeParts: true, privateMode: true, elapsedMinutes: 90,
                expected: "Expected so far: 40% · Limit expected in 30 minutes"}
        ];
    }

    function test_privatePlaceholderKeepsItsMeaning() {
        var applet = createTemporaryObject(harness, this, {privacyMode: true});
        function placeholder(kind) {
            return applet.providerPresentation(
                {provider: "claude", rows: [], placeholderKind: kind, placeholder: "raw"}).placeholder;
        }
        compare(placeholder("noUsage"), "No usage yet");
        compare(placeholder("limitsUnavailable"), "Limits not available");
    }

    function test_privateProviderCostReadsEachDayOnce() {
        var applet = createTemporaryObject(harness, this);
        var reads = 0;
        var model = {label: "raw model", tokens: 10};
        var cost = {provider: "claude", title: "raw title", historyDays: 30,
            today: {tokens: 10}, totals: {tokens: 300}, models: [model],
            projects: {rows: [{label: "raw project", tokens: 300}]}, daily: []};
        for (var i = 0; i < cost.historyDays; i++) {
            cost.daily.push({models: [model], get tokens() { reads++; return 10; }});
        }
        var item = {provider: "claude", account: "raw account", rows: [], tokenCost: cost};
        var original = JSON.stringify(item);
        reads = 0;
        verify(applet.providerPresentation(item) === item);
        verify(applet.costPresentation(cost) === cost);
        compare(reads, 0);

        applet.privacyMode = true;
        var presented = applet.providerPresentation(item);
        compare(reads, cost.daily.length);
        verify(!JSON.stringify(presented).includes("raw"));
        var result = presented.tokenCost;
        compare(result.title, "Cost");
        compare(result.sessionLine, "Today 10");
        compare(result.monthLine, "30 days 300");
        compare(result.windowValueLine, "300");
        compare(result.models[0].label, "Model 1");
        compare(result.tokenRanking.rows[0].label, "Model 1");
        compare(result.projects.rows[0].label, "Project 1");
        compare(result.daily.length, cost.daily.length);
        for (var day of result.daily) {
            compare(day.tokens, 10);
            compare(day.models[0].label, "Model 1");
            compare(day.tokenRanking.rows[0].label, "Model 1");
        }

        reads = 0;
        var spend = applet.costPresentation(cost);
        compare(reads, cost.daily.length);
        compare(spend, result);
        compare(JSON.stringify(item), original);
    }

    function test_privateNullCostStaysNull() {
        var applet = createTemporaryObject(harness, this, {privacyMode: true});
        compare(applet.providerPresentation({provider: "claude", rows: [], tokenCost: null}).tokenCost, null);
        compare(applet.costPresentation(null), null);
    }

    // No periodic refresh (or a long interval) keeps one snapshot on screen.
    // Its reset line counts down, so the run-out line beside it must as well.
    function test_popupRunOutFollowsTheClock(data) {
        var applet = createTemporaryObject(harness, this);
        var snapshot = ProviderSnapshot.windowSnapshot({usedPercent: 70}, {
            expectedUsedPercent: 40, willLastToReset: false, etaSeconds: 7200
        }, true, "primary", "Session", applet.receivedAtMs, "percentOnly");
        if (data.nativeParts) snapshot.paceParts = nativePaceParts;
        var row = applet.presentUsageWindow(snapshot, "claude");
        applet.privacyMode = !!data.privateMode;
        row = applet.providerPresentation({provider: "claude", rows: [row], primaryRow: row}).rows[0];
        var view = createTemporaryObject(usageComponent, this, {clockOwner: applet, rowData: row, width: 500});
        verify(view !== null);
        // Preserve the snapshot's JavaScript arrays across the creation map.
        view.rowData = row;
        var label = findItem(view, "usagePaceLabel");
        verify(label !== null);
        compare(label.text, "Expected so far: 40% · Limit expected in 2 hours");
        applet.panelClockMs = applet.receivedAtMs + data.elapsedMinutes * 60000;
        compare(label.text, data.expected);
    }
}
'''

IDLE_CLOCK_QML = '''import QtQuick
import QtTest
import "SOURCE_URL/UsageAnalysis.js" as Analysis
TestCase {
    name: "IdleClock"
    Component {
        id: harness
        Item {
            id: root
            property var providers: []
            property double testNowMs: new Date(2026, 8, 14, 23, 59).getTime()
            property double panelClockMs: new Date(2026, 8, 14, 23, 59).getTime()
            property int panelClockIntervalMs: 1
            function expireStaleUsage() {}
            Timer { TIMER_BODY }
        }
    }

    // Local cost history stays available without quota providers, so its
    // seven-day comparison must follow midnight without them too.
    function test_costComparisonCrossesMidnightWithoutProviders() {
        var applet = createTemporaryObject(harness, this);
        var daily = [];
        for (var day = 1; day <= 15; day++) {
            daily.push({label: "2026-09-" + ("0" + day).slice(-2), cost: day, tokens: day, currency: "USD"});
        }
        var costs = [{provider: "codex", historyDays: 30, currency: "USD", daily: daily,
            totals: {cost: 120, tokens: 120, currency: "USD"}}];
        var before = JSON.stringify(Analysis.comparison(costs, true, applet.panelClockMs));
        applet.testNowMs += 2 * 60000;
        var expected = JSON.stringify(Analysis.comparison(costs, true, applet.testNowMs));
        verify(before !== expected);
        tryCompare(applet, "panelClockMs", applet.testNowMs, 1000);
    }
}
'''


def run_qml(test, qml, name):
    with tempfile.TemporaryDirectory(prefix="codexbar-forecast-clock-") as temporary:
        fixture = Path(temporary) / name
        fixture.write_text(qml)
        result = subprocess.run(
            [os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
            env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
            capture_output=True, text=True, errors="replace", timeout=30)
        test.assertEqual(result.returncode, 0, result.stdout + result.stderr)


class ForecastClockTests(unittest.TestCase):
    def test_cached_account_forecast_uses_its_own_receipt_time(self):
        applet = Surface("applet", ROOT)
        main = ROOT / "contents/ui/main.qml"
        source = applet.texts[main]
        applet.texts = {main: source}
        functions = []
        for name in FUNCTIONS:
            signature = re.search(r"function " + name + r"\([^)]*\)", source).group(0)
            # Replace only the wall-clock read so every case has a fixed time.
            body = applet.function_body(name).replace("Date.now()", "testNowMs")
            functions.append(signature + " {" + body + "}")
        qml = QML.replace("SOURCE_URL", (ROOT / "contents/ui").as_uri())
        qml = qml.replace("SOURCE_FUNCTIONS", "\n".join(functions))
        run_qml(self, qml, "tst_forecast_clock.qml")

    def test_popup_pace_line_counts_down_like_the_panel(self):
        applet = Surface("applet", ROOT)
        main = ROOT / "contents/ui/main.qml"
        source = applet.texts[main]
        applet.texts = {main: source}
        functions = []
        for name in ("presentUsageWindow", "paceSummaryPartsText", "paceEtaText", "copyObject",
                     "usagePaceText", "providerPresentation", "costPresentation", "localizePrivateCost"):
            match = re.search(r"function " + name + r"\([^)]*\)", source)
            if match:
                functions.append(match.group(0) + " {" + applet.function_body(name) + "}")
        qml = POPUP_PACE_QML.replace("SOURCE_URL", (ROOT / "contents/ui").as_uri())
        qml = qml.replace("SOURCE_FUNCTIONS", "\n".join(functions))
        run_qml(self, qml, "tst_popup_pace_clock.qml")

    def test_clock_runs_without_quota_providers(self):
        body = Surface("applet", ROOT).id_block("panelClockTimer").replace("Date.now()", "root.testNowMs")
        qml = IDLE_CLOCK_QML.replace("SOURCE_URL", (ROOT / "contents/ui").as_uri())
        run_qml(self, qml.replace("TIMER_BODY", body), "tst_idle_clock.qml")


if __name__ == "__main__":
    unittest.main()

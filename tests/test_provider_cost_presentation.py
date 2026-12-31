"""Exercise production cost/credit presentation and the configuration write boundary."""

import gettext
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
sys.path.insert(0, str(ROOT / "scripts/lib"))
from compile_translations import compile_catalogs
from qml_surfaces import Surface


COST_CATALOG_QML = '''import QtQuick
import QtTest
import "SOURCE_URL/CostAmounts.mjs" as CostAmounts
import "SOURCE_URL/components" as Components
TestCase {
    id: testCase
    name: "ProviderCostDetailsCatalogs"
    Components.ProviderCostDetails {
        id: providerCostDetails
        numberFormat: testCase.costNumberFormat
        function i18n(source) { return testCase.i18n.apply(testCase, arguments); }
        function i18np(one, many, count) { return testCase.i18np(one, many, count); }
    }
    property var messages: ({})
    property var plurals: ({})
    property var costNumberFormat: CostAmounts.numberFormat(",", ".")
    function i18n(source) {
        var text = messages[source] || source;
        for (var i = 1; i < arguments.length; i++)
            text = text.replace("%" + i, String(arguments[i]));
        return text;
    }
    function i18np(one, many, count) {
        compare(one, "%1 available");
        compare(many, "%1 available");
        return plurals[count].replace("%1", String(count));
    }
    function test_sections_data() { return CASES; }
    function test_sections(data) {
        messages = data.messages;
        plurals = data.plurals;
        for (var row of data.rows)
            compare(providerCostDetails.costSection(row.provider, row.cost), row.expected, row.provider);
        for (var count of data.counts)
            compare(providerCostDetails.resetSection("codex", {availableCount: count.input}), count.expected);
        compare(providerCostDetails.resetSection("claude", {availableCount: 2}), null);
        compare(providerCostDetails.resetSection("codex", {availableCount: 0}), null);
        var monthly = providerCostDetails.creditLimitRow({title: "", used: 0, remaining: 1000,
            limit: 1000, usedPercent: 0, leftPercent: 100, resetsAt: "future-reset"});
        compare(monthly.label, data.monthlyTitle);
        compare(monthly.summaryText, data.monthlySummary);
        compare(monthly.usedPercent, 0);
        compare(monthly.leftPercent, 100);
        compare(monthly.resetsAt, "future-reset");
    }
}
'''


class ProviderCostPresentationTests(unittest.TestCase):
    def test_cost_and_reset_details_preserve_translated_sections(self):
        with tempfile.TemporaryDirectory(prefix="codexbar-cost-labels-") as temporary:
            directory = Path(temporary)
            compile_catalogs(directory / "locale")
            cases = []
            for language in ("en", "it", "fr", "de", "es", "pt_BR"):
                catalog = gettext.translation("plasma_applet_app.codexbar.plasma", directory / "locale",
                                              languages=[language], fallback=language == "en")
                messages = {key: value for key, value in getattr(catalog, "_catalog", {}).items()
                            if isinstance(key, str)}

                def text(source, *values):
                    result = catalog.gettext(source)
                    for index, value in enumerate(values, 1):
                        result = result.replace("%" + str(index), str(value))
                    return result

                def section(title, percent, spend, percent_line="", personal=""):
                    return {"title": text(title), "percentUsed": percent, "spendLine": spend,
                            "percentLine": percent_line, "personalSpendLine": personal}

                rows = [
                    {"provider": "claude", "cost": {"used": 25, "limit": 100, "personalUsed": 12},
                     "expected": section("Extra usage", 25,
                                         text("%1: %2 / %3", text("This month"), "$25.00", "$100.00"),
                                         text("%1% used", 25), text("Your spend: %1", "$12.00"))},
                    {"provider": "factory", "cost": {"used": 12.5, "limit": 100, "currencyCode": "EUR",
                                                        "period": "Extra usage balance"},
                     "expected": section("Extra usage", -1, text("Balance: %1", "EUR 12.50"))},
                    {"provider": "opencodego", "cost": {"used": 12.5, "limit": 100, "period": "Zen balance"},
                     "expected": section("Zen balance", -1, text("Balance: %1", "$12.50"))},
                    {"provider": "minimax", "cost": {"used": 12.5, "limit": 100, "period": "MiniMax points balance"},
                     "expected": section("Credits", -1, text("Balance: %1", 13))},
                    {"provider": "openai", "cost": {"used": 0, "period": "Billing cycle"},
                     "expected": section("API spend", -1, text("%1: %2", "Billing cycle", "$0.00"))},
                    {"provider": "future-provider", "cost": {"used": 10, "limit": 20, "currencyCode": "Quota",
                                                                "period": "Today"},
                     "expected": section("Quota usage", 50, text("%1: %2 / %3", text("Today"), 10, 20),
                                         text("%1% used", 50))},
                    {"provider": "future-provider", "cost": {"used": 2, "currencyCode": "Quota"},
                     "expected": section("Extra usage", -1, text("%1: %2", text("This month"), 2))},
                    {"provider": "claude", "cost": {"used": -1, "limit": 10, "personalUsed": 0,
                                                       "period": "last 30 days"},
                     "expected": section("Extra usage", 0,
                                         text("%1: %2 / %3", text("Last 30 days"), "-$1.00", "$10.00"),
                                         text("%1% used", 0))},
                    {"provider": "litellm", "cost": {"used": 10, "limit": 0}, "expected": None},
                    {"provider": "manus", "cost": {"used": 10, "limit": 100}, "expected": None},
                    {"provider": "codex", "cost": {"used": False, "limit": 100}, "expected": None},
                ]
                plural_messages = {count: catalog.ngettext("%1 available", "%1 available", count)
                                   for count in (0, 1, 2)}
                counts = [{"input": count, "expected": {"title": text("Reset credits"),
                            "line": plural_messages[rounded].replace("%1", str(rounded))}}
                          for count, rounded in ((1, 1), ("2", 2), (1.6, 2), (0.2, 0))]
                cases.append({"tag": language, "messages": messages, "plurals": plural_messages,
                              "rows": rows, "counts": counts,
                              "monthlyTitle": text("Monthly credit limit"),
                              "monthlySummary": text("Used: %1, remaining: %2 of %3", "0", "1,000", "1,000")})
            fixture = directory / "tst_provider_cost_catalogs.qml"
            fixture.write_text(COST_CATALOG_QML.replace("SOURCE_URL", (ROOT / "contents/ui").as_uri())
                               .replace("CASES", json.dumps(cases)))
            result = subprocess.run(
                [os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
                env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
                capture_output=True, text=True, timeout=30)
            output = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, output)
            self.assertNotIn("SKIP", output)
            warnings = [line for line in output.splitlines() if "QWARN" in line and not (
                'kf.kirigami.platform: Failed to find a Kirigami platform plugin' in line
            )]
            self.assertEqual(warnings, [])

    def test_monthly_credit_amounts_remain_visible_without_pace(self):
        delegate = Surface("applet", ROOT).id_block("providerUsageDelegate")
        qml = r'''import QtQuick
import QtTest
import org.kde.kirigami as Kirigami
import "SOURCE_URL/components" as Components
import "SOURCE_URL/CostAmounts.mjs" as CostAmounts
import "SOURCE_URL/ThemeContrast.js" as ThemeContrast
TestCase {
    id: fullRoot
    property alias applet: applet
    function i18n(text) { return applet.i18n.apply(applet, arguments); }
    function hideUsageRow(index, row, keyboardFocused) {
        applet.hideRequests = applet.hideRequests.concat([{provider: applet.presentedProviderData.provider, label: row.label}]);
    }
    name: "CreditUsageRow"
    Components.UsageWindowText {
        id: usageLabels
        function i18n(source) { return applet.i18n.apply(applet, arguments); }
    }
    Components.ProviderCostDetails {
        id: providerCostDetails
        numberFormat: CostAmounts.numberFormat(",", ".")
        function i18n(source) { return applet.i18n.apply(applet, arguments); }
    }
    when: windowShown
    visible: true
    width: 540
    height: 300
    QtObject {
        id: applet
        property bool showPopupPace: true
        property var presentedProviderData: ({provider: "codex"})
        property var hideRequests: []
        property bool quotaWarning: false
        property bool usageBarsShowUsed: false
        property int quotaWarningPercent: 80
        property int quotaCriticalPercent: 95
        property color brandColor: "blue"
        property real secondaryTextOpacity: 0.7
        property int meterTrackHeight: 7
        function i18n(source) {
            for (var i = 1; i < arguments.length; i++)
                source = source.replace("%" + i, String(arguments[i]));
            return source;
        }
        function popupUsageRowHideable(row) { return row.lane === "primary"; }
        function providerReadableColor() { return brandColor; }
        function displayPercent(row) { return usageBarsShowUsed ? row.usedPercent : row.leftPercent; }
        function paceMarkerPercent() { return -1; }
        function resetTextForRow(row) { return row.resetsAt || ""; }
        function withAlpha(color, alpha) { return Qt.rgba(color.r, color.g, color.b, alpha); }
        function usagePercentText(row) { return usageLabels.percentText(row, usageBarsShowUsed); }
        function usageConfidenceText(row) { return usageLabels.confidenceText(row); }
        function quotaMeterColor() { return quotaWarning ? "red" : brandColor; }
        function quotaWarningMarkers(row) { return row.warningMarkers || []; }
        function statusBadgeColor() { return Qt.rgba(1, 0, 0, 1); }
        function usagePaceText(row) { return row.pace; }
    }
    Component { USAGE_DELEGATE }
    function hasVisibleText(item, text) {
        if (!item.visible) return false;
        if (item.text === text) return true;
        for (var child of item.children)
            if (hasVisibleText(child, text)) return true;
        return false;
    }
    function init() {
        applet.showPopupPace = true;
        applet.presentedProviderData = ({provider: "codex"});
        applet.hideRequests = [];
        applet.quotaWarning = false;
        applet.usageBarsShowUsed = false;
        applet.brandColor = "blue";
    }
    function test_sharedDelegateTracksPresentationAndRoutesTheCurrentHideRequest() {
        var model = {lane: "primary", label: "Session", hasPercent: true,
            usedPercent: 15, leftPercent: 85, pace: "On pace", resetsAt: "in 7d"};
        var row = createTemporaryObject(providerUsageDelegate, fullRoot, {index: 0, modelData: model, width: 500});
        verify(row !== null);
        var fill = findChild(row, "usageBarFill");
        var percent = findChild(row, "usagePercentLabel");
        var hide = findChild(row, "hideUsageRowButton");
        compare(row.shownPercent, 85);
        verify(percent.text.indexOf("85") >= 0);
        compare(row.warningMarkers.length, 0);
        compare(row.meterColor, applet.brandColor);
        applet.brandColor = "green";
        tryCompare(fill, "color", applet.brandColor);
        applet.usageBarsShowUsed = true;
        compare(row.shownPercent, 15);
        verify(percent.text.indexOf("15") >= 0);
        applet.usageBarsShowUsed = false;
        compare(row.shownPercent, 85);
        verify(hide.visible);
        hide.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        compare(applet.hideRequests, [{provider: "codex", label: "Session"}]);

        applet.presentedProviderData = ({provider: "claude"});
        applet.quotaWarning = true;
        row.modelData = {lane: "primary", label: "Weekly", hasPercent: true,
            usedPercent: 98, leftPercent: 2, pace: "Runs out now", resetsAt: "in 1d",
            warningMarkers: [{percent: 20, severity: "major"}]};
        compare(row.shownPercent, 2);
        verify(percent.text.indexOf("2") >= 0);
        compare(row.meterColor, Qt.rgba(1, 0, 0, 1));
        var track = Qt.tint(row.Kirigami.Theme.backgroundColor, findChild(row, "usageBar").color);
        tryCompare(fill, "color", ThemeContrast.readableAccentColor(row.meterColor, track, row.Kirigami.Theme.textColor));
        verify(fill.color.r > fill.color.g && fill.color.r > fill.color.b);
        verify(ThemeContrast.contrastRatio(fill.color, track) >= 3);
        compare(row.warningMarkers.length, 1);
        compare(row.warningMarkers[0].percent, 20);
        compare(row.warningMarkers[0].color.a, 0.72);
        compare(row.warningDescription, "Critical at 95% used");
        applet.quotaCriticalPercent = 91;
        compare(row.warningDescription, "Critical at 91% used");
        compare(row.resetText, "in 1d");
        compare(row.paceText, "Runs out now");
        mouseClick(hide);
        compare(applet.hideRequests, [
            {provider: "codex", label: "Session"}, {provider: "claude", label: "Weekly"}]);
        applet.showPopupPace = false;
        verify(!findChild(row, "usagePaceLabel").visible);
        applet.showPopupPace = true;
        verify(findChild(row, "usagePaceLabel").visible);
    }
    function test_summaryAndForecastSettingsAreIndependent() {
        var limit = {title: "Monthly credit limit", used: 15, remaining: 85,
            limit: 100, usedPercent: 15, leftPercent: 85, resetsAt: "in 7d"};
        var row = createTemporaryObject(providerUsageDelegate, fullRoot,
            {index: 0, modelData: providerCostDetails.creditLimitRow(limit), width: 500});
        verify(row !== null);
        wait(0);
        verify(hasVisibleText(row, "Used: 15, remaining: 85 of 100"));
        applet.showPopupPace = false;
        verify(hasVisibleText(row, "Used: 15, remaining: 85 of 100"));
        verify(hasVisibleText(row, "in 7d"));
        row.modelData = {label: "Session", hasPercent: true, usedPercent: 15,
            leftPercent: 85, pace: "Runs out in 1h", resetsAt: "in 7d"};
        verify(!hasVisibleText(row, "Used: 15, remaining: 85 of 100"));
        verify(!hasVisibleText(row, "Runs out in 1h"));
        verify(hasVisibleText(row, "in 7d"));
        applet.showPopupPace = true;
        verify(hasVisibleText(row, "Runs out in 1h"));
        row.modelData = {label: "Session", hasPercent: true, usedPercent: 15,
            leftPercent: 85, pace: "", resetsAt: ""};
        verify(!hasVisibleText(row, "Runs out in 1h"));
    }
}
'''
        with tempfile.TemporaryDirectory(prefix="codexbar-credit-row-") as temporary:
            fixture = Path(temporary) / "tst_credit_usage_row.qml"
            fixture.write_text(qml.replace("SOURCE_URL", (ROOT / "contents/ui").as_uri())
                               .replace("USAGE_DELEGATE", delegate))
            result = subprocess.run(
                [os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
                env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
                capture_output=True, text=True, timeout=30)
            output = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, output)
            self.assertNotIn("SKIP", output)
            warnings = [line for line in output.splitlines() if "QWARN" in line and not (
                'kf.kirigami.platform: Failed to find a Kirigami platform plugin' in line
            )]
            self.assertEqual(warnings, [])

    def test_cost_metric_helpers_sanitize_before_persisting(self):
        applet = Surface("applet", ROOT)
        main = ROOT / "contents/ui/main.qml"
        applet.texts = {main: main.read_text()}
        applet.files = [main]
        names = ("safeCostHistoryMetric", "setCostHistoryMetric",
                 "setCostHistoryDays", "setCostHistoryPeriod")
        functions = []
        for name in names:
            signature = re.search(r"function " + name + r"\([^)]*\)",
                                  applet.texts[main]).group(0)
            # QML rejects a property named Plasmoid, so the harness rewrites
            # the configuration write; see the substitution below.
            functions.append((signature + " {" + applet.function_body(name) + "}")
                             .replace("Plasmoid.configuration", "costConfiguration"))
        qml = (COST_METRIC_QML.replace("SOURCE_URL", (ROOT / "contents/ui").as_uri())
               .replace("SOURCE_FUNCTIONS", "\n        ".join(functions)))
        with tempfile.TemporaryDirectory(prefix="codexbar-cost-metric-") as temporary:
            fixture = Path(temporary) / "tst_main_cost_metric.qml"
            fixture.write_text(qml)
            result = subprocess.run(
                [os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
                env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
                capture_output=True, text=True, timeout=30)
            output = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, output)
            self.assertNotIn("SKIP", output)
            warnings = [line for line in output.splitlines() if "QWARN" in line and not (
                'kf.kirigami.platform: Failed to find a Kirigami platform plugin' in line
            )]
            self.assertEqual(warnings, [])

COST_METRIC_QML = '''import QtQuick
import QtTest
import "SOURCE_URL/CostPresentation.mjs" as CostPresentation
TestCase {
    name: "MainCostMetric"
    property var costConfiguration: ({})
    property int maximumCostHistoryPoints: 365
    SOURCE_FUNCTIONS
    // A calendar period persists only under the CLI's names, and choosing a
    // day count returns to the day window even when the count is unchanged.
    function test_periodPersistsOnlyKnownNamesAndDaysClearIt() {
        setCostHistoryPeriod("month-to-date");
        compare(costConfiguration.costHistoryPeriod, "month-to-date");
        setCostHistoryPeriod("bogus");
        compare(costConfiguration.costHistoryPeriod, "");
        setCostHistoryDays(30);
        compare(costConfiguration.costHistoryDays, 30);
        setCostHistoryPeriod("all");
        compare(costConfiguration.costHistoryPeriod, "all");
        setCostHistoryDays(30);
        compare(costConfiguration.costHistoryDays, 30);
        compare(costConfiguration.costHistoryPeriod, "");
        costConfiguration = ({});
    }
    // Only the two known metrics survive: anything else persists as cost,
    // so the chart and the summary lines can never disagree.
    function test_unknownMetricsPersistAsCost() {
        compare(safeCostHistoryMetric("tokens"), "tokens");
        compare(safeCostHistoryMetric("cost"), "cost");
        compare(safeCostHistoryMetric("bogus"), "cost");
        compare(safeCostHistoryMetric(""), "cost");
        setCostHistoryMetric("tokens");
        compare(costConfiguration.costHistoryMetric, "tokens");
        setCostHistoryMetric("bogus");
        compare(costConfiguration.costHistoryMetric, "cost");
        costConfiguration = ({});
    }
}
'''

if __name__ == "__main__":
    unittest.main()

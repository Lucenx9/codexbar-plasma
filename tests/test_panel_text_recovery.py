"""Run the production panel-text surfaces in Qt's event loop.

A crowded panel surrenders whole content items, so the two facts that keep a
surrendered item recoverable have to hold in the shipped functions, not in a
test stub: the tooltip carries the credit balance the panel had no room for,
and a provider the widget has no bundled icon for keeps its name longer than
its balance, because the fallback icon identifies nothing.
"""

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

QML = '''import QtQuick
import QtTest
import "SOURCE_URL/PanelProviders.js" as PanelProviders
import "SOURCE_URL/PanelDisplay.js" as PanelDisplay
import "SOURCE_URL/PanelRules.js" as PanelRules
import "SOURCE_URL/PanelTextFit.js" as PanelTextFit
import "SOURCE_URL/ProviderIdentity.mjs" as ProviderIdentity
import "SOURCE_URL/components" as Components
import "SOURCE_URL/CostPresentation.mjs" as CostPresentation
import "SOURCE_URL/CostAmounts.mjs" as CostAmounts
import "SOURCE_URL/CostChart.mjs" as CostChart
import "SOURCE_URL/CostCurrency.mjs" as CostCurrency
import "SOURCE_URL/CostTrust.mjs" as CostTrust
TestCase {
    name: "PanelTextRecovery"
    Components.PanelText {
        id: panelText
        showProvider: true
        showPercent: true
        showCredits: applet.showCreditsInPanel
        loading: applet.loading
        numberFormat: CostAmounts.numberFormat(",", ".")
        function i18nc(context, text, a, b) { return i18n(text, a, b); }
        function i18n(text, a, b) {
            return text.replace("%1", a === undefined ? "" : a).replace("%2", b === undefined ? "" : b);
        }
    }
    QtObject {
        id: applet
        property string panelProviderIDsRaw: ""
        property bool loading: false
        property bool showCreditsInPanel: true
        property string menuBarDisplayMode: "percent"
        property string panelQuotaLane: "auto"
        property var panelVisibilityRules: PanelRules.normalizedRules("{}")
        property real panelClockMs: Date.now()
        property var selected: null
        function selectedCompactProvider() { return selected; }
        function providerPresentation(item) { return item; }
        function panelDisplayRow(item, mode) { return item && item.rows ? PanelDisplay.rowForMode(item.rows, mode, panelQuotaLane) : null; }
        function switcherCandidateRows(item) { return item ? item.rows || [] : []; }
        function panelMeterDescription(item) { return "Primary: 43% used"; }
        function menuBarDisplayText(item) {
            return panelText.displayText(panelDisplayRow(item, menuBarDisplayMode), menuBarDisplayMode, "", "2 hours");
        }
        function i18nc(context, text, a, b) { return i18n(text, a, b); }
        function formatNumber(value) { return String(value); }
        function i18n(text, a, b) {
            return text.replace("%1", a === undefined ? "" : a).replace("%2", b === undefined ? "" : b);
        }
        SOURCE_FUNCTIONS
    }

    function provider(id, credits) {
        return {provider: id, title: "Example " + id, credits: credits,
                hasIncident: false, statusKnown: true, status: "", rows: [{lane: "primary", label: "Primary",
                    hasPercent: true, usedPercent: 43, leftPercent: 57, pacePercent: -1}]};
    }

    // A surrendered balance is on no meter, so the tooltip is the only place a
    // pointer user can still read it.
    function test_tooltipCarriesTheCreditBalanceThePanelSurrenders() {
        var line = applet.panelProviderToolTipText(provider("codex", 125));
        verify(line.indexOf("43% used") >= 0, line);
        verify(line.indexOf("125cr") >= 0, line);

        // Providers without a balance, and users who never asked the panel for
        // one, keep the previous tooltip.
        compare(applet.panelProviderToolTipText(provider("codex", null)),
                "Example codex: Primary: 43% used");
        applet.showCreditsInPanel = false;
        compare(applet.panelProviderToolTipText(provider("codex", 125)),
                "Example codex: Primary: 43% used");
        applet.showCreditsInPanel = true;
    }

    function test_unidentifiedProvidersKeepTheirNameLongerThanTheirBalance() {
        // Bundled icons and brand colors cover the same providers, so this is
        // the same test the renderer's icon fallback applies.
        verify(ProviderIdentity.providerBrandColorChannels("codex").length === 3);
        verify(ProviderIdentity.providerBrandColorChannels("an-unbundled-provider").length !== 3);

        applet.selected = provider("codex", 125);
        var known = applet.compactTextSegments();
        compare(known[0].id, "name");
        compare(known[0].identifying, false);
        compare(PanelTextFit.segmentTexts(known)[1], "43% used 125cr");

        applet.selected = provider("an-unbundled-provider", 125);
        var unknown = applet.compactTextSegments();
        compare(unknown[0].identifying, true);
        compare(PanelTextFit.segmentTexts(unknown)[1], "Example an-unbundled-provider 43% used");
    }

    function test_productionSegmentsKeepTheSelectedQuotaLabel() {
        applet.selected = provider("codex", null);
        applet.selected.rows = [
            {lane: "primary", label: "Session", hasPercent: true, usedPercent: 43, leftPercent: 57},
            {lane: "secondary", label: "Weekly", hasPercent: true, usedPercent: 90, leftPercent: 10}
        ];
        panelText.showAutoQuotaLabel = true;
        compare(PanelTextFit.fullText(applet.compactTextSegments()), "Example codex Session 43% used");
        verify(applet.panelProviderToolTipText(applet.selected).indexOf("Session 43% used") >= 0);
        applet.panelVisibilityRules = PanelRules.normalizedRules(
            '{"text":{"condition":"usageAtLeast","usedPercent":100}}');
        compare(applet.compactTextSegments(), []);
        verify(applet.panelProviderToolTipText(applet.selected).indexOf("Session 43% used") < 0);
        applet.panelVisibilityRules = PanelRules.normalizedRules("{}");
        applet.panelQuotaLane = "primary";
        compare(PanelTextFit.fullText(applet.compactTextSegments()), "Example codex 43% used");
        panelText.showAutoQuotaLabel = false;
        applet.panelQuotaLane = "auto";
    }

    function test_tooltipKeepsTheForecastWhenThereIsNoQuotaCaption_data() {
        return [
            {tag: "run-out", mode: "runOut", caption: false, expected: "2 hours"},
            {tag: "single-quota", mode: "runOut", caption: true, expected: "2 hours"},
            {tag: "pace", mode: "pace", caption: false, expected: "30% used, behind pace"},
            {tag: "both", mode: "both", caption: false, expected: "43% used - 30% used, behind pace"}
        ];
    }

    function test_tooltipKeepsTheForecastWhenThereIsNoQuotaCaption(data) {
        applet.selected = provider("codex", null);
        applet.selected.rows[0].pacePercent = 30;
        applet.selected.rows[0].paceOnTop = false;
        applet.selected.rows[0].paceEtaSeconds = 7200;
        applet.menuBarDisplayMode = data.mode;
        panelText.showAutoQuotaLabel = data.caption;
        var tip = applet.panelProviderToolTipText(applet.selected);
        panelText.showAutoQuotaLabel = false;
        applet.menuBarDisplayMode = "percent";
        compare(tip, "Example codex: " + data.expected + " - Primary: 43% used");
    }
}
'''


class PanelTextRecoveryTests(unittest.TestCase):
    def test_production_panel_text_keeps_surrendered_content_recoverable(self):
        surface = Surface("applet", ROOT)
        main = ROOT / "contents/ui/main.qml"
        source = surface.texts[main]
        surface.texts = {main: source}
        functions = []
        for name in ("compactTextSegments", "providerIconIdentifies", "panelProviderToolTipText"):
            signature = re.search(r"function " + name + r"\([^)]*\)", source).group(0)
            body = surface.function_body(name)
            functions.append(signature + " {" + body + "}")
        qml = QML.replace("SOURCE_URL", (ROOT / "contents/ui").as_uri())
        qml = qml.replace("SOURCE_FUNCTIONS", "\n        ".join(functions))
        with tempfile.TemporaryDirectory(prefix="codexbar-panel-text-") as temporary:
            fixture = Path(temporary) / "tst_panel_text_recovery.qml"
            fixture.write_text(qml)
            result = subprocess.run(
                [os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
                env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
                capture_output=True, text=True, timeout=30)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_production_menu_bar_text_follows_display_mode(self):
        surface = Surface("applet", ROOT)
        main = ROOT / "contents/ui/main.qml"
        source = surface.texts[main]
        surface.texts = {main: source}
        functions = []
        for name in ("menuBarDisplayText", "safeMenuBarDisplayMode", "panelDisplayRow",
                     "switcherCandidateRows",
                     "clamp", "providerKey", "displayPercent",
                     "paceMarkerPercent",
                     "paceEtaText", "runOutTextForRow",
                     "resetTextForRow", "resetLabel"):
            signature = re.search(r"function " + name + r"\([^)]*\)", source).group(0)
            functions.append(signature + " {" + surface.function_body(name) + "}")
        # The supported modes are read from the production definitions, so a
        # mode the sanitizer stops accepting reddens its own survival line.
        panel_display = (ROOT / "contents/ui/PanelDisplay.js").read_text(encoding="utf-8")
        modes = re.findall(r'var \w+Mode = "([^"]+)"', panel_display)
        self.assertGreater(len(modes), 0)
        survival = "\n".join(
            f'compare(root.safeMenuBarDisplayMode("{mode}"), "{mode}");' for mode in modes)
        qml = MENUBAR_QML.replace("SOURCE_URL", (ROOT / "contents/ui").as_uri())
        qml = qml.replace("SOURCE_FUNCTIONS", "\n        ".join(functions))
        qml = qml.replace("MODE_SURVIVAL_CHECKS", survival)
        with tempfile.TemporaryDirectory(prefix="codexbar-menu-bar-text-") as temporary:
            fixture = Path(temporary) / "tst_menu_bar_text.qml"
            fixture.write_text(qml)
            result = subprocess.run(
                [os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
                env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
                capture_output=True, text=True, timeout=30)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


MENUBAR_QML = '''import QtQuick
import QtTest
import "SOURCE_URL/PanelDisplay.js" as PanelDisplay
import "SOURCE_URL/ProviderNormalizer.mjs" as Normalizer
import "SOURCE_URL/ProviderIdentity.mjs" as ProviderIdentity
import "SOURCE_URL/PrivacyPresentation.js" as PrivacyPresentation
import "SOURCE_URL/ResetPresentation.js" as ResetPresentation
import "SOURCE_URL/components" as Components
TestCase {
    name: "MenuBarText"
    Components.PanelText {
        id: panelText
        usageBarsShowUsed: root.usageBarsShowUsed
        function i18n(source) {
            var text = source;
            for (var i = 1; i < arguments.length; i++)
                text = text.replace("%" + i, String(arguments[i]));
            return text;
        }
    }
    QtObject {
        id: root
        property QtObject usageWindowText: Components.UsageWindowText {
            function i18n() { return root.i18n.apply(root, arguments); }
            function i18np(one, many, count) { return root.i18np(one, many, count); }
        }
        property string menuBarDisplayMode: "percent"
        property bool usageBarsShowUsed: true
        property string panelQuotaLane: "primary"
        property real panelClockMs: Date.now()
        property bool privacyMode: false
        property bool resetTimesShowAbsolute: false
        SOURCE_FUNCTIONS
        function i18n(source) {
            var text = source;
            for (var i = 1; i < arguments.length; i++)
                text = text.replace("%" + i, String(arguments[i]));
            return text;
        }
        function i18np(one, many, count) {
            return String(count === 1 ? one : many).replace("%1", String(count));
        }
    }
    function usageItem() {
        return {provider: "codex", rows: [{lane: "primary", hasPercent: true,
            usedPercent: 43, leftPercent: 57, pacePercent: 60, paceOnTop: true,
            paceEtaSeconds: 0, resetsAt: "", resetDescription: "", reset: ""}]};
    }
    function runOutItem() {
        return {provider: "codex", rows: [{lane: "primary", hasPercent: true,
            usedPercent: 43, leftPercent: 57, pacePercent: 60, paceOnTop: false,
            paceEtaSeconds: 7200, paceObservedAtMs: root.panelClockMs,
            resetsAt: "", resetDescription: "", reset: ""}]};
    }
    // The menu-bar label follows the selected display mode, with unknown
    // modes falling back to the percent text.
    function test_menuBarTextFollowsDisplayMode() {
        compare(root.menuBarDisplayText(null), "");
        root.menuBarDisplayMode = "percent";
        compare(root.menuBarDisplayText(usageItem()), "43% used");
        root.menuBarDisplayMode = "pace";
        compare(root.menuBarDisplayText(usageItem()), "60% used at pace");
        root.menuBarDisplayMode = "both";
        compare(root.menuBarDisplayText(usageItem()), "43% used - 60% used at pace");
        root.menuBarDisplayMode = "resetTime";
        compare(root.menuBarDisplayText(usageItem()), "");
        root.menuBarDisplayMode = "runOut";
        compare(root.menuBarDisplayText(usageItem()), "");
        // A live pace forecast selects the run-out branch instead of the
        // percent fallback, discounting the observed clock.
        compare(root.menuBarDisplayText(runOutItem()), "2 hours");
        root.menuBarDisplayMode = "bogus";
        compare(root.menuBarDisplayText(usageItem()), "43% used");
        root.menuBarDisplayMode = "percent";
    }
    // Only allow-listed modes survive; anything else is the percent mode.
    // The survival lines are generated from PanelDisplay.js in Python, so
    // every supported mode is pinned without hardcoding the set here.
    function test_safeMenuBarDisplayModeFallsBackToPercent() {
        MODE_SURVIVAL_CHECKS
        compare(root.safeMenuBarDisplayMode("bogus"), "percent");
        compare(root.safeMenuBarDisplayMode(""), "percent");
    }
}
'''


if __name__ == "__main__":
    unittest.main()

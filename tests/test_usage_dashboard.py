"""Exercise the popup dashboard sections with the production QML blocks."""

import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts/lib"))
from qml_surfaces import Surface

QML = '''import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import QtTest
import org.kde.kirigami as Kirigami
import "SOURCE_URL/components" as Components
TestCase {
    id: testCase
    name: "UsageDashboard"
    when: windowShown
    width: 600
    height: 550
    visible: true
    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    function i18n(text) { return text; }

    readonly property string hostileKpiLabel: "Load <img src=\\"http://127.0.0.1/probe\\"> & <kpi>"
    readonly property string hostileKpiValue: "1&2 <b>left</b>"
    readonly property string hostileRowLabel: "Tokens <i>used</i> & <rows>"
    readonly property string hostileRowValue: "4>5 <u>tokens</u>"
    readonly property string hostileDetailTitle: "Detail <img src=\\"http://127.0.0.1/probe\\"> & <section>"
    readonly property string hostileDetailLabel: "Limit <b>label</b>"
    readonly property string hostileDetailValue: "9&10 <i>value</i>"

    Component {
        id: harness
        ColumnLayout {
            id: fullRoot
            width: 560
            property var applet: fakeApplet
            QtObject {
                id: fakeApplet
                property bool showPopupProviderDetails: true
                property real secondaryTextOpacity: 0.7
                property real valueTextOpacity: 0.85
                property real compactMeterTrackHeight: 5
                property var presentedProviderData: ({
                    provider: "codex",
                    providerDetails: [{
                        title: testCase.hostileDetailTitle,
                        rows: [{label: testCase.hostileDetailLabel,
                                value: testCase.hostileDetailValue,
                                secondaryValue: ""}],
                        chart: null
                    }],
                    usageDashboard: {
                        kpis: [{label: testCase.hostileKpiLabel,
                                value: testCase.hostileKpiValue}],
                        rows: [{label: testCase.hostileRowLabel,
                                value: testCase.hostileRowValue}]
                    }
                })
                function popupDetailSections(item) { return item ? item.providerDetails : []; }
                function hiddenPopupDetailSections(item) { return []; }
                function popupDetailSectionHideable(section) { return section.title.length > 0; }
                function hidePopupDetailSection(providerID, section) {}
                function providerReadableColor(provider, bg) { return "#3aa655"; }
                function withAlpha(color, alpha) { return Qt.rgba(color.r, color.g, color.b, alpha); }
            }
            ColumnLayout {
                DETAILS_BLOCK
            }
            ColumnLayout {
                DASHBOARD_BLOCK
            }
        }
    }

    function walkTree(item, out) {
        if (item === null || item === undefined || out.indexOf(item) >= 0)
            return;
        out.push(item);
        var groups = [item.children, item.resources, item.data];
        for (var g = 0; g < groups.length; g++) {
            var kids = groups[g];
            if (kids === undefined || kids === null)
                continue;
            for (var i = 0; i < kids.length; i++)
                walkTree(kids[i], out);
        }
    }

    function createSubject() {
        var subject = createTemporaryObject(harness, testCase);
        verify(subject !== null);
        return subject;
    }

    // The dashboard section owns its heading and renders every KPI and row
    // the CLI reports, keeping hostile text literal.
    function test_dashboardSectionRendersKpisAndRows() {
        var subject = createSubject();
        var all = [];
        walkTree(subject, all);
        var headings = all.filter(function (item) {
            return item.text === "Usage dashboard";
        });
        compare(headings.length, 1);
        var section = namedItem(all, "usageDashboardSection");
        verify(section.visible);
        compare(section.kpis.length, 1);
        compare(section.rows.length, 1);
        for (var text of [hostileKpiLabel, hostileKpiValue, hostileRowLabel, hostileRowValue])
            compare(all.filter(function(item) { return item.text === text; }).length, 1, text);
    }

    function namedItem(items, name) {
        var found = items.filter(function(item) { return item.objectName === name; });
        compare(found.length, 1, name);
        return found[0];
    }

    function test_longDashboardValueStaysInsidePopup_data() {
        return [{tag: "narrow", width: 240}, {tag: "normal", width: 540}];
    }

    function test_dashboardKpisShareWidthAndExposeElidedText_data() {
        return [{tag: "narrow", width: 240}, {tag: "normal", width: 540}];
    }

    function test_dashboardKpisShareWidthAndExposeElidedText(data) {
        failOnWarning(/Qt Quick Layouts: Detected recursive rearrange/);
        var subject = createSubject();
        subject.width = data.width;
        var longLabel = "A long dashboard source ".repeat(5);
        var longValue = "$1,234,567.89 and 987,654,321 tokens ".repeat(2);
        subject.applet.presentedProviderData = {
            provider: "codex", providerDetails: [],
            usageDashboard: {kpis: [{label: longLabel, value: longValue},
                {label: "API", value: "0"}], rows: []}
        };
        var all = [];
        walkTree(subject, all);
        var labels = [longLabel, longValue, "API", "0"].map(function(text) {
            return all.filter(function(item) { return item.text === text; })[0];
        });
        tryVerify(function() { return labels[0].width > 0 && labels[0].truncated; });
        fuzzyCompare(labels[0].width, labels[2].width, 1);
        verify(labels[1].truncated);
        for (var label of labels)
            checkLabel(subject, label, label.text);
    }

    function checkLabel(subject, label, expected) {
        verify(label.mapToItem(subject, 0, 0).x >= 0);
        verify(label.mapToItem(subject, label.width, 0).x <= subject.width + 1);
        var tip = label.data.filter(function(item) { return item.plainText !== undefined; })[0];
        verify(tip !== undefined);
        compare(tip.plainText, expected);
        mouseMove(testCase, testCase.width - 1, testCase.height - 1);
        wait(100);
        mouseMove(label, label.width / 2, label.height / 2);
        if (label.truncated)
            tryCompare(tip, "visible", true);
        else
            compare(tip.visible, false);
    }

    function test_longDashboardValueStaysInsidePopup(data) {
        var subject = createSubject();
        subject.width = data.width;
        var longValue = new Array(121).join("M");
        subject.applet.presentedProviderData = {
            provider: "codex", providerDetails: [],
            usageDashboard: {kpis: [], rows: [{label: "Top model", value: longValue}]}
        };
        var all = [];
        walkTree(subject, all);
        var value = namedItem(all, "usageDashboardValue0");
        tryVerify(function() { return value.width > 0 && value.truncated; });
        verify(value.width <= value.parent.width / 2 + 1);
        checkLabel(subject, value, longValue);
    }

    // Each reported detail entry gets its own detail section.
    function test_detailsEntriesEachGetASection() {
        var subject = createSubject();
        var first = subject.applet.presentedProviderData.providerDetails[0];
        var second = {title: "Additional usage", rows: [{label: "Cap", value: "42", secondaryValue: ""}], chart: null};
        subject.applet.presentedProviderData = {provider: "codex", providerDetails: [first, second], usageDashboard: null};
        var all = [];
        walkTree(subject, all);
        var sections = all.filter(function (item) {
            return item.toString().indexOf("ProviderDetailSection") >= 0
                && item.objectName !== undefined
                && item.sectionData !== undefined;
        });
        compare(sections.length, 2);
        for (var entry of [first, second]) {
            var section = sections.find(function(item) { return item.sectionData.title === entry.title; });
            verify(section !== undefined);
            var contents = [];
            walkTree(section, contents);
            for (var text of [entry.title, entry.rows[0].value])
                verify(contents.some(function(item) { return item.text === text; }), text);
        }
    }

    // An empty snapshot hides both sections instead of rendering shells.
    function test_emptySnapshotHidesBothSections() {
        var subject = createSubject();
        subject.applet.presentedProviderData = ({
            provider: "codex", providerDetails: [], usageDashboard: null
        });
        var all = [];
        walkTree(subject, all);
        var dashboard = namedItem(all, "usageDashboardSection");
        var details = namedItem(all, "providerDetailsSection");
        tryVerify(function() { return !dashboard.visible && !details.visible; });
    }

    // In RTL layouts, the leading label and trailing value must sit on opposite
    // sides of the row instead of overlapping at x = 0.
    function test_dashboardRowLabelsDoNotOverlapInRtl() {
        var subject = createSubject();
        subject.LayoutMirroring.enabled = true;
        subject.LayoutMirroring.childrenInherit = true;
        wait(0);
        var all = [];
        walkTree(subject, all);
        var labels = all.filter(function (item) {
            return item.text === testCase.hostileRowLabel;
        });
        var values = all.filter(function (item) {
            return item.objectName === "usageDashboardValue0";
        });
        compare(labels.length, 1);
        compare(values.length, 1);
        var label = labels[0];
        var value = values[0];
        verify(label.width > 0 && value.width > 0);
        verify(value.x + value.width <= label.x,
            "RTL value (" + value.x + "+" + value.width + ") overlaps label (" + label.x + ")");
    }
}
'''


class UsageDashboardTests(unittest.TestCase):
    def test_popup_dashboard_sections_render(self):
        surface = Surface("applet", ROOT)
        details = surface.id_block("providerDetailsSection")
        dashboard = surface.id_block("usageDashboardSection")
        # The harness resolves sibling components from the same directory,
        # while production resolves them implicitly. The delegate wiring
        # itself is pinned by the QML section-count assertion below, not by
        # reading the production source here.
        qml = QML.replace("SOURCE_URL", (ROOT / "contents/ui").as_uri())
        qml = qml.replace("DETAILS_BLOCK", details.replace(
            "PlainHeading {", "Components.PlainHeading {").replace(
            "PlainPlasmaLabel {", "Components.PlainPlasmaLabel {"))
        qml = qml.replace("DASHBOARD_BLOCK", dashboard.replace(
            "PlainHeading {", "Components.PlainHeading {").replace(
            "PlainPlasmaLabel {", "Components.PlainPlasmaLabel {").replace(
            "PlainToolTip {", "Components.PlainToolTip {"))
        with tempfile.TemporaryDirectory(prefix="codexbar-dashboard-") as temporary:
            fixture = Path(temporary) / "tst_dashboard.qml"
            fixture.write_text(qml)
            result = subprocess.run(
                [os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
                env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
                capture_output=True, text=True, timeout=60)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

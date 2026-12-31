"""Exercise the production provider tabs, overview rows, and action rows while snapshots change."""

import os
import re
from pathlib import Path
import subprocess
import tempfile
import unittest

from ui_regression_support import Surface, root


QML = '''import QtQuick
import QtQuick.Window
import QtQuick.Controls as Controls
import QtQuick.Templates as Templates
import QtQuick.Layouts
import QtTest
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import "COMPONENTS_URL"
import "COMPONENTS_URL" as Components
import "COMPONENTS_URL/../ThemeContrast.js" as ThemeContrast

TestCase {
    id: fullRoot
    name: "ProviderTabRefresh"
    when: windowShown
    width: 620
    height: 360
    visible: true
    property alias applet: applet
    readonly property bool globalErrorActive: false

    function i18n(text) { return text; }
    function revealInScrollView(scrollView, item) { PRODUCTION_REVEAL_SCROLL }

    QtObject {
        id: providerHeader
        property alias refreshControl: headerRefresh
    }

    Components.RefreshButton {
        id: headerRefresh
        label: "Refresh"
    }

    QtObject {
        id: providerScroll
        property Item contentItem: null
        PRODUCTION_SELECTION_KEY
        onSelectionKeyChanged: { PRODUCTION_SELECTION_HANDLER }
    }

    Item {
        id: globalErrorMessage
    }

    QtObject {
        id: applet
        property var presentedProviders: []
        property var presentedOverviewProviders: []
        property var presentedProviderData: null
        property var selectedProviderData: null
        property var statusComponents: ({loading: false, failed: false, rows: []})
        property var statusComponentGroups: []
        property string selectedProviderID: "codex"
        property string selectedAccount: ""
        property bool selectionInitialized: true
        property bool showPopupTabLabels: true
        property real roundedSurfaceRadius: 8
        property real nestedSurfaceRadius: 6
        property real secondaryTextOpacity: 0.72
        property real valueTextOpacity: 0.88
        property real compactMeterTrackHeight: 6
        property string lastPerformedAction: ""
        readonly property int selectedProviderIndex: presentedProviders.findIndex(function(item) {
            return item.provider === applet.selectedProviderID;
        })

        function switcherPercent(item) { return item.used === undefined ? -1 : item.used; }
        function providerReadableColor() { return Qt.rgba(0.1, 0.5, 0.7, 1); }
        function providerIconSource() { return "view-statistics"; }
        function providerIconIsMask() { return true; }
        function switcherDescription(item) { return item.title; }
        function withAlpha(color, alpha) { return Qt.rgba(color.r, color.g, color.b, alpha); }
        function overviewMeterRows(item) { return item && item.rows ? item.rows : []; }
        function lastGoodUsageText() { return ""; }
        function quotaDescription(row) { return (row.label || "") + " " + String(row.usedPercent || 0) + "%"; }
        function resetTextForRow() { return ""; }
        function usagePercentText(row) { return String(row.usedPercent || 0) + "%"; }
        function displayPercent(row) { return row.usedPercent || 0; }
        function quotaMeterColor(row, accent) { return accent; }
        function providerIndex(item) {
            return presentedProviders.findIndex(function(candidate) {
                return candidate.provider === (item ? item.provider : "");
            });
        }
        function selectedAccountForProvider() { return selectedAccount; }
        function accountKey(item) { return item ? item.account || "" : ""; }
        function statusComponentsExpanded() { return false; }
        function toggleStatusComponentGroup() {}
        function actionRows(item) { return item && item.actions ? item.actions : []; }
        function performAction(action) { lastPerformedAction = typeof action === "string" ? action : (action.action || ""); }
    }

    ColumnLayout {
        width: parent.width

        Components.PopupTabStrip {
            id: providerTabsBar
            surfaceRadius: 8
            Layout.fillWidth: true
            Repeater { PRODUCTION_REPEATER }
        }

        PlasmaComponents.ScrollView {
            Layout.preferredHeight: 160
            PRODUCTION_OVERVIEW_SCROLL
        }

        ColumnLayout {
            Layout.fillWidth: true
            ColumnLayout { PRODUCTION_ACTION_SECTION }
        }
    }

    function provider(id, title, used) {
        return {
            provider: id,
            title: title,
            used: used,
            error: "",
            rows: [{label: "Session", hasPercent: true, usedPercent: used, leftPercent: 100 - used}]
        };
    }

    function actionsFor(refreshEnabled, refreshTitle) {
        return [
            {title: "Usage dashboard", icon: "view-statistics", action: "dashboard", enabled: true},
            {title: refreshTitle || "Refresh", icon: "view-refresh", action: "refresh", enabled: refreshEnabled, separatorBefore: true}
        ];
    }

    function init() {
        failOnWarning(/^(?!Failed to find a Kirigami platform plugin for style "Fusion"$).*/);
        applet.presentedProviders = [provider("codex", "Codex", 10), provider("claude", "Claude", 20)];
        applet.presentedOverviewProviders = applet.presentedProviders;
        var selected = {provider: "codex", title: "Codex", actions: actionsFor(true, "Refresh")};
        applet.presentedProviderData = selected;
        applet.selectedProviderData = selected;
        applet.selectedProviderID = "codex";
        applet.selectedAccount = "";
        applet.showPopupTabLabels = true;
        providerTabsBar.implicitHeight = Kirigami.Units.gridUnit * 2.35;
        applet.lastPerformedAction = "";
        providerActionsToggle.expanded = true;
    }

    function test_changedUsagePreservesKeyboardFocusAndUpdatesTheTab() {
        applet.selectedProviderID = "claude";
        var tab = providerTabRepeater.itemAt(0);
        var focus = tab.nextItemInFocusChain(true);
        focus.forceActiveFocus(Qt.TabFocusReason);
        verify(focus.activeFocus && focus.visualFocus);

        applet.presentedProviders = [provider("codex", "Codex updated", 75), provider("claude", "Claude", 25)];
        compare(providerTabRepeater.itemAt(0), tab);
        verify(focus.activeFocus && focus.visualFocus);
        compare(tab.meter, 75);
        compare(focus.Accessible.name, "Codex updated");
        keyClick(Qt.Key_Space);
        compare(applet.selectedProviderID, "codex");
    }

    function test_clickPartiallyVisibleProviderTab_data() {
        return [
            {tag: "inside", visibleWidth: 4, releaseOutside: false},
            {tag: "edge", visibleWidth: 1.25, releaseOutside: false},
            {tag: "outside", visibleWidth: 4, releaseOutside: true}
        ];
    }

    function createOverflowingTabs() {
        var providers = [provider("codex", "Codex", 10)];
        for (var index = 1; index <= 10; index++) {
            providers.push(provider("synthetic" + index, "Synthetic provider " + index, 20));
        }
        applet.presentedProviders = providers;
        verify(waitForPolish(fullRoot.Window.window));
        wait(0);

        return findChild(providerTabsBar, "providerTabsFlickable");
    }

    function test_keyboardReactivatesScrolledOutProvider_data() {
        return [{tag: "keyboard", reason: Qt.TabFocusReason}, {tag: "pointer", reason: Qt.MouseFocusReason}];
    }

    function test_keyboardReactivatesScrolledOutProvider(data) {
        var viewport = createOverflowingTabs();
        var tab = providerTabRepeater.itemAt(0);
        tab.focusControl.forceActiveFocus(data.reason);
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 0, -120);
        verify(tab.mapToItem(viewport, 0, 0).x < 0);
        keyClick(Qt.Key_Space);
        verify(tab.keyboardFocusVisible);
        compare(viewport.contentX, 0);
        compare(applet.selectedProviderID, "codex");
        mouseClick(tab);
        verify(tab.focusControl.activeFocus && !tab.keyboardFocusVisible);
    }

    function test_clickRevealsAlreadyFocusedProvider() {
        var viewport = createOverflowingTabs();
        var tab = providerTabRepeater.itemAt(0);
        mouseClick(tab);
        verify(tab.focusControl.activeFocus && !tab.keyboardFocusVisible);
        providerTabsBar.scrollTo(tab.width - 6, true);
        verify(viewport.contentX > 0);
        mouseClick(viewport, 3, viewport.height / 2);
        compare(viewport.contentX, 0);
        compare(applet.selectedProviderID, "codex");
        verify(tab.focusControl.activeFocus && !tab.keyboardFocusVisible);
    }

    function test_clickPartiallyVisibleProviderTab(data) {
        var viewport = createOverflowingTabs();
        var tab = providerTabRepeater.itemAt(7);
        providerTabsBar.scrollTo(tab.x - viewport.width + data.visibleWidth, true);
        compare(tab.mapToItem(viewport, 0, 0).x, viewport.width - data.visibleWidth);

        var x = viewport.width - 1;
        var y = viewport.height / 2;
        var releaseX = data.releaseOutside ? viewport.width + 2 : x;
        mousePress(viewport, x, y);
        mouseMove(viewport, releaseX, y + 1);
        if (data.releaseOutside)
            tryCompare(tab, "scale", 1);
        mouseRelease(viewport, releaseX, y + 1);

        compare(applet.selectedProviderID, data.releaseOutside ? "codex" : "synthetic7");
        compare(tab.nextItemInFocusChain(true).activeFocus, !data.releaseOutside);
    }

    function test_releaseInsideOverviewRowEdgeOpensProvider() {
        var row = overviewProviderRepeater.itemAt(1);
        verify(waitForPolish(fullRoot.Window.window));
        tryCompare(row, "scale", 1);
        // Use the resting bounds throughout the gesture, even while the row scales.
        var edge = row.mapToItem(fullRoot, 1, row.height / 2);
        mousePress(fullRoot, edge.x + 5, edge.y);
        mouseMove(fullRoot, edge.x, edge.y);
        mouseRelease(fullRoot, edge.x, edge.y);
        compare(applet.selectedProviderID, "claude");
        var tabFocus = providerTabRepeater.itemAt(1).nextItemInFocusChain(true);
        verify(tabFocus.activeFocus && !tabFocus.visualFocus);
    }

    function test_navigationFeedbackIsImmediate_data() {
        return [
            {tag: "provider-tab", overview: false, scale: 0.985, focusAlpha: 0.06, pressAlpha: 0.24},
            {tag: "overview-row", overview: true, scale: 0.99, focusAlpha: 0.1, pressAlpha: 0.16}
        ];
    }

    function test_navigationFeedbackIsImmediate(data) {
        var item = data.overview ? overviewProviderRepeater.itemAt(1) : providerTabRepeater.itemAt(1);
        verify(waitForPolish(fullRoot.Window.window));
        var focus = item.nextItemInFocusChain(true);
        focus.forceActiveFocus(Qt.TabFocusReason);
        compare(item.color, applet.withAlpha(Kirigami.Theme.focusColor, data.focusAlpha));
        mousePress(item, item.width / 2, item.height / 2);
        compare(item.scale, data.scale);
        compare(item.color, applet.withAlpha(Kirigami.Theme.focusColor, data.pressAlpha));
        // A press is feedback, not activation. Releasing outside cancels it.
        compare(applet.selectedProviderID, "codex");
        mouseMove(item, item.width + 20, item.height / 2);
        tryCompare(item, "scale", 1);
        verify(item.color !== applet.withAlpha(Kirigami.Theme.focusColor, data.pressAlpha));
        mouseMove(item, item.width / 2, item.height / 2);
        compare(item.scale, data.scale);
        compare(item.color, applet.withAlpha(Kirigami.Theme.focusColor, data.pressAlpha));
        mouseMove(item, item.width + 20, item.height / 2);
        mouseRelease(item, item.width + 20, item.height / 2);
        compare(applet.selectedProviderID, "codex");
        tryCompare(item, "scale", 1);
        // The cancelled Overview click leaves mouse focus on the row. The
        // keyboard activation must still show focus on the destination tab.
        if (data.overview)
            verify(focus.activeFocus && !focus.visualFocus);
        keyClick(Qt.Key_Space);
        compare(applet.selectedProviderID, "claude");
        verify(providerTabRepeater.itemAt(1).keyboardFocusVisible);
        if (!data.overview)
            compare(item.color, applet.withAlpha(Kirigami.Theme.focusColor, 0.18));
    }

    function test_failedTabKeepsInteractionFeedbackLegible_data() {
        return [{tag: "no-data", used: -1}, {tag: "retained", used: 68}];
    }

    function test_failedTabKeepsInteractionFeedbackLegible(data) {
        var failed = provider("claude", "Claude", data.used);
        failed.error = "Synthetic provider timeout";
        applet.presentedProviders = [provider("codex", "Codex", 10), failed];
        var tab = providerTabRepeater.itemAt(1);
        verify(waitForPolish(fullRoot.Window.window));
        fullRoot.forceActiveFocus(Qt.OtherFocusReason);
        mouseMove(fullRoot, fullRoot.width - 1, fullRoot.height - 1);
        var gauge = findChild(tab, "providerTabQuotaGauge");
        var fill = findChild(tab, "providerTabQuotaFill");
        var label = findChild(tab, "providerTabLabel");
        var background = providerTabsBar.surfaceColor;
        function painted(color, surface) {
            return Qt.tint(surface, applet.withAlpha(color, color.a * tab.opacity));
        }
        compare(gauge.visible, data.used >= 0);
        if (gauge.visible) {
            var track = painted(gauge.color, background);
            verify(ThemeContrast.contrastRatio(painted(fill.color, track), track) >= 3);
        }
        var restingContrast = ThemeContrast.contrastRatio(painted(label.color, background), background);
        verify(restingContrast >= 4.5);
        mouseMove(tab, tab.width / 2, tab.height / 2);
        var activeLabel = label.color;
        verify(ThemeContrast.contrastRatio(painted(activeLabel, background), background) > restingContrast);
        mouseMove(fullRoot, fullRoot.width - 1, fullRoot.height - 1);
        var focus = tab.nextItemInFocusChain(true);
        focus.forceActiveFocus(Qt.TabFocusReason);
        verify(tab.keyboardFocusVisible);
        verify(ThemeContrast.contrastRatio(painted(label.color, background), background) > restingContrast);
        keyClick(Qt.Key_Space);
        compare(applet.selectedProviderID, "claude");
        fullRoot.forceActiveFocus(Qt.OtherFocusReason);
        compare(label.color, tab.Kirigami.Theme.textColor);
        compare(tab.modelData.error, failed.error);
    }

    function test_changedOverviewSnapshotPreservesKeyboardFocusAndUpdatesRow() {
        var row = overviewProviderRepeater.itemAt(1);
        var focus = row.nextItemInFocusChain(true);
        focus.forceActiveFocus(Qt.TabFocusReason);
        verify(focus.activeFocus && focus.visualFocus);

        applet.presentedOverviewProviders = [provider("codex", "Codex", 15), provider("claude", "Claude updated", 85)];
        compare(overviewProviderRepeater.itemAt(1), row);
        verify(focus.activeFocus && focus.visualFocus);
        compare(row.providerData.title, "Claude updated");
        keyClick(Qt.Key_Space);
        compare(applet.selectedProviderID, "claude");
    }

    function test_shiftTabRevealsEarlierOverviewRows() {
        applet.presentedOverviewProviders = Array.from({length: 6}, function(_, index) {
            return provider("example-" + index, "Example " + index, index);
        });
        verify(waitForRendering(overviewScroll));
        var viewport = overviewScroll.contentItem;
        viewport.contentY = viewport.originY;
        var lastRow = overviewProviderRepeater.itemAt(5);
        lastRow.nextItemInFocusChain(true).forceActiveFocus(Qt.TabFocusReason);
        tryVerify(function() { return viewport.contentY > viewport.originY; });

        for (var index = 4; index >= 0; index--) {
            var row = overviewProviderRepeater.itemAt(index);
            keyClick(Qt.Key_Tab, Qt.ShiftModifier);
            tryVerify(function() {
                var top = row.mapToItem(viewport, 0, 0).y;
                return row.keyboardFocusVisible && top >= -1 && top + row.height <= viewport.height + 1;
            }, 1000, "Overview provider " + index + " must be visible after Shift+Tab");
        }
        compare(viewport.contentY, viewport.originY);
    }

    function test_changedActionRowsPreserveKeyboardFocusDuringAccountRefresh() {
        var actionRow = providerActionRows.itemAt(0);
        var delegate = actionRow.nextItemInFocusChain(true);
        delegate.forceActiveFocus(Qt.TabFocusReason);
        verify(delegate.activeFocus);

        var updated = {provider: "codex", title: "Codex", actions: actionsFor(false, "Refreshing\u2026")};
        applet.presentedProviderData = updated;
        applet.selectedProviderData = updated;
        compare(providerActionRows.itemAt(0), actionRow);
        verify(delegate.activeFocus);
        compare(providerActionRows.itemAt(1).modelData.enabled, false);
        compare(providerActionRows.itemAt(1).modelData.title, "Refreshing\u2026");
    }

    function test_actionsDisclosureOpensWithKeyboardAndClosesOnSelectionChange() {
        providerActionsToggle.expanded = false;
        providerActionsToggle.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        compare(providerActionsToggle.expanded, true);
        verify(providerActionRows.itemAt(0).visible);
        applet.selectedProviderData = {provider: "codex", actions: actionsFor(false, "Refreshing")};
        compare(providerActionsToggle.expanded, true);
        applet.selectedProviderData = {provider: "claude", actions: actionsFor(true, "Refresh")};
        applet.selectedProviderID = "claude";
        compare(providerActionsToggle.expanded, false);
        verify(!providerActionRows.itemAt(0).visible);
    }

    function test_truncatedActionTitleIsReadableWithMouseAndKeyboard() {
        applet.presentedOverviewProviders = [];
        var title = "Open the usage dashboard for a workspace with a long <literal> name";
        applet.selectedProviderData = {provider: "codex", actions: actionsFor(true, title)};
        var button = findChild(providerActionRows.itemAt(1), "providerActionButton");
        var tip = findChild(button, "providerActionToolTip");
        verify(tip !== null);
        button.font.pixelSize = 24;
        button.hoverEnabled = true;
        tryCompare(button.contentItem, "truncated", true);
        compare(tip.plainText, title);
        verify(tip.text.indexOf("&lt;literal&gt;") >= 0);

        fullRoot.forceActiveFocus(Qt.OtherFocusReason);
        mouseMove(fullRoot, width - 1, height - 1);
        wait(50);
        mouseMove(button, button.width / 2, button.height / 2);
        tryCompare(tip, "visible", true);
        mouseMove(fullRoot, width - 1, height - 1);
        tryCompare(tip, "visible", false);

        button.forceActiveFocus(Qt.TabFocusReason);
        tryCompare(tip, "visible", true);
        compare(applet.lastPerformedAction, "");
        applet.selectedProviderData = {provider: "codex", actions: actionsFor(true, "Refresh")};
        tryCompare(button.contentItem, "truncated", false);
        tryCompare(tip, "visible", false);
        compare(tip.plainText, "Refresh");
        keyClick(Qt.Key_Space);
        compare(applet.lastPerformedAction, "refresh");

        applet.selectedProviderData = {provider: "codex", actions: actionsFor(true, title)};
        tryCompare(tip, "visible", true);
        providerActionsToggle.expanded = false;
        tryCompare(tip, "visible", false);
    }

    function test_overviewFocusAndMeterUseThePaintedBackgrounds() {
        var row = overviewProviderRepeater.itemAt(0);
        row.Kirigami.Theme.inherit = false;
        try {
            row.Kirigami.Theme.backgroundColor = "#eff0f1";
            row.Kirigami.Theme.textColor = "#232629";
            row.Kirigami.Theme.focusColor = "#3daee9";
            var focus = row.nextItemInFocusChain(true);
            focus.forceActiveFocus(Qt.TabFocusReason);
            var surface = Qt.tint(row.Kirigami.Theme.backgroundColor, row.color);
            verify(ThemeContrast.contrastRatio(focus.background.border.color, surface) >= 3);
            var fill = findChild(row, "overviewMeterFill");
            verify(fill !== null);
            var track = Qt.tint(surface, fill.parent.color);
            tryCompare(fill, "color", ThemeContrast.readableAccentColor(fill.meterColor, track, row.Kirigami.Theme.textColor));
            verify(ThemeContrast.contrastRatio(fill.color, track) >= 3);
        } finally {
            row.Kirigami.Theme.inherit = true;
        }
    }

    function test_quotaGaugeContrastsWithItsTrackAcrossSelection() {
        var tab = providerTabRepeater.itemAt(0);
        var gauge = findChild(tab, "providerTabQuotaGauge");
        var fill = findChild(tab, "providerTabQuotaFill");
        for (var providerID of ["claude", "codex"]) {
            applet.selectedProviderID = providerID;
            var surface = Qt.tint(providerTabsBar.surfaceColor, tab.color);
            var track = Qt.tint(surface, gauge.color);
            verify(ThemeContrast.contrastRatio(Qt.tint(track, fill.color), track) >= 3, providerID);
            verify(ThemeContrast.contrastRatio(Qt.tint(surface, tab.identityColor), surface) >= 3, providerID);
        }
    }

    function test_quotaGaugeKeepsSmallValuesProportional() {
        for (var used of [-1, 0, 1, 12, 25, 43, 100]) {
            applet.presentedProviders = [provider("codex", "Codex", used), provider("claude", "Claude", used)];
            for (var index = 0; index < providerTabRepeater.count; index++) {
                var tab = providerTabRepeater.itemAt(index);
                var gauge = findChild(tab, "providerTabQuotaGauge");
                var fill = findChild(tab, "providerTabQuotaFill");
                verify(waitForPolish(gauge));
                compare(gauge.visible, used >= 0);
                if (used < 0)
                    continue;
                compare(fill.width, used === 0 ? 0 : Math.max(1, Math.round(gauge.width * used / 100)));
                compare(fill.height, gauge.height);
                compare(gauge.width, Kirigami.Units.iconSizes.small);
                verify(gauge.height >= 3 && gauge.height <= 4);
            }
        }
    }

    function test_iconOnlyTabsKeepIconsCenteredWithAndWithoutQuota() {
        applet.showPopupTabLabels = false;
        for (var used of [-1, 0, 43, 100]) {
            applet.presentedProviders = [provider("codex", "Codex", used)];
            var tab = providerTabRepeater.itemAt(0);
            var icon = findChild(tab, "providerTabIcon");
            tryVerify(function() { return tab.width > 0; });
            verify(waitForPolish(tab));
            fuzzyCompare(icon.mapToItem(tab, icon.width / 2, 0).x, tab.width / 2, 0.5);
        }
    }

    function test_gaugeCentersWithIconInsideTab_data() {
        return [
            {tag: "icon-only", labels: false},
            {tag: "labels", labels: true}
        ];
    }

    function test_gaugeCentersWithIconInsideTab(data) {
        applet.showPopupTabLabels = data.labels;
        applet.presentedProviders = [provider("codex", "Codex", 43), provider("claude", "Claude", 0),
            provider("pi", "Pi", -1)];
        // Small fonts shrink the strip while the icon keeps its theme size;
        // the shortest strip leaves no room for a gap and only bounds the bar.
        var small = Kirigami.Units.iconSizes.small;
        for (var stripHeight of [Kirigami.Units.gridUnit * 2.35, small + 12, small + 6]) {
            var roomy = stripHeight >= small + 12;
            providerTabsBar.implicitHeight = stripHeight;
            tryVerify(function() { return Math.abs(providerTabsBar.height - stripHeight) <= 1; });
            for (var index = 0; index < providerTabRepeater.count; index++) {
                var tab = providerTabRepeater.itemAt(index);
                var icon = findChild(tab, "providerTabIcon");
                var gauge = findChild(tab, "providerTabQuotaGauge");
                tryVerify(function() { return tab.height === providerTabsBar.tabHeight; });
                verify(waitForPolish(tab));
                var iconTop = icon.mapToItem(tab, 0, 0).y;
                var iconCenterX = icon.mapToItem(tab, icon.width / 2, 0).x;
                var where = data.tag + " at strip height " + stripHeight + ", tab " + index;
                if (!data.labels && roomy)
                    fuzzyCompare(iconCenterX, tab.width / 2, 0.5);
                if (data.labels && roomy) {
                    // Titles stay on the global tab labels' line.
                    var label = findChild(tab, "providerTabLabel");
                    fuzzyCompare(label.mapToItem(tab, 0, label.height / 2).y, tab.height / 2, 0.5);
                }
                if (!gauge.visible) {
                    if (roomy)
                        fuzzyCompare(iconTop + icon.height / 2, tab.height / 2, 1);
                    continue;
                }
                var gaugeTop = gauge.mapToItem(tab, 0, 0).y;
                verify(gaugeTop >= 0 && gaugeTop + gauge.height <= tab.height - 1, "gauge leaves tab: " + where);
                if (roomy) {
                    fuzzyCompare(gauge.mapToItem(tab, gauge.width / 2, 0).x, iconCenterX, 0.5);
                    verify(gaugeTop >= iconTop + icon.height + 1, "gauge overlaps icon: " + where);
                    fuzzyCompare((iconTop + gaugeTop + gauge.height) / 2, tab.height / 2, 1);
                }
            }
        }
    }

    function test_accountChangesCloseActionsAndPreserveVisibleFocus_data() {
        return [
            {tag: "selected-account-focused-action", identity: false, actionFocus: true},
            {tag: "account-identity-focused-action", identity: true, actionFocus: true},
            {tag: "selected-account-focused-tab", identity: false, actionFocus: false},
            {tag: "account-identity-focused-tab", identity: true, actionFocus: false}
        ];
    }

    function test_accountChangesCloseActionsAndPreserveVisibleFocus(data) {
        var focused = data.actionFocus ? findChild(providerActionRows.itemAt(0), "providerActionButton")
            : providerTabRepeater.itemAt(0).nextItemInFocusChain(true);
        focused.forceActiveFocus(Qt.TabFocusReason);
        verify(focused.activeFocus);
        if (data.identity)
            applet.selectedProviderData = {provider: "codex", account: "second-account", actions: actionsFor(true, "Refresh")};
        else
            applet.selectedAccount = "second-account";
        compare(applet.selectedProviderID, "codex");
        compare(providerActionsToggle.expanded, false);
        if (data.actionFocus) {
            verify(headerRefresh.focusControl.activeFocus && headerRefresh.focusControl.visible);
            verify(headerRefresh.focusControl.visualFocus);
        } else {
            verify(focused.activeFocus && focused.visible);
        }
    }

    function test_rosterChangesUpdateTheProviderActivatedByEachTab() {
        applet.presentedProviders = [provider("claude", "Claude", 30), provider("codex", "Codex", 40)];
        compare(providerTabRepeater.count, 2);
        var focus = providerTabRepeater.itemAt(0).nextItemInFocusChain(true);
        focus.forceActiveFocus(Qt.TabFocusReason);
        compare(focus.Accessible.name, "Claude");
        keyClick(Qt.Key_Return);
        compare(applet.selectedProviderID, "claude");

        applet.presentedProviders = [provider("gemini", "Gemini", 50)];
        compare(providerTabRepeater.count, 1);
        focus = providerTabRepeater.itemAt(0).nextItemInFocusChain(true);
        focus.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        compare(applet.selectedProviderID, "gemini");

        applet.presentedProviders = [];
        compare(providerTabRepeater.count, 0);
        compare(providerTabRepeater.itemAt(0), null);
        wait(0);
    }
}
'''


class ProviderTabRefreshTests(unittest.TestCase):
    def test_production_tabs_keep_focus_during_usage_refresh(self):
        applet = Surface("applet", root)
        qml = QML.replace("COMPONENTS_URL", (root / "contents/ui/components").as_uri())
        qml = qml.replace("PRODUCTION_REVEAL_SCROLL", applet.function_body("revealInScrollView"))
        qml = qml.replace("PRODUCTION_REPEATER", applet.id_block("providerTabRepeater"))
        qml = qml.replace("PRODUCTION_OVERVIEW_SCROLL", applet.id_block("overviewScroll"))
        qml = qml.replace("PRODUCTION_ACTION_SECTION", applet.id_block("providerActionsSection"))
        selection_key = re.search(r"readonly property string selectionKey: JSON\.stringify\(\[[\s\S]*?\]\)",
                                  applet.id_block("providerScroll"))
        self.assertIsNotNone(selection_key)
        qml = qml.replace("PRODUCTION_SELECTION_KEY", selection_key.group())
        qml = qml.replace("PRODUCTION_SELECTION_HANDLER", applet.handler_body("onSelectionKeyChanged"))
        with tempfile.TemporaryDirectory(prefix="codexbar-provider-tabs-") as temporary:
            fixture = Path(temporary) / "tst_provider_tab_refresh.qml"
            fixture.write_text(qml, encoding="utf-8")
            result = subprocess.run(
                [os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
                env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
                capture_output=True, text=True, timeout=30)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()

import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import "../TabStripGeometry.js" as TabStripGeometry
import "../ThemeContrast.js" as ThemeContrast

// Tab contents and activation belong to the caller. This module owns the
// viewport, overflow controls, selection reveal and keyboard focus navigation.
Item {
    id: strip
    objectName: "popupTabStrip"

    default property alias tabs: providerTabs.data
    required property real surfaceRadius
    readonly property color surfaceColor: Qt.tint(Kirigami.Theme.backgroundColor, providerTabsSurface.color)
    readonly property real tabHeight: providerTabsFlickable.height
    readonly property real tabRadius: Math.max(0, surfaceRadius - providerTabsFlickable.anchors.margins)
    readonly property real tabPageStep: Math.max(Kirigami.Units.gridUnit * 4, providerTabsFlickable.width * 0.6)
    readonly property real tabWheelStep: Kirigami.Units.gridUnit * 5
    readonly property real pageScrollPosition: providerTabsScroll.running
        ? providerTabsScroll.to : providerTabsFlickable.contentX
    readonly property PageButton disabledPageButton: {
        if (!tabsOverflow)
            return null;
        var mirrored = providerTabs.LayoutMirroring.enabled;
        if (pageScrollPosition <= 0)
            return mirrored ? nextTabsButton : previousTabsButton;
        if (pageScrollPosition >= providerTabsFlickable.contentWidth - providerTabsFlickable.width - 1)
            return mirrored ? previousTabsButton : nextTabsButton;
        return null;
    }
    // Both GlobalTab and the provider delegate expose focusControl and keyboardFocusVisible.
    property var selectedTab: null
    readonly property var navigationTab: {
        var window = strip.Window.window;
        var node = window ? window.activeFocusItem : null;
        while (node && node.parent !== providerTabs) {
            node = node.parent;
        }
        // Only keyboard navigation takes precedence over automatic selection.
        // A previous click can leave active focus on a different tab.
        return node && node.keyboardFocusVisible ? node : selectedTab;
    }
    // Let the tabs give up padding before reserving space for scroll buttons.
    // Measure against the full strip so the buttons cannot trigger overflow.
    readonly property bool tabsOverflow: width > 0 && providerTabs.Layout.minimumWidth > width - Kirigami.Units.smallSpacing

    implicitHeight: Kirigami.Units.gridUnit * 2.35

    function withAlpha(color, alpha) {
        return Qt.rgba(color.r, color.g, color.b, alpha);
    }

    function focusBorderColor(tabColor) {
        return ThemeContrast.readableBorderColor(Kirigami.Theme.focusColor,
            Qt.tint(surfaceColor, tabColor), surfaceColor, Kirigami.Theme.textColor);
    }

    function minimumTabWidth(labelWidth, preferredWidth) {
        // Keep the icon gap and both insets, even for a short label.
        var contentWidth = labelWidth + Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 4;
        return Math.min(preferredWidth, Math.max(implicitHeight - Kirigami.Units.smallSpacing, contentWidth));
    }

    function scrollTo(position, immediate) {
        var bounded = TabStripGeometry.boundedPosition(position, providerTabsFlickable.contentWidth, providerTabsFlickable.width);
        providerTabsScroll.stop();
        if (immediate || Kirigami.Units.shortDuration <= 0) {
            providerTabsFlickable.contentX = bounded;
            return;
        }
        providerTabsScroll.to = bounded;
        providerTabsScroll.start();
    }

    // A selection can jump straight between edges. Capture focus before Qt
    // clears it, and enable the destination before transferring focus.
    onDisabledPageButtonChanged: {
        var button = disabledPageButton;
        var keepFocus = button && button.visualFocus && !button.pointerPress;
        previousTabsButton.enabled = button !== previousTabsButton;
        nextTabsButton.enabled = button !== nextTabsButton;
        if (keepFocus) {
            if (button === nextTabsButton)
                previousTabsButton.forceActiveFocus(Qt.BacktabFocusReason);
            else
                nextTabsButton.forceActiveFocus(Qt.TabFocusReason);
        }
    }

    onTabsOverflowChanged: {
        if (!tabsOverflow && (previousTabsButton.visualFocus || nextTabsButton.visualFocus)
                && selectedTab && selectedTab.visible)
            selectedTab.focusControl.forceActiveFocus(Qt.TabFocusReason);
    }

    function scrollBy(delta, immediate) {
        var position = immediate ? providerTabsFlickable.contentX : pageScrollPosition;
        scrollTo(position + delta, immediate);
    }

    function scrollFromButton(button, direction) {
        var keyboard = !button.pointerPress;
        if (button.activeFocus)
            button.focusReason = keyboard ? Qt.ShortcutFocusReason : Qt.MouseFocusReason;
        var step = providerTabs.LayoutMirroring.enabled ? -tabPageStep : tabPageStep;
        scrollBy(direction * step, keyboard);
        button.pointerPress = false;
    }

    function stopPageScroll() {
        providerTabsScroll.stop();
    }

    function containsPointer(item, x, y) {
        return providerTabsFlickable.contains(item.mapToItem(providerTabsFlickable, x, y));
    }

    // Tabs come from three different delegates, so walk the parent
    // chain instead of keeping a registry of them in sync.
    function containsTab(item) {
        var node = item;
        while (node) {
            if (node === providerTabs) {
                return true;
            }
            node = node.parent;
        }
        return false;
    }

    function ensureVisible(item) {
        providerTabsScroll.stop();
        if (!providerTabsFlickable.interactive) {
            if (providerTabsFlickable.contentX !== 0) {
                providerTabsFlickable.contentX = 0;
            }
            return;
        }
        if (!item || item.width <= 0 || !containsTab(item)) {
            return;
        }
        providerTabsFlickable.cancelFlick();
        var target = TabStripGeometry.revealPosition(item.mapToItem(providerTabs, 0, 0).x, item.width, providerTabsFlickable.contentX, providerTabsFlickable.width, Kirigami.Units.gridUnit);
        // Keep an already-visible tab in place instead of aligning
        // it again on every focus or selection report.
        if (target !== null) {
            // Focus, selection and resize are direct navigation.
            // A focused tab must be visible before its next keypress.
            scrollTo(target, true);
        }
    }

    // Every tab kind reports through here: tracking only provider
    // tabs would leave a stale one selected once a global view is
    // picked, and a later resize would scroll it back into view.
    function claimSelectedTab(item, isSelected) {
        if (!isSelected) {
            if (selectedTab === item) {
                selectedTab = null;
            }
            return;
        }
        selectedTab = item;
        ensureVisible(navigationTab);
    }

    function revealFocusedOrSelectedTab() {
        var bounded = TabStripGeometry.boundedPosition(providerTabsFlickable.contentX, providerTabsFlickable.contentWidth, providerTabsFlickable.width);
        if (bounded !== providerTabsFlickable.contentX) {
            providerTabsScroll.stop();
            providerTabsFlickable.contentX = bounded;
        }
        // Manual activation lets focus leave the selected tab. Layout changes
        // must keep that navigation target visible until the user activates it.
        ensureVisible(navigationTab);
    }

    // A layout can move a tab after updating its implicit width, or move it
    // without changing the strip's total width. Observe the tab's final bounds.
    Connections {
        target: strip.navigationTab
        function onXChanged() { Qt.callLater(strip.revealFocusedOrSelectedTab); }
        function onWidthChanged() { Qt.callLater(strip.revealFocusedOrSelectedTab); }
    }

    // The focusable tabs in strip order, read off the focus chain
    // around the given tab. Both walks stop at the first item
    // outside the strip, and at a tab already collected in case
    // the chain wraps back without leaving the strip.
    function focusableTabs(item) {
        var tabs = [item];
        var candidate = item.nextItemInFocusChain(false);
        while (candidate && containsTab(candidate) && tabs.indexOf(candidate) < 0) {
            tabs.unshift(candidate);
            candidate = candidate.nextItemInFocusChain(false);
        }
        candidate = item.nextItemInFocusChain(true);
        while (candidate && containsTab(candidate) && tabs.indexOf(candidate) < 0) {
            tabs.push(candidate);
            candidate = candidate.nextItemInFocusChain(true);
        }
        return tabs;
    }

    // Arrow keys wrap around the strip and Home/End jump to its
    // ends, as in the WAI-ARIA tabs pattern. Focus moves without
    // selecting, so browsing tabs never switches the view.
    function navigateFromTab(item, key) {
        var action = "";
        switch (key) {
        case Qt.Key_Left:
            action = providerTabs.LayoutMirroring.enabled ? "next" : "previous";
            break;
        case Qt.Key_Right:
            action = providerTabs.LayoutMirroring.enabled ? "previous" : "next";
            break;
        case Qt.Key_Home:
            action = "first";
            break;
        case Qt.Key_End:
            action = "last";
            break;
        default:
            return false;
        }
        if (!item || !containsTab(item)) {
            return false;
        }
        var tabs = focusableTabs(item);
        var target = TabStripGeometry.keyboardTargetIndex(action, tabs.indexOf(item), tabs.length);
        if (target < 0) {
            return false;
        }
        // Refocusing the same control leaves both its focus reason and scroll position unchanged.
        var reason = action === "next" || action === "last" ? Qt.TabFocusReason : Qt.BacktabFocusReason;
        if (tabs[target] === item) {
            item.focusReason = reason;
            ensureVisible(item);
        } else {
            tabs[target].forceActiveFocus(reason);
        }
        return true;
    }

    Rectangle {
        id: providerTabsSurface

        anchors.fill: parent
        radius: strip.surfaceRadius
        color: strip.withAlpha(Kirigami.Theme.textColor, 0.035)
        border.width: 1
        border.color: strip.withAlpha(Kirigami.Theme.textColor, 0.06)
    }

    Flickable {
        id: providerTabsFlickable
        objectName: "providerTabsFlickable"

        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing / 2
        anchors.leftMargin: strip.tabsOverflow ? previousTabsButton.width + Kirigami.Units.smallSpacing : Kirigami.Units.smallSpacing / 2
        anchors.rightMargin: strip.tabsOverflow ? nextTabsButton.width + Kirigami.Units.smallSpacing : Kirigami.Units.smallSpacing / 2
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: providerTabs.width
        contentHeight: height
        interactive: contentWidth > width

        onMovementStarted: providerTabsScroll.stop()
        onWidthChanged: Qt.callLater(strip.revealFocusedOrSelectedTab)
        onContentWidthChanged: Qt.callLater(strip.revealFocusedOrSelectedTab)

        NumberAnimation {
            id: providerTabsScroll

            target: providerTabsFlickable
            property: "contentX"
            duration: Kirigami.Units.shortDuration
            easing.type: Easing.OutCubic
        }

        // Touchpads flick this strip horizontally, but a plain mouse
        // only sends a vertical wheel, which a horizontal-only
        // Flickable ignores; without this the overflowing tabs can
        // only be reached by dragging the strip.
        WheelHandler {
            enabled: providerTabsFlickable.interactive
            acceptedDevices: PointerDevice.Mouse

            onWheel: function (event) {
                var delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                if (delta === 0) {
                    return;
                }
                strip.scrollBy(-delta / 120 * strip.tabWheelStep, true);
            }
        }

        RowLayout {
            id: providerTabs

            width: strip.tabsOverflow ? implicitWidth : Math.min(implicitWidth, providerTabsFlickable.width)
            height: providerTabsFlickable.height
            spacing: Kirigami.Units.smallSpacing / 2
        }
    }

    Rectangle {
        id: previousTabsSeparator
        objectName: "previousTabsSeparator"

        visible: strip.tabsOverflow && previousTabsButton.enabled
        anchors.left: previousTabsButton.right
        anchors.leftMargin: Math.floor(Kirigami.Units.smallSpacing / 4)
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: strip.tabHeight - Kirigami.Units.smallSpacing * 2
        color: strip.withAlpha(Kirigami.Theme.textColor, 0.12)
        Accessible.ignored: true
    }

    Rectangle {
        id: nextTabsSeparator
        objectName: "nextTabsSeparator"

        visible: strip.tabsOverflow && nextTabsButton.enabled
        anchors.right: nextTabsButton.left
        anchors.rightMargin: Math.floor(Kirigami.Units.smallSpacing / 4)
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: strip.tabHeight - Kirigami.Units.smallSpacing * 2
        color: strip.withAlpha(Kirigami.Theme.textColor, 0.12)
        Accessible.ignored: true
    }

    component PageButton: PlasmaComponents.ToolButton {
        property bool pointerPress: false

        // Observe the press without taking the button's pointer grab.
        PointHandler { id: pointer; target: null }
        onPressed: pointerPress = pointer.active
        onCanceled: pointerPress = false
    }

    PageButton {
        id: previousTabsButton
        objectName: "previousTabsButton"

        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Kirigami.Units.smallSpacing / 2
        width: height
        height: parent.height - Kirigami.Units.smallSpacing
        visible: strip.tabsOverflow
        icon.name: providerTabs.LayoutMirroring.enabled ? "go-next-symbolic" : "go-previous-symbolic"
        text: i18n("Show previous tabs")
        display: PlasmaComponents.AbstractButton.IconOnly
        Accessible.name: text
        onClicked: strip.scrollFromButton(previousTabsButton, -1)

        PlainToolTip {
            plainText: previousTabsButton.text
            visible: previousTabsButton.hovered || previousTabsButton.visualFocus
            delay: Kirigami.Units.toolTipDelay
        }
    }

    PageButton {
        id: nextTabsButton
        objectName: "nextTabsButton"

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.rightMargin: Kirigami.Units.smallSpacing / 2
        width: height
        height: parent.height - Kirigami.Units.smallSpacing
        visible: strip.tabsOverflow
        icon.name: providerTabs.LayoutMirroring.enabled ? "go-previous-symbolic" : "go-next-symbolic"
        text: i18n("Show more tabs")
        display: PlasmaComponents.AbstractButton.IconOnly
        Accessible.name: text
        onClicked: strip.scrollFromButton(nextTabsButton, 1)

        PlainToolTip {
            plainText: nextTabsButton.text
            visible: nextTabsButton.hovered || nextTabsButton.visualFocus
            delay: Kirigami.Units.toolTipDelay
        }
    }
}

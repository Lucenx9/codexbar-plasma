import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../ThemeContrast.js" as ThemeContrast

Rectangle {
    id: tab

    required property var applet
    required property string title
    required property string iconName
    required property real tabHeight
    property bool selected: false
    property bool showLabel: true
    // Scrolling tab strip hosting this tab, so keyboard focus can pull an
    // overflowing tab back into view. Null when the host cannot overflow.
    property var tabStrip: null
    readonly property alias focusControl: tabFocus
    readonly property bool keyboardFocusVisible: tabFocus.visualFocus
    readonly property bool pressedInViewport: tabMouse.containsPress && (!tabStrip
        || tabStrip.containsPointer(tabMouse, tabMouse.mouseX, tabMouse.mouseY))
    readonly property color surfaceColor: Qt.tint(tabStrip ? tabStrip.surfaceColor : Kirigami.Theme.backgroundColor, color)
    readonly property color mutedForeground: applet.withAlpha(Kirigami.Theme.textColor, 0.72)
    readonly property color foreground: ThemeContrast.readableAccentColor(
        Qt.tint(surfaceColor, selected ? Kirigami.Theme.textColor : mutedForeground),
        surfaceColor, ThemeContrast.opaqueColor(Kirigami.Theme.textColor), 4.5)
    readonly property bool textTruncated: tabLabel.truncated
    readonly property real labelWidth: Math.ceil(tabLabelSizing.implicitWidth)
    // Split the width reserved around the label evenly, so the icon and label
    // sit centered in the selection surface instead of hugging its leading
    // edge. A tab too narrow for its label keeps the minimum inset.
    readonly property real contentInset: showLabel
        ? Math.max(Kirigami.Units.smallSpacing, Math.floor((width
            - Kirigami.Units.iconSizes.small - Kirigami.Units.smallSpacing
            - labelWidth) / 2))
        : Kirigami.Units.smallSpacing

    signal activated()

    Layout.fillWidth: showLabel
    Layout.minimumWidth: showLabel && tabStrip
        ? tabStrip.minimumTabWidth(labelWidth, Layout.preferredWidth)
        : Layout.preferredWidth
    Layout.preferredWidth: showLabel
        ? Math.max(Kirigami.Units.gridUnit * 5.2, labelWidth + Kirigami.Units.gridUnit * 2.2)
        : tabHeight
    Layout.preferredHeight: tabHeight
    implicitWidth: Layout.preferredWidth
    implicitHeight: tabHeight
    radius: tabStrip ? tabStrip.tabRadius : applet.roundedSurfaceRadius
    color: pressedInViewport
        ? applet.withAlpha(Kirigami.Theme.focusColor, 0.24)
        : (selected
        ? applet.withAlpha(Kirigami.Theme.focusColor, 0.18)
        : (keyboardFocusVisible
        ? applet.withAlpha(Kirigami.Theme.focusColor, 0.06)
        : (tabMouse.containsMouse ? applet.withAlpha(Kirigami.Theme.textColor, 0.05) : "transparent")))
    border.width: keyboardFocusVisible ? 1 : 0
    border.color: keyboardFocusVisible && tabStrip ? tabStrip.focusBorderColor(color) : Kirigami.Theme.focusColor
    scale: pressedInViewport ? 0.985 : 1

    function claimSelectedTab() {
        if (tab.tabStrip) {
            tab.tabStrip.claimSelectedTab(tab, tab.selected)
        }
    }

    function activate() {
        if (tab.tabStrip)
            tab.tabStrip.ensureVisible(tab)
        tab.activated()
    }

    onSelectedChanged: tab.claimSelectedTab()
    Component.onCompleted: tab.claimSelectedTab()

    Behavior on scale {
        enabled: targetValue === 1
        NumberAnimation {
            duration: Kirigami.Units.shortDuration
            easing.type: Easing.OutCubic
        }
    }

    // Controls.Control exposes Qt's visualFocus contract: mouse focus follows
    // the clicked tab without drawing or later restoring a keyboard-only ring.
    Controls.Control {
        id: tabFocus

        anchors.fill: parent
        activeFocusOnTab: true
        background: null

        onActiveFocusChanged: {
            if (activeFocus && tab.tabStrip) {
                tab.tabStrip.ensureVisible(tab)
            }
        }

        Accessible.role: Accessible.PageTab
        Accessible.name: tab.title
        Accessible.selectable: true
        Accessible.selected: tab.selected
        Accessible.onPressAction: {
            tabFocus.forceActiveFocus(Qt.ShortcutFocusReason)
            tabFocus.focusReason = Qt.ShortcutFocusReason
            tab.activate()
        }

        Keys.onPressed: function(event) {
            switch (event.key) {
            case Qt.Key_Space:
            case Qt.Key_Enter:
            case Qt.Key_Return:
            case Qt.Key_Select:
                tabFocus.focusReason = Qt.ShortcutFocusReason
                tab.activate()
                event.accepted = true
                break
            default:
                event.accepted = tab.tabStrip
                    ? tab.tabStrip.navigateFromTab(tabFocus, event.key)
                    : false
                break
            }
        }
    }

    MouseArea {
        id: tabMouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        // Counter the visual press scale to retain the full hit area.
        scale: 1 / tab.scale
        onPressed: {
            if (tab.tabStrip) {
                tab.tabStrip.stopPageScroll()
            }
        }
        onClicked: function(mouse) {
            if (tab.tabStrip && !tab.tabStrip.containsPointer(tabMouse, mouse.x, mouse.y)) {
                return
            }
            tabFocus.forceActiveFocus(Qt.MouseFocusReason)
            tabFocus.focusReason = Qt.MouseFocusReason
            tab.activate()
        }
    }

    PlainToolTip {
        parent: tabMouse
        visible: (!tab.showLabel || tab.textTruncated) && (tabMouse.containsMouse || tabFocus.visualFocus)
        plainText: tab.title
    }

    // Reserve the selected label's width so changing its weight cannot move
    // adjacent tabs or make the strip start overflowing on selection.
    PlainPlasmaLabel {
        id: tabLabelSizing

        visible: false
        Accessible.ignored: true
        text: tab.title
        font.weight: Font.DemiBold
    }

    RowLayout {
        id: globalTabContent

        anchors.fill: parent
        // Provider tabs center in the full height too, so labels in both groups
        // share a baseline when a large font fills the strip.
        anchors.leftMargin: tab.contentInset
        anchors.rightMargin: tab.contentInset
        // Spacing around the empty centering spacers would push the icon
        // off-center in narrow icon-only tabs.
        spacing: tab.showLabel ? Kirigami.Units.smallSpacing : 0

        Item {
            id: globalTabLeadingSpacer

            visible: !tab.showLabel
            Layout.fillWidth: !tab.showLabel
        }

        Kirigami.Icon {
            source: tab.iconName
            isMask: true
            color: tab.selected ? tab.applet.readableAccentColor(Kirigami.Theme.highlightColor, tab.surfaceColor)
                : tab.mutedForeground
            Layout.preferredWidth: Kirigami.Units.iconSizes.small
            Layout.preferredHeight: Kirigami.Units.iconSizes.small
        }

        Item {
            id: globalTabTrailingSpacer

            visible: !tab.showLabel
            Layout.fillWidth: !tab.showLabel
        }

        PlainPlasmaLabel {
            id: tabLabel

            visible: tab.showLabel
            text: tab.title
            font.weight: tab.selected ? Font.DemiBold : Font.Normal
            color: tab.foreground
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }
}

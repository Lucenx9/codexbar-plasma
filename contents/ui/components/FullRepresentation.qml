import QtQuick
import QtQuick.Window
import QtQuick.Controls as Controls
import QtQuick.Templates as Templates
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import "." as Components
import "../PopupHiddenRows.js" as PopupHiddenRows
import "../PopupHiddenSections.js" as PopupHiddenSections
import "../ThemeContrast.js" as ThemeContrast

Item {
    id: fullRoot

    required property var applet

    function revealInScrollView(scrollView, item) {
        var flickable = scrollView.contentItem as Flickable
        if (!flickable || !scrollView.visible || !item.visible) {
            return
        }
        var top = item.mapToItem(flickable.contentItem, 0, 0).y
        var bottom = top + item.height
        var target = flickable.contentY
        if (top < target) {
            target = top
        } else if (bottom > target + flickable.height) {
            target = Math.min(top, bottom - flickable.height)
        }
        var origin = flickable.originY
        var end = origin + Math.max(0, flickable.contentHeight - flickable.height)
        flickable.contentY = Math.max(origin, Math.min(target, end))
    }

    function revealFocusedProviderAction(action) {
        if (action && action.activeFocus && action.visualFocus) {
            revealInScrollView(providerScroll, action)
        }
    }

    function focusProviderAction(action, reason) {
        if (action.visible && action.enabled) {
            action.forceActiveFocus(reason)
            if (reason === Qt.TabFocusReason) {
                Qt.callLater(revealFocusedProviderAction, action)
            }
        }
    }

    // A Repeater can replace all its delegates when a hidden-items model
    // changes. Locate the next control in the updated list.
    function focusListAction(repeater, index, fallback, matches) {
        var previous = null
        for (var i = 0; i < repeater.count; i++) {
            var item = repeater.itemAt(i)
            var action = item ? item.visibilityAction : null
            if (!action || !action.visible || !action.enabled) {
                continue
            }
            if (matches ? matches(item) : i >= index) {
                focusProviderAction(action, Qt.TabFocusReason)
                return
            }
            if (!matches || previous === null) {
                previous = action
            }
        }
        focusProviderAction(previous || fallback, Qt.TabFocusReason)
    }

    function hideUsageRow(index, row, keyboardFocused) {
        applet.hidePopupUsageRow(applet.presentedProviderData ? applet.presentedProviderData.provider : "", row)
        if (keyboardFocused) {
            focusListAction(providerUsageRowsRepeater, index, hiddenUsageRowsToggle)
        }
    }

    function hideDetailSection(index, section, keyboardFocused) {
        applet.hidePopupDetailSection(applet.presentedProviderData ? applet.presentedProviderData.provider : "", section)
        if (keyboardFocused) {
            focusListAction(providerDetailsRepeater, index, hiddenSectionsToggle)
        }
    }

    function restoreHiddenUsageRow(index, row, keyboardFocused) {
        var key = keyboardFocused ? PopupHiddenRows.rowKey(row) : ""
        applet.restorePopupUsageRow(applet.presentedProviderData.provider, row)
        if (!keyboardFocused) {
            return
        }
        if (hiddenUsageRowsRepeater.count > 0) {
            focusListAction(hiddenUsageRowsRepeater, index, hiddenUsageRowsToggle)
        } else {
            focusListAction(providerUsageRowsRepeater, 0, providerActionsToggle,
                function(item) { return PopupHiddenRows.rowKey(item.rowData) === key })
        }
    }

    function restoreHiddenDetailSection(index, section, keyboardFocused) {
        var key = keyboardFocused ? PopupHiddenSections.sectionKey(section) : ""
        applet.restorePopupDetailSection(applet.presentedProviderData.provider, section)
        if (!keyboardFocused) {
            return
        }
        if (hiddenDetailSectionsRepeater.count > 0) {
            focusListAction(hiddenDetailSectionsRepeater, index, hiddenSectionsToggle)
        } else {
            focusListAction(providerDetailsRepeater, 0, providerActionsToggle,
                function(item) { return PopupHiddenSections.sectionKey(item.sectionData) === key })
        }
    }

    // Quota and monthly-credit rows share their presentation bindings.
    Component {
        id: providerUsageDelegate

        Components.ProviderUsageRow {
            required property int index
            required property var modelData

            rowData: modelData
            showPace: fullRoot.applet.showPopupPace !== false
            hideable: fullRoot.applet.popupUsageRowHideable(rowData)
            percentText: fullRoot.applet.usagePercentText(rowData)
            paceText: fullRoot.applet.usagePaceText(rowData)
            dailyAllowanceText: fullRoot.applet.showMonthlyDailyAllowance === true
                ? fullRoot.applet.usageDailyAllowanceText(rowData) : ""
            resetText: fullRoot.applet.resetTextForRow(rowData)
            confidenceText: fullRoot.applet.usageConfidenceText(rowData)
            shownPercent: fullRoot.applet.displayPercent(rowData)
            markerPercent: fullRoot.applet.paceMarkerPercent(rowData)
            meterColor: fullRoot.applet.quotaMeterColor(rowData,
                fullRoot.applet.providerReadableColor(
                    fullRoot.applet.presentedProviderData ? fullRoot.applet.presentedProviderData.provider : "",
                    Kirigami.Theme.backgroundColor))
            warningMarkers: fullRoot.applet.quotaWarningMarkers(rowData).map(function(marker) {
                return { percent: marker.percent,
                    color: fullRoot.applet.withAlpha(fullRoot.applet.statusBadgeColor(marker.severity), 0.72),
                    description: marker.severity === "minor"
                        ? i18n("Warning at %1% used", fullRoot.applet.quotaWarningPercent.toLocaleString(Qt.locale(), 'f', 0))
                        : i18n("Critical at %1% used", fullRoot.applet.quotaCriticalPercent.toLocaleString(Qt.locale(), 'f', 0)) }
            })
            meterTrackHeight: fullRoot.applet.meterTrackHeight
            secondaryTextOpacity: fullRoot.applet.secondaryTextOpacity

            onHideRequested: fullRoot.hideUsageRow(index, rowData, visibilityAction.visualFocus)
        }
    }

    // Every content section shares one standard height, so switching tabs
    // never resizes the dialog. Only the content-less states (loading,
    // empty setup, missing CLI) stay compact and content-driven.
    readonly property int maximumPopupHeight: Kirigami.Units.gridUnit * 38
    readonly property int minimumPopupHeight: Kirigami.Units.gridUnit * 20
    readonly property int popupContentHeight: Math.ceil(popupContent.implicitHeight)
        + popupContent.anchors.margins * 2
    // Provider and Overview tabs imply a non-empty roster.
    readonly property bool standardHeightActive: applet.providers.length > 0
        || applet.spendSelected || applet.sessionsSelected

    implicitWidth: Kirigami.Units.gridUnit * (applet.spendSelected && applet.costUsageEnabled !== false && spendView.expandedView ? 50 : 34)
    implicitHeight: standardHeightActive
        ? maximumPopupHeight
        : Math.max(minimumPopupHeight,
            Math.min(maximumPopupHeight, popupContentHeight))
    Layout.minimumWidth: Kirigami.Units.gridUnit * 30
    Layout.minimumHeight: Math.min(Kirigami.Units.gridUnit * 28, implicitHeight)
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: implicitHeight

    readonly property string providerErrorRaw: applet.selectedProviderData
        ? String(applet.selectedProviderData.error || "") : ""

    // Two different problems reach an empty popup. A shell that cannot run
    // the configured executable needs a command path, not a retry, so it
    // takes its own state instead of sharing the provider setup message.
    readonly property bool commandPathMissing: applet.commandPathFailed
        && applet.providers.length === 0
        && !applet.loading

    readonly property bool globalErrorActive: applet.providerUsageFeedbackVisible && applet.errorText.length > 0
        && !fullRoot.commandPathMissing
        && (!applet.selectedProviderData || applet.selectedProviderData.error !== applet.errorText)

    Controls.Action {
        id: retryUsageAction

        text: i18n("Retry")
        icon.name: "view-refresh"
        enabled: !applet.loading
        onTriggered: applet.retryUsage()
    }

    Controls.Action {
        id: usageSettingsAction

        text: i18n("Settings…")
        icon.name: "configure"
        onTriggered: applet.performAction("settings")
    }

    Controls.Action {
        id: prepareCliAction

        text: i18n("Install and use CLI")
        icon.name: "download"
        enabled: fullRoot.commandPathMissing && !applet.cliSetupBusy
        onTriggered: applet.prepareCli()
    }

    Controls.Action {
        id: configureProvidersAction

        text: i18n("Configure providers…")
        icon.name: "configure"
        onTriggered: applet.performAction("settings")
    }

    Components.PlainInlineMessage {
        id: globalErrorMessage
        parent: applet.presentedProviderData ? providerErrorSlot
            : applet.overviewSelected ? overviewErrorSlot : emptyErrorSlot
        objectName: "globalErrorMessage"

        visible: fullRoot.globalErrorActive
        plainText: applet.usageErrorText(applet.errorText) + "\n\n" + applet.usageRecoveryHint(applet.errorText)
        // A network failure is transient, not a configuration problem.
        type: applet.usageErrorKind(applet.errorText).length > 0
            ? Kirigami.MessageType.Warning : Kirigami.MessageType.Error
        actions: [retryUsageAction, usageSettingsAction]
        width: parent.width
        height: implicitHeight
    }

    // Content sits directly on the Plasma dialog background. The dialog already
    // draws the frame, so an inner outline would only nest a card inside it.
    ColumnLayout {
        id: popupContent

        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing + Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.largeSpacing

        Components.PopupTabStrip {
            id: providerTabsBar

            visible: applet.providers.length > 0 || applet.spendAvailable || applet.sessionsAvailable
            surfaceRadius: applet.roundedSurfaceRadius
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 2.35

            Components.GlobalTab {
                id: overviewTab
                objectName: "overviewTab"

                visible: applet.overviewAvailable
                applet: fullRoot.applet
                title: i18n("Overview")
                showLabel: applet.showPopupTabLabels
                tabStrip: providerTabsBar
                iconName: "view-grid-symbolic"
                tabHeight: providerTabsBar.tabHeight
                selected: applet.overviewSelected
                onActivated: {
                    applet.selectGlobalView("overview")
                }
            }

            Components.GlobalTab {
                id: spendTab

                visible: applet.spendAvailable
                applet: fullRoot.applet
                title: i18n("Usage & Spend")
                showLabel: applet.showPopupTabLabels
                tabStrip: providerTabsBar
                iconName: "office-chart-bar"
                tabHeight: providerTabsBar.tabHeight
                selected: applet.spendSelected
                onActivated: applet.selectGlobalView("spend")
            }

            Components.GlobalTab {
                id: sessionsTab

                visible: applet.sessionsAvailable
                applet: fullRoot.applet
                title: i18n("Sessions")
                showLabel: applet.showPopupTabLabels
                tabStrip: providerTabsBar
                iconName: "system-run-symbolic"
                tabHeight: providerTabsBar.tabHeight
                selected: applet.sessionsSelected
                onActivated: applet.selectGlobalView("sessions")
            }

            Rectangle {
                visible: applet.providers.length > 0
                    && (applet.overviewAvailable || applet.spendAvailable || applet.sessionsAvailable)
                Layout.preferredHeight: providerTabsBar.tabHeight - Kirigami.Units.smallSpacing * 2
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignVCenter
                color: applet.withAlpha(Kirigami.Theme.textColor, 0.12)
            }

            Repeater {
                id: providerTabRepeater

                // Snapshot values change on refresh; the ordered IDs
                // keep the focused delegate alive while its data updates.
                model: fullRoot.applet.presentedProviders.map(function(item) { return item.provider })

                delegate: Rectangle {
                    id: providerTab

                    required property int index
                    required property var modelData
                    modelData: fullRoot.applet.presentedProviders[index]
                        || ({provider: "", title: "", error: ""})
                    readonly property bool selected: index === applet.selectedProviderIndex
                    readonly property alias focusControl: providerFocus
                    readonly property bool keyboardFocusVisible: providerFocus.visualFocus
                    readonly property bool pressedInViewport: providerTabMouse.containsPress
                        && providerTabsBar.containsPointer(providerTabMouse, providerTabMouse.mouseX, providerTabMouse.mouseY)
                    readonly property real meter: applet.switcherPercent(modelData)
                    readonly property color accent: applet.providerReadableColor(
                        modelData.provider,
                        Kirigami.Theme.backgroundColor)
                    // Dim before correcting contrast. A failed refresh can
                    // leave the previous quota visible on the tinted track.
                    readonly property bool dimmed: modelData.error.length > 0 && !selected
                        && !keyboardFocusVisible && !providerTabMouse.containsMouse
                    readonly property real identityOpacity: selected ? 1.0 : (dimmed ? 0.45 : 0.72)
                    readonly property color surfaceColor: Qt.tint(providerTabsBar.surfaceColor, color)
                    readonly property color foreground: ThemeContrast.readableAccentColor(
                        Qt.tint(surfaceColor, applet.withAlpha(Kirigami.Theme.textColor, identityOpacity)),
                        surfaceColor, Kirigami.Theme.textColor, 4.5)
                    readonly property color identityColor: ThemeContrast.readableBorderColor(
                        Qt.tint(surfaceColor, applet.withAlpha(accent, identityOpacity)),
                        meter >= 0 ? Qt.tint(surfaceColor, providerTabQuotaGauge.color) : surfaceColor,
                        surfaceColor, Kirigami.Theme.textColor)
                    readonly property real gaugeGap: Math.round(Kirigami.Units.smallSpacing * 0.75)
                    readonly property real gaugeHeight: Math.max(3, Math.round(Kirigami.Units.gridUnit * 0.16))
                    // Raise the icon by half the bar so icon and bar are centered
                    // together; a tab without a quota centers its icon. Labels
                    // stay on the same line as the global tab labels.
                    readonly property real gaugeShift: meter >= 0 ? (gaugeGap + gaugeHeight) / 2 : 0
                    readonly property real labelWidth: Math.ceil(providerTabLabelSizing.implicitWidth)
                    // Center the icon and label in the tab, as GlobalTab does. A
                    // title capped at the maximum tab width keeps the minimum inset.
                    readonly property real contentInset: applet.showPopupTabLabels
                        ? Math.max(Kirigami.Units.smallSpacing, Math.floor((width
                            - Kirigami.Units.iconSizes.small - Kirigami.Units.smallSpacing
                            - labelWidth) / 2))
                        : Kirigami.Units.smallSpacing

                    function activate() {
                        applet.selectedProviderID = modelData.provider
                        applet.selectionInitialized = true
                    }

                    // An auto-selected provider can sit past the right
                    // edge; keep the active tab reachable and visible.
                    function claimSelectedTab() {
                        providerTabsBar.claimSelectedTab(providerTab, selected)
                    }

                    Layout.fillWidth: applet.showPopupTabLabels
                    Layout.minimumWidth: applet.showPopupTabLabels
                        ? providerTabsBar.minimumTabWidth(labelWidth, Layout.preferredWidth)
                        : Layout.preferredWidth
                    Layout.preferredWidth: applet.showPopupTabLabels
                        ? Math.min(
                            Kirigami.Units.gridUnit * 7,
                            Math.max(Kirigami.Units.gridUnit * 4.2,
                                labelWidth + Kirigami.Units.gridUnit * 2.2))
                        : providerTabsBar.tabHeight
                    Layout.preferredHeight: providerTabsBar.tabHeight
                    radius: providerTabsBar.tabRadius
                    color: pressedInViewport
                        ? applet.withAlpha(Kirigami.Theme.focusColor, 0.24)
                        : (selected
                        ? applet.withAlpha(Kirigami.Theme.focusColor, 0.18)
                        : (keyboardFocusVisible
                        ? applet.withAlpha(Kirigami.Theme.focusColor, 0.06)
                        : (providerTabMouse.containsMouse ? applet.withAlpha(Kirigami.Theme.textColor, 0.05) : "transparent")
                        ))
                    border.width: keyboardFocusVisible ? 1 : 0
                    border.color: keyboardFocusVisible ? providerTabsBar.focusBorderColor(color) : Kirigami.Theme.focusColor
                    scale: pressedInViewport ? 0.985 : 1
                    onSelectedChanged: providerTab.claimSelectedTab()
                    Component.onCompleted: providerTab.claimSelectedTab()

                    Behavior on scale {
                        enabled: targetValue === 1
                        NumberAnimation {
                            duration: Kirigami.Units.shortDuration
                            easing.type: Easing.OutCubic
                        }
                    }

                    Controls.Control {
                        id: providerFocus

                        anchors.fill: parent
                        activeFocusOnTab: true
                        background: null

                        onActiveFocusChanged: {
                            if (activeFocus) {
                                providerTabsBar.ensureVisible(providerTab)
                            }
                        }

                        Accessible.role: Accessible.PageTab
                        Accessible.name: providerTab.modelData.title
                        Accessible.description: applet.switcherDescription(providerTab.modelData)
                        Accessible.selectable: true
                        Accessible.selected: providerTab.selected
                        Accessible.onPressAction: {
                            providerFocus.forceActiveFocus(Qt.ShortcutFocusReason)
                            providerFocus.focusReason = Qt.ShortcutFocusReason
                            providerTabsBar.ensureVisible(providerTab)
                            providerTab.activate()
                        }

                        Keys.onPressed: function(event) {
                            switch (event.key) {
                            case Qt.Key_Space:
                            case Qt.Key_Enter:
                            case Qt.Key_Return:
                            case Qt.Key_Select:
                                providerFocus.focusReason = Qt.ShortcutFocusReason
                                providerTabsBar.ensureVisible(providerTab)
                                providerTab.activate()
                                event.accepted = true
                                break
                            default:
                                event.accepted = providerTabsBar.navigateFromTab(providerFocus, event.key)
                                break
                            }
                        }
                    }

                    MouseArea {
                        id: providerTabMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // Counter the visual press scale to retain the full hit area.
                        scale: 1 / providerTab.scale
                        onPressed: providerTabsBar.stopPageScroll()
                        onClicked: function(mouse) {
                            if (!providerTabsBar.containsPointer(providerTabMouse, mouse.x, mouse.y)) {
                                return
                            }
                            providerFocus.forceActiveFocus(Qt.MouseFocusReason)
                            providerFocus.focusReason = Qt.MouseFocusReason
                            providerTab.activate()
                        }
                    }

                    // The compact gauge has no numeric readout. Hover and keyboard
                    // focus reveal the quota, retained-data state and errors.
                    PlainToolTip {
                        parent: providerTabMouse
                        visible: providerTabMouse.containsMouse || providerFocus.visualFocus
                        plainText: [modelData.title, applet.switcherDescription(modelData)]
                            .filter(function(part) { return part.length > 0 }).join("\n")
                    }

                    PlainPlasmaLabel {
                        id: providerTabLabelSizing

                        visible: false
                        Accessible.ignored: true
                        text: providerTab.modelData.title
                        font.weight: Font.DemiBold
                    }

                    RowLayout {
                        id: providerTabContent

                        anchors.fill: parent
                        anchors.leftMargin: providerTab.contentInset
                        anchors.rightMargin: providerTab.contentInset
                        // Rows center vertically, so the full height only gives the
                        // raised icon room in short strips without moving labels.
                        // Spacing around the empty centering spacers would push
                        // the icon off-center in narrow icon-only tabs.
                        spacing: applet.showPopupTabLabels ? Kirigami.Units.smallSpacing : 0

                        Item {
                            id: providerTabLeadingSpacer

                            visible: !applet.showPopupTabLabels
                            Layout.fillWidth: !applet.showPopupTabLabels
                        }

                        Kirigami.Icon {
                            id: providerTabIcon
                            objectName: "providerTabIcon"
                            source: applet.providerIconSource(modelData.provider)
                            fallback: "view-statistics"
                            isMask: applet.providerIconIsMask(modelData.provider)
                            color: providerTab.identityColor
                            Layout.preferredWidth: Kirigami.Units.iconSizes.small
                            Layout.preferredHeight: Kirigami.Units.iconSizes.small
                            Layout.bottomMargin: providerTab.gaugeShift * 2
                        }

                        Item {
                            id: providerTabTrailingSpacer

                            visible: !applet.showPopupTabLabels
                            Layout.fillWidth: !applet.showPopupTabLabels
                        }

                        PlainPlasmaLabel {
                            id: providerTabLabel
                            objectName: "providerTabLabel"

                            visible: applet.showPopupTabLabels
                            text: modelData.title
                            font.weight: providerTab.selected ? Font.DemiBold : Font.Normal
                            color: providerTab.foreground
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Rectangle {
                        id: providerTabQuotaGauge
                        objectName: "providerTabQuotaGauge"
                        visible: providerTab.meter >= 0
                        // A short bar under the icon, as wide as the icon and
                        // centered with it. It stays inside the tab, so it reads
                        // as a per-provider meter rather than a selection underline.
                        // Anchors mirror with the layout in RTL locales.
                        anchors.left: parent.left
                        anchors.leftMargin: applet.showPopupTabLabels
                            ? providerTabContent.anchors.leftMargin
                            : Math.round((parent.width - width) / 2)
                        anchors.top: parent.top
                        // Short strips from small fonts keep the bar inside the tab.
                        anchors.topMargin: Math.min(
                            Math.round((parent.height + Kirigami.Units.iconSizes.small) / 2
                                - providerTab.gaugeShift + providerTab.gaugeGap),
                            Math.floor(parent.height - height - 1))
                        width: Kirigami.Units.iconSizes.small
                        height: providerTab.gaugeHeight
                        radius: height / 2
                        // A provider-tinted track keeps the scale visible at zero.
                        // withAlpha replaces alpha, so scale by the tab's
                        // identity opacity for an empty gauge to dim as well.
                        color: applet.withAlpha(providerTab.accent, 0.25 * providerTab.identityOpacity)
                        clip: true
                        Accessible.ignored: true

                        Rectangle {
                            objectName: "providerTabQuotaFill"
                            anchors.left: parent.left
                            height: parent.height
                            width: providerTab.meter <= 0 ? 0 : Math.max(1,
                                Math.round(parent.width * Math.max(0, Math.min(100, providerTab.meter)) / 100))
                            radius: parent.radius
                            color: providerTab.identityColor
                        }
                    }
                }
            }
        }

        // A plain Item absorbs the leftover popup height; a RowLayout here
        // inherits its children's maximum height, so the layout engine would
        // spread the slack across every row and push the tab bar downwards.
        Item {
            id: providerUsageLoadingRow

            visible: applet.providerUsageFeedbackVisible
                && applet.providers.length === 0
                && !fullRoot.commandPathMissing
                && applet.loading
                && applet.errorText.length === 0
            Layout.fillWidth: true
            Layout.fillHeight: true

            RowLayout {
                visible: applet.loading && applet.errorText.length === 0
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.width)
                spacing: Kirigami.Units.smallSpacing

                Controls.BusyIndicator {
                    running: providerUsageLoadingRow.visible && parent.visible
                    Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                }

                PlainPlasmaLabel {
                    text: i18n("Loading usage…")
                    opacity: applet.secondaryTextOpacity
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
            }
        }

        PlasmaComponents.ScrollView {
            id: emptyErrorScroll
            objectName: "emptyErrorScroll"

            visible: applet.providerUsageFeedbackVisible
                && applet.providers.length === 0
                && !fullRoot.commandPathMissing
                && applet.errorText.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true
            PlasmaComponents.ScrollBar.horizontal.policy: PlasmaComponents.ScrollBar.AlwaysOff

            ColumnLayout {
                width: Math.max(0, emptyErrorScroll.availableWidth - Kirigami.Units.smallSpacing)
                height: Math.max(implicitHeight, emptyErrorScroll.availableHeight)
                spacing: Kirigami.Units.largeSpacing

                Item {
                    id: emptyErrorSlot

                    visible: globalErrorMessage.parent === emptyErrorSlot && fullRoot.globalErrorActive
                    implicitHeight: fullRoot.globalErrorActive ? globalErrorMessage.implicitHeight : 0
                    Layout.fillWidth: true
                }

                Item {
                    visible: applet.errorText.length > 0 && !applet.loading
                    implicitHeight: Kirigami.Units.iconSizes.large
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Kirigami.Icon {
                        id: providerUsageErrorIcon
                        objectName: "providerUsageErrorIcon"

                        anchors.centerIn: parent
                        source: "dialog-error-symbolic"
                        fallback: "dialog-error"
                        width: Kirigami.Units.iconSizes.large
                        height: Kirigami.Units.iconSizes.large
                        opacity: 0.5
                    }
                }
            }
        }

        Item {
            id: missingCommandMessage

            implicitHeight: missingCommandContent.implicitHeight
            visible: fullRoot.commandPathMissing
            Layout.fillWidth: true
            Layout.fillHeight: true

            Connections {
                target: missingCommandScroll.Window.window

                function onActiveFocusItemChanged() {
                    var focused = missingCommandScroll.Window.window.activeFocusItem
                    var owner = focused
                    while (owner && owner !== missingCommandContent) {
                        owner = owner.parent
                    }
                    if (!owner || !missingCommandScroll.visible) {
                        return
                    }
                    var flickable = missingCommandFlickable
                    var top = focused.mapToItem(flickable.contentItem, 0, 0).y
                    if (top < flickable.contentY) {
                        flickable.contentY = top
                    } else if (top + focused.height > flickable.contentY + flickable.height) {
                        flickable.contentY = top + focused.height - flickable.height
                    }
                }
            }

            PlasmaComponents.ScrollView {
                id: missingCommandScroll
                objectName: "missingCommandScroll"

                anchors.fill: parent
                contentWidth: availableWidth
                clip: true
                PlasmaComponents.ScrollBar.horizontal.policy: PlasmaComponents.ScrollBar.AlwaysOff

                Flickable {
                    id: missingCommandFlickable

                    contentWidth: width
                    contentHeight: Math.max(missingCommandContent.implicitHeight, height)
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: missingCommandContent
                        y: Math.max(0, (missingCommandScroll.availableHeight - implicitHeight) / 2)
                        width: missingCommandScroll.availableWidth
                        spacing: Kirigami.Units.smallSpacing

                        PlainPlaceholderMessage {
                            id: missingCommandPlaceholder
                            objectName: "missingCommandPlaceholder"

                            Layout.fillWidth: true
                            plainText: i18n("CodexBar CLI not found")
                            plainExplanation: i18n("Cannot run '%1'. Install the CLI or set an existing CLI path in Settings > Diagnostics.", applet.commandPath)
                            icon.name: "download"
                            type: Kirigami.PlaceholderMessage.Type.Actionable
                            helpfulAction: prepareCliAction
                        }

                        Controls.BusyIndicator {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                            running: applet.cliSetupBusy
                            visible: running
                        }

                        PlainControlsLabel {
                            objectName: "popupCliSetupStatus"
                            Layout.fillWidth: true
                            text: applet.cliSetupStatus
                            visible: text.length > 0
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                        }

                        Controls.Button {
                            objectName: "popupCliSetupSettings"
                            Layout.alignment: Qt.AlignHCenter
                            action: usageSettingsAction
                        }
                    }
                }
            }
        }

        Item {
            id: emptyProvidersMessage

            implicitHeight: emptyProvidersPlaceholder.implicitHeight
            visible: applet.providers.length === 0
                && !applet.globalViewSelected
                && !fullRoot.commandPathMissing
                && applet.errorText.length === 0
                && !applet.loading
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Keep the native placeholder together while this item fills the view.
            PlainPlaceholderMessage {
                id: emptyProvidersPlaceholder
                objectName: "emptyProvidersPlaceholder"

                anchors.centerIn: parent
                width: parent.width
                plainText: i18n("No provider data")
                plainExplanation: i18n("Open Providers in widget settings. Enable a provider or configure one.")
                icon.name: "view-statistics-symbolic"
                type: Kirigami.PlaceholderMessage.Type.Actionable
                helpfulAction: configureProvidersAction
            }
        }

        Components.SpendView {
            id: spendView
            objectName: "popupSpendView"
            visible: applet.spendSelected && !fullRoot.commandPathMissing
            applet: fullRoot.applet
        }

        Components.SessionsView {
            visible: applet.sessionsSelected && !fullRoot.commandPathMissing
            applet: fullRoot.applet
        }

        ColumnLayout {
            visible: applet.overviewSelected
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Kirigami.Units.largeSpacing

            RowLayout {
                id: overviewHeaderRow

                Layout.fillWidth: true
                Layout.rightMargin: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing / 2

                    PlainHeading {
                        text: i18n("Overview")
                        level: 2
                        type: Kirigami.Heading.Type.Primary
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    PlainPlasmaLabel {
                        id: overviewMetaLabel

                        objectName: "overviewProviderCountLabel"
                        readonly property int providerCount: applet.overviewProviderItems.length
                        readonly property int totalProviderCount: applet.providers.length
                        readonly property string countText: providerCount < totalProviderCount
                            ? i18np("%2 of %1 provider", "%2 of %1 providers", totalProviderCount, providerCount)
                            : applet.providerCountText(providerCount)

                        // Same separator as the Sessions and Usage & Spend headers.
                        text: [applet.lastUpdatedText, countText]
                            .filter(function(part) { return part.length > 0 })
                            .join(" \u00b7 ")
                        font: Qt.font(Object.assign({}, Kirigami.Theme.smallFont, { features: { "tnum": 1 } }))
                        opacity: applet.secondaryTextOpacity
                        Layout.fillWidth: true
                        elide: Text.ElideRight

                        HoverHandler {
                            id: overviewMetaLabelHover
                        }

                        PlainToolTip {
                            parent: overviewMetaLabel
                            visible: overviewMetaLabel.truncated && overviewMetaLabelHover.hovered
                            plainText: overviewMetaLabel.text
                        }
                    }
                }

                Components.RefreshButton {
                    Layout.alignment: Qt.AlignTop
                    busy: applet.loading
                    label: i18n("Refresh")
                    onRequested: applet.refreshNow(true)
                }
            }

            PlasmaComponents.ScrollView {
                id: overviewScroll
                objectName: "overviewScroll"

                function revealFocusedRow(row) {
                    if (row && row.keyboardFocusVisible) {
                        fullRoot.revealInScrollView(overviewScroll, row)
                    }
                }

                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                clip: true
                PlasmaComponents.ScrollBar.horizontal.policy: PlasmaComponents.ScrollBar.AlwaysOff

                ColumnLayout {
                    width: Math.max(
                        0,
                        overviewScroll.availableWidth - Kirigami.Units.smallSpacing)
                    spacing: Kirigami.Units.largeSpacing

                    Item {
                        id: overviewErrorSlot

                        visible: globalErrorMessage.parent === overviewErrorSlot && fullRoot.globalErrorActive
                        implicitHeight: fullRoot.globalErrorActive ? globalErrorMessage.implicitHeight : 0
                        Layout.fillWidth: true
                    }

                    Repeater {
                        id: overviewProviderRepeater

                        model: applet.presentedOverviewProviders.map(function(item) { return item.provider })

                        delegate: Components.OverviewProviderRow {
                            id: providerRow

                            required property int index

                            applet: fullRoot.applet
                            modelData: fullRoot.applet.presentedOverviewProviders[index]
                                || ({provider: "", title: "", error: "", rows: []})
                            onKeyboardFocusVisibleChanged: {
                                if (keyboardFocusVisible) {
                                    Qt.callLater(overviewScroll.revealFocusedRow, providerRow)
                                }
                            }
                            onSelected: function(providerData, reason) {
                                var tab = providerTabRepeater.itemAt(applet.providerIndex(providerData))
                                if (tab) {
                                    tab.focusControl.forceActiveFocus(reason)
                                    tab.activate()
                                }
                            }
                        }
                    }
                }
            }
        }

        ColumnLayout {
            visible: applet.presentedProviderData !== null
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Kirigami.Units.largeSpacing

            Components.ProviderHeader {
                id: providerHeader

                applet: fullRoot.applet
                providerData: applet.presentedProviderData
            }

            PlasmaComponents.ScrollView {
                id: providerScroll
                objectName: "providerScroll"

                Connections {
                    target: providerScroll.Window.window

                    function onActiveFocusItemChanged() {
                        var focused = providerScroll.Window.activeFocusItem as Templates.Control
                        if (!focused || !focused.visualFocus) {
                            return
                        }
                        var owner = focused.parent
                        while (owner && owner !== providerScrollContent) {
                            owner = owner.parent
                        }
                        if (owner) {
                            fullRoot.revealInScrollView(providerScroll, focused)
                        }
                    }
                }

                readonly property string selectionKey: JSON.stringify([
                    applet.selectedProviderData ? applet.selectedProviderData.provider : "",
                    applet.selectedProviderData
                        ? applet.selectedAccountForProvider(applet.selectedProviderData.provider) : "",
                    applet.accountKey(applet.selectedProviderData)
                ])

                onSelectionKeyChanged: {
                    providerActionsSection.collapseForSelection()
                    var flickable = contentItem as Flickable
                    if (flickable) {
                        flickable.cancelFlick()
                        flickable.contentY = 0
                    }
                }

                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                clip: true
                PlasmaComponents.ScrollBar.horizontal.policy: PlasmaComponents.ScrollBar.AlwaysOff

                ColumnLayout {
                    id: providerScrollContent

                    width: Math.max(
                        0,
                        providerScroll.availableWidth - Kirigami.Units.smallSpacing)
                    spacing: Kirigami.Units.largeSpacing

                    Item {
                        id: providerErrorSlot

                        visible: globalErrorMessage.parent === providerErrorSlot && fullRoot.globalErrorActive
                        implicitHeight: fullRoot.globalErrorActive ? globalErrorMessage.implicitHeight : 0
                        Layout.fillWidth: true
                    }

                    Components.ProviderAccountsPanel {
                        applet: fullRoot.applet
                        providerData: applet.selectedProviderData
                        onFocusFallbackRequested: function(reason) {
                            fullRoot.focusProviderAction(providerActionsToggle, reason)
                        }
                    }

                    // A compact pill that hugs its text, tinted with the same
                    // severity color as the header badge and the panel dot.
                    Rectangle {
                        id: providerStatusMessage
                        objectName: "providerStatusMessage"

                        readonly property color tone: applet.presentedProviderData
                            ? applet.statusBadgeColor(applet.presentedProviderData.statusSeverity)
                            : "transparent"
                        readonly property real horizontalPadding: Kirigami.Units.smallSpacing * 2.5
                        readonly property real verticalPadding: Kirigami.Units.smallSpacing
                        readonly property real chromeWidth: horizontalPadding * 2
                            + providerStatusDot.width + Kirigami.Units.smallSpacing * 1.5

                        visible: applet.presentedProviderData
                            && applet.presentedProviderData.hasIncident
                            && applet.presentedProviderData.statusKnown !== false
                            && applet.presentedProviderData.status
                            && applet.presentedProviderData.status.length > 0
                        Layout.preferredWidth: Math.min(parent.width,
                            providerStatusLabel.implicitWidth + chromeWidth)
                        implicitHeight: providerStatusLabel.height + verticalPadding * 2
                        radius: providerStatusLabel.lineCount > 1
                            ? Kirigami.Units.cornerRadius * 2
                            : height / 2
                        color: applet.withAlpha(tone, 0.14)
                        border.width: 1
                        border.color: applet.withAlpha(tone, 0.32)

                        Rectangle {
                            id: providerStatusDot

                            anchors.left: parent.left
                            anchors.leftMargin: providerStatusMessage.horizontalPadding
                            // Centered on the first line, sized to the text.
                            y: providerStatusLabel.y + (providerStatusMetrics.height - height) / 2
                            width: Math.round(providerStatusMetrics.height * 0.4)
                            height: width
                            radius: width / 2
                            color: providerStatusMessage.tone
                        }

                        FontMetrics {
                            id: providerStatusMetrics

                            font: providerStatusLabel.font
                        }

                        PlainPlasmaLabel {
                            id: providerStatusLabel

                            anchors.left: providerStatusDot.right
                            anchors.leftMargin: Kirigami.Units.smallSpacing * 1.5
                            y: providerStatusMessage.verticalPadding
                            width: Math.max(0, providerStatusMessage.width - providerStatusMessage.chromeWidth)
                            text: applet.presentedProviderData ? applet.presentedProviderData.status : ""
                            font: Kirigami.Theme.smallFont
                            wrapMode: Text.Wrap
                        }
                    }

                    Components.PlainInlineMessage {
                        id: providerErrorMessage
                        objectName: "providerErrorMessage"

                        visible: applet.presentedProviderData
                            && applet.presentedProviderData.error
                            && applet.presentedProviderData.error.length > 0
                        plainText: applet.usageErrorText(fullRoot.providerErrorRaw)
                            + (globalErrorMessage.visible ? "" : "\n\n" + applet.usageRecoveryHint(fullRoot.providerErrorRaw))
                        type: applet.usageErrorKind(fullRoot.providerErrorRaw).length > 0
                            ? Kirigami.MessageType.Warning : Kirigami.MessageType.Error
                        actions: globalErrorMessage.visible ? [] : [retryUsageAction, usageSettingsAction]
                        Layout.fillWidth: true
                    }

                    PlainPlaceholderMessage {
                        id: providerPlaceholderMessage

                        visible: plainText.length > 0
                        plainText: applet.providerPlaceholderText(applet.presentedProviderData, providerCostSection.visible)
                        icon.name: "view-statistics-symbolic"
                        type: Kirigami.PlaceholderMessage.Type.Informational
                        Layout.fillWidth: true
                        Layout.preferredHeight: Kirigami.Units.gridUnit * 8
                    }

                    Repeater {
                        id: providerUsageRowsRepeater

                        model: applet.popupUsageRows(applet.presentedProviderData)

                        delegate: providerUsageDelegate
                    }

                    ColumnLayout {
                        id: hiddenUsageRowsSection
                        objectName: "hiddenUsageRowsSection"

                        readonly property var hiddenRows: applet.hiddenPopupUsageRows(applet.presentedProviderData)

                        visible: hiddenRows.length > 0
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        Components.DisclosureButton {
                            id: hiddenUsageRowsToggle
                            objectName: "hiddenUsageRowsToggle"

                            readonly property string providerID: applet.presentedProviderData
                                ? applet.presentedProviderData.provider : ""

                            plainText: i18n("Hidden usage rows")
                            onClicked: expanded = !expanded
                            onProviderIDChanged: expanded = false
                            onVisibleChanged: {
                                if (!visible) {
                                    expanded = false
                                }
                            }
                        }

                        Repeater {
                            id: hiddenUsageRowsRepeater

                            model: hiddenUsageRowsToggle.expanded ? hiddenUsageRowsSection.hiddenRows : []

                            delegate: RowLayout {
                                required property int index
                                required property var modelData
                                readonly property alias visibilityAction: restoreUsageRowButton
                                Layout.fillWidth: true

                                PlainPlasmaLabel {
                                    text: modelData.label
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }

                                Components.PlainButton {
                                    id: restoreUsageRowButton
                                    objectName: "restorePopupUsageRowButton"
                                    flat: true
                                    plainText: i18n("Restore")
                                    icon.name: "view-visible"
                                    Accessible.name: i18n("Restore %1", modelData.label)
                                    onClicked: fullRoot.restoreHiddenUsageRow(index, modelData, visualFocus)
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        id: subscriptionDatesSection
                        objectName: "subscriptionDatesSection"

                        readonly property var dates: applet.presentedProviderData
                            ? (applet.presentedProviderData.subscriptionDates || []) : []

                        visible: dates.length > 0
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        Kirigami.Separator {
                            Layout.fillWidth: true
                            opacity: applet.secondaryTextOpacity
                        }

                        Repeater {
                            model: subscriptionDatesSection.dates

                            delegate: PlainPlasmaLabel {
                                required property var modelData
                                objectName: "subscriptionDateLabel"
                                text: applet.subscriptionDateText(modelData)
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                            }
                        }
                    }

                    ColumnLayout {
                        id: creditsSection
                        objectName: "creditsSection"

                        readonly property var creditLimit: applet.presentedProviderData
                            ? applet.presentedProviderData.codexCreditLimit
                            : null
                        readonly property var creditLimitRow: applet.codexCreditLimitUsageRow(
                            creditsSection.creditLimit)

                        visible: applet.showPopupCredits && applet.presentedProviderData
                            && (applet.presentedProviderData.credits !== null
                                || creditsSection.creditLimit !== null
                                || applet.presentedProviderData.resetCredits !== null)
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        Kirigami.Separator {
                            Layout.fillWidth: true
                            opacity: applet.secondaryTextOpacity
                        }

                        PlainHeading {
                            text: i18n("Credits")
                            level: 4
                            type: Kirigami.Heading.Type.Primary
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        Repeater {
                            model: creditsSection.creditLimitRow ? [creditsSection.creditLimitRow] : []

                            delegate: providerUsageDelegate
                        }

                        RowLayout {
                            visible: applet.presentedProviderData
                                && applet.presentedProviderData.credits !== null
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing

                            PlainPlasmaLabel {
                                text: i18n("Remaining: %1", applet.presentedProviderData ? applet.formatNumber(applet.presentedProviderData.credits) : "")
                                font.features: { "tnum": 1 }
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                        }

                        // Reset credits share the Credits separator instead of taking
                        // their own: one heading plus a labeled row reads as a
                        // single group rather than a ladder of thin sections.
                        RowLayout {
                            id: resetCreditsSection
                            objectName: "resetCreditsSection"

                            readonly property var resetCredits: applet.presentedProviderData ? applet.presentedProviderData.resetCredits : null

                            visible: applet.showPopupCredits && resetCreditsSection.resetCredits ? true : false
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing

                            PlainPlasmaLabel {
                                text: resetCreditsSection.resetCredits ? resetCreditsSection.resetCredits.title : ""
                                opacity: applet.secondaryTextOpacity
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            PlainPlasmaLabel {
                                text: resetCreditsSection.resetCredits ? resetCreditsSection.resetCredits.line : ""
                                font.features: { "tnum": 1 }
                                opacity: applet.valueTextOpacity
                                horizontalAlignment: Text.AlignRight
                                elide: Text.ElideRight
                            }
                        }
                    }

                    ColumnLayout {
                        id: providerCostSection
                        objectName: "providerCostSection"

                        readonly property var providerCost: !applet.privacyMode && applet.presentedProviderData
                            ? applet.presentedProviderData.providerCost : null
                        readonly property color accent: applet.providerReadableColor(applet.presentedProviderData ? applet.presentedProviderData.provider : "")

                        visible: applet.showPopupProviderDetails && providerCostSection.providerCost ? true : false
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        Kirigami.Separator {
                            Layout.fillWidth: true
                            opacity: applet.secondaryTextOpacity
                        }

                        PlainHeading {
                            text: providerCostSection.providerCost ? providerCostSection.providerCost.title : ""
                            level: 4
                            type: Kirigami.Heading.Type.Primary
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            visible: providerCostSection.providerCost && providerCostSection.providerCost.percentUsed >= 0 ? true : false
                            Layout.fillWidth: true
                            Layout.preferredHeight: applet.meterTrackHeight
                            radius: height / 2
                            color: applet.withAlpha(Kirigami.Theme.textColor, 0.1)
                            clip: true

                            Rectangle {
                                width: providerCostSection.providerCost && providerCostSection.providerCost.percentUsed > 0
                                    ? Math.max(parent.height, parent.width * providerCostSection.providerCost.percentUsed / 100)
                                    : 0
                                height: parent.height
                                radius: parent.radius
                                color: providerCostSection.accent

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Kirigami.Units.longDuration
                                    }
                                }

                                Behavior on width {
                                    NumberAnimation {
                                        duration: Kirigami.Units.longDuration
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing

                            PlainPlasmaLabel {
                                text: providerCostSection.providerCost ? providerCostSection.providerCost.spendLine : ""
                                font.features: { "tnum": 1 }
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            PlainPlasmaLabel {
                                visible: providerCostSection.providerCost && providerCostSection.providerCost.percentLine.length > 0 ? true : false
                                text: providerCostSection.providerCost ? providerCostSection.providerCost.percentLine : ""
                                font.features: { "tnum": 1 }
                                opacity: applet.secondaryTextOpacity
                                horizontalAlignment: Text.AlignRight
                                elide: Text.ElideRight
                            }
                        }

                        PlainPlasmaLabel {
                            visible: providerCostSection.providerCost && providerCostSection.providerCost.personalSpendLine.length > 0 ? true : false
                            text: providerCostSection.providerCost ? providerCostSection.providerCost.personalSpendLine : ""
                            font.features: { "tnum": 1 }
                            opacity: applet.secondaryTextOpacity
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                    }

                    ColumnLayout {
                        id: providerDetailsSection
                        objectName: "providerDetailsSection"

                        readonly property var details: applet.popupDetailSections(applet.presentedProviderData)
                        readonly property var hiddenDetails: applet.hiddenPopupDetailSections(applet.presentedProviderData)

                        visible: applet.showPopupProviderDetails && (details.length > 0 || hiddenDetails.length > 0)
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        Kirigami.Separator {
                            Layout.fillWidth: true
                            opacity: applet.secondaryTextOpacity
                        }

                        Repeater {
                            id: providerDetailsRepeater

                            model: providerDetailsSection.details

                            delegate: Components.ProviderDetailSection {
                                required property int index
                                applet: fullRoot.applet
                                providerData: applet.presentedProviderData
                                onHideRequested: fullRoot.hideDetailSection(index, sectionData, visibilityAction.visualFocus)
                            }
                        }

                        Components.DisclosureButton {
                            id: hiddenSectionsToggle
                            objectName: "hiddenDetailSectionsToggle"

                            // Each provider's list starts collapsed, and once
                            // the last section is restored the next hidden one
                            // must not reappear already expanded.
                            readonly property string providerID: applet.presentedProviderData
                                ? applet.presentedProviderData.provider : ""

                            visible: providerDetailsSection.hiddenDetails.length > 0
                            plainText: i18n("Hidden detail sections")
                            onClicked: expanded = !expanded
                            onProviderIDChanged: expanded = false
                            onVisibleChanged: {
                                if (!visible) {
                                    expanded = false
                                }
                            }
                        }

                        Repeater {
                            id: hiddenDetailSectionsRepeater

                            model: hiddenSectionsToggle.expanded ? providerDetailsSection.hiddenDetails : []

                            delegate: RowLayout {
                                required property int index
                                required property var modelData
                                readonly property alias visibilityAction: restoreDetailSectionButton
                                Layout.fillWidth: true

                                PlainPlasmaLabel {
                                    text: modelData.title
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }

                                Components.PlainButton {
                                    id: restoreDetailSectionButton
                                    objectName: "restoreDetailSectionButton"
                                    flat: true
                                    plainText: i18n("Restore")
                                    icon.name: "view-visible"
                                    Accessible.name: i18n("Restore %1", modelData.title)
                                    onClicked: fullRoot.restoreHiddenDetailSection(index, modelData, visualFocus)
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        id: usageDashboardSection
                        objectName: "usageDashboardSection"

                        readonly property var dashboard: applet.presentedProviderData ? applet.presentedProviderData.usageDashboard : null
                        readonly property var kpis: dashboard ? dashboard.kpis : []
                        readonly property var rows: dashboard ? dashboard.rows : []

                        visible: applet.showPopupProviderDetails && (kpis.length > 0 || rows.length > 0)
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        Kirigami.Separator {
                            Layout.fillWidth: true
                            opacity: applet.secondaryTextOpacity
                        }

                        PlainHeading {
                            text: i18n("Usage dashboard")
                            level: 4
                            type: Kirigami.Heading.Type.Primary
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        GridLayout {
                            visible: usageDashboardSection.kpis.length > 0
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: Kirigami.Units.largeSpacing
                            rowSpacing: Kirigami.Units.smallSpacing / 2

                            Repeater {
                                model: usageDashboardSection.kpis

                                delegate: ColumnLayout {
                                    required property var modelData

                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    spacing: Kirigami.Units.smallSpacing / 2

                                    PlainPlasmaLabel {
                                        id: dashboardKpiLabel

                                        text: modelData.label
                                        opacity: applet.secondaryTextOpacity
                                        font: Kirigami.Theme.smallFont
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight

                                        HoverHandler { id: dashboardKpiLabelHover }

                                        PlainToolTip {
                                            visible: dashboardKpiLabel.truncated && dashboardKpiLabelHover.hovered
                                            plainText: dashboardKpiLabel.text
                                        }
                                    }

                                    PlainPlasmaLabel {
                                        id: dashboardKpiValue

                                        text: modelData.value
                                        font.weight: Font.DemiBold
                                        font.features: { "tnum": 1 }
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight

                                        HoverHandler { id: dashboardKpiValueHover }

                                        PlainToolTip {
                                            visible: dashboardKpiValue.truncated && dashboardKpiValueHover.hovered
                                            plainText: dashboardKpiValue.text
                                        }
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            visible: usageDashboardSection.rows.length > 0
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing / 2

                            Repeater {
                                model: usageDashboardSection.rows

                                delegate: Item {
                                    required property var modelData
                                    required property int index

                                    Layout.fillWidth: true
                                    implicitHeight: Math.max(dashboardRowLabel.implicitHeight,
                                        dashboardRowValue.implicitHeight)

                                    PlainPlasmaLabel {
                                        id: dashboardRowLabel
                                        text: modelData.label
                                        opacity: applet.secondaryTextOpacity
                                        anchors.left: parent.left
                                        width: Math.max(0, parent.width - dashboardRowValue.width
                                            - Kirigami.Units.smallSpacing)
                                        elide: Text.ElideRight
                                    }

                                    PlainPlasmaLabel {
                                        id: dashboardRowValue
                                        objectName: "usageDashboardValue" + index
                                        text: modelData.value
                                        font.features: { "tnum": 1 }
                                        opacity: applet.valueTextOpacity
                                        anchors.right: parent.right
                                        width: Math.min(implicitWidth, parent.width / 2)
                                        horizontalAlignment: Text.AlignRight
                                        elide: Text.ElideRight

                                        HoverHandler {
                                            id: dashboardValueHover
                                        }

                                        PlainToolTip {
                                            visible: dashboardRowValue.truncated && dashboardValueHover.hovered
                                            plainText: dashboardRowValue.text
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Components.ProviderCostSection {
                        applet: fullRoot.applet
                        providerData: applet.presentedProviderData
                        accountSelectionKey: applet.accountKey(applet.selectedProviderData)
                        accountSelectionLabel: applet.accountLabel(applet.selectedProviderData)
                        presentationVisible: fullRoot.visible && !applet.globalViewSelected
                    }

                    // Fixed-provider widgets have no global Usage & Spend tab.
                    Components.AnalysisAssistant {
                        applet: fullRoot.applet
                        visible: applet.aiInsightsEnabled && !applet.globalNavigationAvailable
                    }

                    ColumnLayout {
                        id: providerActionsSection
                        visible: applet.presentedProviderData !== null
                        Layout.fillWidth: true
                        spacing: 0

                        function collapseForSelection() {
                            var window = providerActionsSection.Window.window
                            var focused = window ? window.activeFocusItem : null
                            var control = focused as Templates.Control
                            var ancestor = focused
                            while (ancestor && ancestor !== providerActionsSection) {
                                ancestor = ancestor.parent
                            }
                            if (ancestor && control && control.visualFocus) {
                                // The account change resets scroll, so focus a control outside the scroll view.
                                providerHeader.refreshControl.focusControl.forceActiveFocus(Qt.TabFocusReason)
                            } else if (ancestor && focused !== providerActionsToggle) {
                                providerActionsToggle.forceActiveFocus(Qt.OtherFocusReason)
                            }
                            providerActionsToggle.expanded = false
                        }

                        Kirigami.Separator {
                            Layout.fillWidth: true
                            opacity: applet.secondaryTextOpacity
                        }

                        Components.DisclosureButton {
                            id: providerActionsToggle
                            objectName: "providerActionsToggle"
                            Layout.topMargin: Kirigami.Units.smallSpacing
                            plainText: i18n("Provider actions")
                            onClicked: expanded = !expanded
                        }

                        Repeater {
                            id: providerActionRows

                            readonly property var rows: applet.presentedProviderData ? applet.actionRows(applet.selectedProviderData) : []
                            model: rows.map(function(row) { return row.action })

                            delegate: ColumnLayout {
                                id: providerActionRow

                                required property int index
                                required property var modelData
                                modelData: providerActionRows.rows[index]
                                    || ({title: "", icon: "", action: "", enabled: false})
                                readonly property bool statusExpanded: modelData.expandable === true
                                    && applet.statusComponentsExpanded(applet.selectedProviderData)

                                Layout.fillWidth: true
                                visible: providerActionsToggle.expanded
                                spacing: 0

                                Kirigami.Separator {
                                    id: providerActionGroupSeparator

                                    visible: modelData.separatorBefore === true
                                    Layout.fillWidth: true
                                    opacity: applet.secondaryTextOpacity
                                    Layout.topMargin: Kirigami.Units.smallSpacing / 2
                                    Layout.bottomMargin: Kirigami.Units.smallSpacing / 2
                                }

                                Controls.ItemDelegate {
                                    id: providerActionButton
                                    objectName: "providerActionButton"

                                    Layout.fillWidth: true
                                    // Keep expanding native highlights inside the scroll clip.
                                    Layout.leftMargin: Kirigami.Units.smallSpacing
                                    Layout.rightMargin: Kirigami.Units.smallSpacing
                                    leftPadding: modelData.expandable === true && mirrored
                                        ? Kirigami.Units.largeSpacing : Kirigami.Units.smallSpacing
                                    rightPadding: modelData.expandable === true && !mirrored
                                        ? Kirigami.Units.largeSpacing : Kirigami.Units.smallSpacing
                                    text: modelData.title
                                    icon.name: modelData.icon
                                    enabled: modelData.enabled
                                    onClicked: applet.performAction(modelData)

                                    Accessible.checkable: modelData.expandable === true
                                    Accessible.checked: providerActionRow.statusExpanded

                                    Components.PlainToolTip {
                                        objectName: "providerActionToolTip"
                                        parent: providerActionButton
                                        visible: providerActionButton.visible && actionTitle.truncated
                                            && (providerActionButton.hovered || providerActionButton.visualFocus)
                                        plainText: providerActionButton.text
                                    }

                                    contentItem: RowLayout {
                                        LayoutMirroring.enabled: providerActionButton.mirrored
                                        spacing: providerActionButton.spacing
                                        property alias truncated: actionTitle.truncated

                                        Kirigami.Icon {
                                            source: providerActionButton.icon.name
                                            Layout.preferredWidth: providerActionButton.icon.width
                                            Layout.preferredHeight: providerActionButton.icon.height
                                            selected: providerActionButton.highlighted || providerActionButton.down
                                        }

                                        Components.PlainPlasmaLabel {
                                            id: actionTitle

                                            Layout.fillWidth: true
                                            text: providerActionButton.text
                                            font: providerActionButton.font
                                            elide: Text.ElideRight
                                            color: providerActionButton.highlighted || providerActionButton.down
                                                ? Kirigami.Theme.highlightedTextColor
                                                : (providerActionButton.enabled ? Kirigami.Theme.textColor
                                                    : Kirigami.Theme.disabledTextColor)
                                        }

                                        Kirigami.Icon {
                                            visible: modelData.expandable === true
                                            Layout.preferredWidth: Kirigami.Units.iconSizes.small
                                            Layout.preferredHeight: Kirigami.Units.iconSizes.small
                                            selected: providerActionButton.highlighted || providerActionButton.down
                                            source: providerActionRow.statusExpanded ? "arrow-down"
                                                : (providerActionButton.mirrored ? "arrow-left" : "arrow-right")
                                        }
                                    }
                                }

                                Components.StatusComponentsList {
                                    visible: providerActionRow.statusExpanded
                                    Layout.fillWidth: true
                                    applet: fullRoot.applet
                                    statusState: applet.statusComponents
                                    expandedGroups: applet.statusComponentGroups
                                    onGroupToggled: function(name) { applet.toggleStatusComponentGroup(name) }
                                    onOpenRequested: applet.performAction("status-page")
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

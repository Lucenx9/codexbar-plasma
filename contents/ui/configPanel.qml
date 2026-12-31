import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "components" as Components
import "controllers" as Controllers
import "PanelDisplay.js" as PanelDisplay
import "PanelElements.js" as PanelElements
import "PanelProviders.js" as PanelProviders
import "PanelRules.js" as PanelRules
import "ProviderOrder.js" as ProviderOrder
import "QuotaThresholds.js" as QuotaThresholds
import "SafeText.mjs" as SafeText

KCM.SimpleKCM {
    id: page

    readonly property Controls.ScrollView scrollView: contentItem as Controls.ScrollView

    // Reserve the themed scrollbar width even when initial overflow disappears.
    Binding {
        target: page.scrollView
        property: page.mirrored ? "leftPadding" : "rightPadding"
        value: page.scrollView.Controls.ScrollBar.vertical.implicitWidth
    }

    property string cfg_menuBarDisplayMode: "percent"
    property string cfg_menuBarDisplayModeDefault: "percent"
    property alias cfg_showProviderInPanel: showProviderCheck.checked
    property bool cfg_showProviderInPanelDefault: false
    property string cfg_panelStyle: "standard"
    property string cfg_panelStyleDefault: "standard"
    property string cfg_panelMeterShape: "capsules"
    property string cfg_panelMeterShapeDefault: "capsules"
    property alias cfg_showPercentInPanel: showPercentCheck.checked
    property bool cfg_showPercentInPanelDefault: false
    property alias cfg_showAutoQuotaLabel: showAutoQuotaLabelCheck.checked
    property bool cfg_showAutoQuotaLabelDefault: false
    property alias cfg_showMultiProviderInPanel: showMultiProviderCheck.checked
    property bool cfg_showMultiProviderInPanelDefault: true
    property string cfg_panelElementOrder: "identity,status,text,meters"
    property string cfg_panelElementOrderDefault: "identity,status,text,meters"
    property string cfg_panelQuotaLane: "auto"
    property string cfg_panelQuotaLaneDefault: "auto"
    property string cfg_panelVisibilityRules: "{}"
    property string cfg_panelVisibilityRulesDefault: "{}"
    property string cfg_panelProviderIDs: ""
    property string cfg_panelProviderIDsDefault: ""
    property alias cfg_autoSelectProvider: autoSelectProviderCheck.checked
    property bool cfg_autoSelectProviderDefault: false
    property alias cfg_showCreditsInPanel: showCreditsCheck.checked
    property bool cfg_showCreditsInPanelDefault: false
    property alias cfg_showSpendInPanel: showSpendCheck.checked
    property bool cfg_showSpendInPanelDefault: false
    readonly property var panelVisibilityRules: PanelRules.normalizedRules(cfg_panelVisibilityRules)
    readonly property var presentationConfig: Plasmoid.configuration || ({})
    readonly property bool usageBarsShowUsed: presentationConfig.usageBarsShowUsed !== false

    // The panel provider selection needs the enabled roster, but this page
    // stays process-free: the shared controller loads it only while the
    // selection is expanded, reading the command path at runtime instead of
    // claiming the Diagnostics-owned command-path key.
    readonly property var orderedPanelProviderRoster: ProviderOrder.orderedItems(
        panelProviderRosterController.enabledProviderRoster,
        presentationConfig.providerOrder || "")
    readonly property var orderedPanelProviderIDs: orderedPanelProviderRoster.map(function(item) {
        return ProviderOrder.itemProviderID(item)
    })
    readonly property var resolvedPanelProviderIDs: PanelProviders.selectionActive(cfg_panelProviderIDs)
        ? PanelProviders.configuredProviderIDs(cfg_panelProviderIDs)
        : orderedPanelProviderIDs.slice(0, PanelProviders.automaticMeterLimit)
    readonly property alias panelProviderRosterLoading: panelProviderRosterController.providerRosterLoading
    readonly property alias panelProviderRosterError: panelProviderRosterController.providerRosterError

    Controllers.ProviderRosterController {
        id: panelProviderRosterController
        objectName: "panelProviderRosterController"

        commandPath: (page.presentationConfig.commandPath || "codexbar").trim()
        active: page.providersExpanded
    }

    property bool providersExpanded: false
    readonly property string providersSummary: {
        if (!PanelProviders.selectionActive(cfg_panelProviderIDs)) {
            return i18n("All enabled providers")
        }
        var count = resolvedPanelProviderIDs.length
        return count === 0 ? i18n("No providers selected")
            : i18np("%1 provider selected", "%1 providers selected", count)
    }

    property bool additionalExpanded: false
    readonly property string additionalSummary: {
        var parts = []
        if (cfg_showProviderInPanel) parts.push(i18n("Provider name"))
        if (cfg_showPercentInPanel) parts.push(displayModeCombo.currentText)
        if (cfg_showCreditsInPanel) parts.push(i18n("Credits"))
        if (cfg_showSpendInPanel) parts.push(i18n("Spend budget"))
        return parts.length > 0 ? parts.join(" · ") : i18n("Additional panel text is hidden")
    }

    property bool advancedExpanded: false
    readonly property string advancedSummary: {
        var parts = []
        if (PanelDisplay.safeLane(cfg_panelQuotaLane) !== "auto") {
            parts.push(i18n("Quota: %1", panelQuotaCombo.currentText))
        }
        if (PanelElements.normalizedOrder(cfg_panelElementOrder).join(",") !== PanelElements.defaultOrder.join(",")) {
            parts.push(i18n("Custom element order"))
        }
        var ruleCount = (panelVisibilityRules.text.condition !== "always" ? 1 : 0)
            + (panelVisibilityRules.meters.condition !== "always" ? 1 : 0)
        if (ruleCount > 0) {
            parts.push(i18np("%1 visibility rule", "%1 visibility rules", ruleCount))
        }
        if (cfg_autoSelectProvider) {
            parts.push(i18n("Highest-usage provider selected automatically"))
        }
        return parts.length > 0 ? parts.join(" · ")
            : i18n("Automatic quotas, default order, no conditions")
    }

    function displayModeIndex(value) {
        for (var i = 0; i < displayModeCombo.model.length; i++) {
            if (displayModeCombo.model[i].value === value) {
                return i
            }
        }
        return 0
    }

    function quotaLaneIndex(value) {
        var lane = PanelDisplay.safeLane(value)
        for (var i = 0; i < panelQuotaCombo.model.length; i++) {
            if (panelQuotaCombo.model[i].value === lane) {
                return i
            }
        }
        return 0
    }

    function panelElementTitle(elementID) {
        switch (elementID) {
        case "identity":
            return i18n("Provider icon")
        case "status":
            return i18n("Service status")
        case "text":
            return i18n("Usage text")
        case "meters":
            return i18n("Provider meters")
        default:
            return ""
        }
    }

    function setPanelVisibilityRule(elementID, patch) {
        cfg_panelVisibilityRules = PanelRules.updatedRules(cfg_panelVisibilityRules, elementID, patch)
    }

    function panelProviderSelected(providerID) {
        return resolvedPanelProviderIDs.indexOf(ProviderOrder.normalizedProviderID(providerID)) !== -1
    }

    function togglePanelProvider(providerID, checked) {
        cfg_panelProviderIDs = PanelProviders.selectionText(PanelProviders.toggledSelection(
            orderedPanelProviderIDs, resolvedPanelProviderIDs, providerID, checked))
    }

    function bindPanelMeterShapeRadios() {
        capsuleShapeButton.checked = Qt.binding(function() { return page.cfg_panelMeterShape !== "rings" })
        ringShapeButton.checked = Qt.binding(function() { return page.cfg_panelMeterShape === "rings" })
    }

    function bindPanelStyleRadios() {
        standardStyleButton.checked = Qt.binding(function() { return page.cfg_panelStyle !== "minimal" })
        minimalStyleButton.checked = Qt.binding(function() { return page.cfg_panelStyle === "minimal" })
    }

    function applyMinimalPanelPreset() {
        cfg_panelStyle = "minimal"
        cfg_showProviderInPanel = false
        cfg_showPercentInPanel = false
        cfg_showCreditsInPanel = false
        cfg_showSpendInPanel = false
        cfg_showMultiProviderInPanel = true
    }

    function revealFocusedOrderButton(upButton, downButton) {
        var button = upButton && upButton.activeFocus ? upButton
            : (downButton && downButton.activeFocus ? downButton : null)
        if (!button) {
            return
        }
        var position = page.flickable.contentItem.mapFromItem(button, 0, 0)
        page.ensureVisible(button, position.x - button.x, position.y - button.y)
    }

    function restoreOrderFocus(repeater, key, delta) {
        for (var i = 0; i < repeater.count; i++) {
            var row = repeater.itemAt(i)
            if (row && row.orderKey === key) {
                var button = delta < 0 ? row.upButton : row.downButton
                if (!button.enabled) {
                    button = delta < 0 ? row.downButton : row.upButton
                }
                button.forceActiveFocus(Qt.TabFocusReason)
                revealFocusedOrderButton(row.upButton, row.downButton)
                return
            }
        }
    }

    function movePanelElement(index, delta, keyboardFocus) {
        var key = PanelElements.normalizedOrder(cfg_panelElementOrder)[index]
        cfg_panelElementOrder = PanelElements.movedOrder(
            cfg_panelElementOrder,
            index,
            delta).join(",")
        if (keyboardFocus) {
            Qt.callLater(restoreOrderFocus, panelOrderRepeater, key, delta)
        }
    }

    onCfg_menuBarDisplayModeChanged: {
        var nextIndex = displayModeIndex(cfg_menuBarDisplayMode)
        if (displayModeCombo.currentIndex !== nextIndex) {
            displayModeCombo.currentIndex = nextIndex
        }
    }

    onCfg_panelQuotaLaneChanged: {
        var nextIndex = quotaLaneIndex(cfg_panelQuotaLane)
        if (panelQuotaCombo.currentIndex !== nextIndex) {
            panelQuotaCombo.currentIndex = nextIndex
        }
    }

    header: Item {
        implicitHeight: panelPreview.implicitHeight + Kirigami.Units.smallSpacing * 2

        Components.PanelSettingsPreview {
            id: panelPreview
            objectName: "panelSettingsPreview"
            anchors.top: parent.top
            anchors.topMargin: Kirigami.Units.smallSpacing
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(0, Math.min(parent.width - Kirigami.Units.largeSpacing * 2,
                Kirigami.Units.gridUnit * 24))
            configPage: page
            usageBarsShowUsed: page.usageBarsShowUsed
            resetTimesShowAbsolute: page.presentationConfig.resetTimesShowAbsolute === true
            showQuotaWarningMarkers: page.presentationConfig.showQuotaWarningMarkers !== false
            quotaWarningPercent: QuotaThresholds.warningPercent(page.presentationConfig.quotaWarningPercent)
            quotaCriticalPercent: QuotaThresholds.criticalPercent(quotaWarningPercent, page.presentationConfig.quotaCriticalPercent)
            providerOrder: page.presentationConfig.providerOrder || ""
        }
    }

    Kirigami.FormLayout {
        Kirigami.Separator {
            Kirigami.FormData.label: i18n("Appearance")
            Kirigami.FormData.isSection: true
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Meter shape:")
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            Controls.ButtonGroup {
                buttons: [capsuleShapeButton, ringShapeButton]
            }
            Controls.RadioButton {
                id: capsuleShapeButton
                objectName: "panelCapsuleShape"
                text: i18n("Capsules")
                checked: page.cfg_panelMeterShape !== "rings"
                onClicked: {
                    page.cfg_panelMeterShape = "capsules"
                    page.bindPanelMeterShapeRadios()
                }
                Keys.onRightPressed: {
                    page.cfg_panelMeterShape = "rings"
                    ringShapeButton.forceActiveFocus(Qt.TabFocusReason)
                }
                Keys.onDownPressed: {
                    page.cfg_panelMeterShape = "rings"
                    ringShapeButton.forceActiveFocus(Qt.TabFocusReason)
                }
            }
            Controls.RadioButton {
                id: ringShapeButton
                objectName: "panelRingShape"
                text: i18n("Rings")
                checked: page.cfg_panelMeterShape === "rings"
                onClicked: {
                    page.cfg_panelMeterShape = "rings"
                    page.bindPanelMeterShapeRadios()
                }
                Keys.onLeftPressed: {
                    page.cfg_panelMeterShape = "capsules"
                    capsuleShapeButton.forceActiveFocus(Qt.TabFocusReason)
                }
                Keys.onUpPressed: {
                    page.cfg_panelMeterShape = "capsules"
                    capsuleShapeButton.forceActiveFocus(Qt.TabFocusReason)
                }
            }
        }

        Components.PlainControlsLabel {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            text: i18n("Automatic quotas use an outer primary ring and an inner secondary ring. An explicit quota uses one ring.")
            visible: page.cfg_panelMeterShape === "rings"
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.WordWrap
        }

        Controls.ButtonGroup {
            buttons: [standardStyleButton, minimalStyleButton]
        }

        GridLayout {
            Kirigami.FormData.label: i18n("Panel style:")
            Kirigami.FormData.labelAlignment: Qt.AlignTop
            Layout.fillWidth: true
            Layout.preferredWidth: Kirigami.Units.gridUnit * 24
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            columns: width >= Kirigami.Units.gridUnit * 20 ? 2 : 1
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: Kirigami.Units.smallSpacing

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Controls.RadioButton {
                    id: standardStyleButton
                    objectName: "panelStandardStyle"
                    text: i18n("Provider colors")
                    checked: page.cfg_panelStyle !== "minimal"
                    Accessible.description: i18n("Colored provider icons")
                    onClicked: {
                        page.cfg_panelStyle = "standard"
                        page.bindPanelStyleRadios()
                    }
                    Keys.onRightPressed: {
                        page.cfg_panelStyle = "minimal"
                        minimalStyleButton.forceActiveFocus(Qt.TabFocusReason)
                    }
                    Keys.onDownPressed: {
                        page.cfg_panelStyle = "minimal"
                        minimalStyleButton.forceActiveFocus(Qt.TabFocusReason)
                    }
                }
                Components.PlainControlsLabel {
                    Layout.fillWidth: true
                    Layout.leftMargin: standardStyleButton.indicator.width + standardStyleButton.spacing
                    text: i18n("Colored provider icons")
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                    wrapMode: Text.WordWrap
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Controls.RadioButton {
                    id: minimalStyleButton
                    objectName: "panelMinimalStyle"
                    text: i18n("Monochrome")
                    checked: page.cfg_panelStyle === "minimal"
                    Accessible.description: i18n("Monochrome provider icons")
                    onClicked: {
                        page.cfg_panelStyle = "minimal"
                        page.bindPanelStyleRadios()
                    }
                    Keys.onLeftPressed: {
                        page.cfg_panelStyle = "standard"
                        standardStyleButton.forceActiveFocus(Qt.TabFocusReason)
                    }
                    Keys.onUpPressed: {
                        page.cfg_panelStyle = "standard"
                        standardStyleButton.forceActiveFocus(Qt.TabFocusReason)
                    }
                }
                Components.PlainControlsLabel {
                    Layout.fillWidth: true
                    Layout.leftMargin: minimalStyleButton.indicator.width + minimalStyleButton.spacing
                    text: i18n("Monochrome provider icons")
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                    wrapMode: Text.WordWrap
                }
            }
        }

        Components.PlainControlsLabel {
            Layout.fillWidth: true
            Layout.preferredWidth: Kirigami.Units.gridUnit * 24
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            text: i18n("Quota indicators keep their warning colors in both styles.")
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.WordWrap
        }

        // FormLayout ignores margins on its direct children, so this column
        // carries the gap that detaches the preset from the panel-style note.
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: Kirigami.Units.gridUnit * 24
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            spacing: Kirigami.Units.smallSpacing

            Components.PlainButton {
                objectName: "minimalPanelPresetButton"
                Layout.topMargin: Kirigami.Units.largeSpacing
                icon.name: "color-management"
                enabled: page.cfg_panelStyle !== "minimal" || page.cfg_showProviderInPanel
                    || page.cfg_showPercentInPanel || page.cfg_showCreditsInPanel || page.cfg_showSpendInPanel
                    || !page.cfg_showMultiProviderInPanel
                plainText: i18n("Show only icons and meters")
                Accessible.description: minimalPresetDescription.text
                onClicked: page.applyMinimalPanelPreset()
            }

            Components.PlainControlsLabel {
                id: minimalPresetDescription
                Layout.fillWidth: true
                Layout.preferredWidth: Kirigami.Units.gridUnit * 24
                Layout.maximumWidth: Kirigami.Units.gridUnit * 24
                text: i18n("Switches to monochrome, enables provider meters, and hides names, usage text, credits, and spend budgets.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
                wrapMode: Text.WordWrap
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.label: i18n("Contents")
            Kirigami.FormData.isSection: true
        }

        Controls.CheckBox {
            id: showMultiProviderCheck
            implicitWidth: 0
            Layout.fillWidth: true
            text: i18n("Provider meters")
        }

        Components.DisclosureButton {
            alignWithForm: true
            objectName: "panelAdditionalButton"
            plainText: i18n("Additional information")
            expanded: page.additionalExpanded
            onClicked: page.additionalExpanded = !page.additionalExpanded
            Accessible.description: page.additionalExpanded
                ? i18n("Collapse options. %1", page.additionalSummary)
                : i18n("Expand options. %1", page.additionalSummary)
        }

        Components.PlainControlsLabel {
            Layout.fillWidth: true
            Layout.preferredWidth: Kirigami.Units.gridUnit * 24
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            text: page.additionalSummary
            leftPadding: page.mirrored ? 0 : Kirigami.Units.iconSizes.small + Kirigami.Units.largeSpacing
            rightPadding: page.mirrored ? Kirigami.Units.iconSizes.small + Kirigami.Units.largeSpacing : 0
            visible: !page.additionalExpanded
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.WordWrap
        }

        Kirigami.FormLayout {
            objectName: "panelAdditionalOptions"
            wideMode: false
            Layout.fillWidth: true
            Layout.maximumWidth: page.additionalExpanded ? Infinity : 0
            visible: page.additionalExpanded

            Components.PlainControlsLabel {
                Layout.fillWidth: true
                Layout.preferredWidth: Kirigami.Units.gridUnit * 24
                Layout.maximumWidth: Kirigami.Units.gridUnit * 24
                text: i18n("For the selected provider, in horizontal panels.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
                wrapMode: Text.WordWrap
            }

            Controls.CheckBox {
                id: showProviderCheck
                implicitWidth: 0
                Layout.fillWidth: true
                text: i18n("Provider name")
            }

            Controls.CheckBox {
                id: showPercentCheck
                objectName: "panelUsageTextCheck"
                implicitWidth: 0
                Layout.fillWidth: true
                text: i18n("Usage text")
            }

            Controls.ComboBox {
                id: displayModeCombo
                objectName: "panelTextMode"
                visible: showPercentCheck.checked
                Kirigami.FormData.label: i18n("Text format:")
                Accessible.name: displayModeCombo.Kirigami.FormData.label + " " + displayModeCombo.displayText
                textRole: "text"
                valueRole: "value"
                model: [
                    {
                        text: page.usageBarsShowUsed
                            ? i18n("Percent used")
                            : i18n("Percent left"),
                        value: PanelDisplay.percentMode,
                        description: ""
                    },
                    {
                        text: i18n("Pace"), value: PanelDisplay.paceMode,
                        description: i18n("Shows the expected used or left percentage at this point in the window.")
                    },
                    {
                        text: i18n("Usage and pace"), value: PanelDisplay.bothMode,
                        description: i18n("Shows current usage alongside the expected used or left percentage.")
                    },
                    {
                        text: i18n("Reset time"), value: PanelDisplay.resetTimeMode,
                        description: i18n("Appears when the provider supplies a reset time.")
                    },
                    {
                        text: i18n("Run-out forecast"), value: PanelDisplay.runOutMode,
                        description: i18n("Appears only when the quota is forecast to run out before reset.")
                    }
                ]
                enabled: showPercentCheck.checked
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                onModelChanged: currentIndex = page.displayModeIndex(page.cfg_menuBarDisplayMode)
                Component.onCompleted: currentIndex = page.displayModeIndex(page.cfg_menuBarDisplayMode)
                onActivated: page.cfg_menuBarDisplayMode = currentValue
            }

            Components.PlainControlsLabel {
                id: displayModeDescription

                Layout.fillWidth: true
                Layout.preferredWidth: Kirigami.Units.gridUnit * 24
                Layout.maximumWidth: Kirigami.Units.gridUnit * 24
                text: displayModeCombo.currentIndex >= 0
                    ? displayModeCombo.model[displayModeCombo.currentIndex].description : ""
                visible: showPercentCheck.checked && text.length > 0
                font: Kirigami.Theme.smallFont
                opacity: 0.7
                wrapMode: Text.WordWrap
            }

            Controls.CheckBox {
                id: showAutoQuotaLabelCheck
                objectName: "panelAutoQuotaLabelCheck"
                implicitWidth: 0
                Layout.fillWidth: true
                text: i18n("Name the quota chosen by Automatic")
                visible: showPercentCheck.checked
                    && PanelDisplay.safeLane(page.cfg_panelQuotaLane) === "auto"
            }

            Controls.CheckBox {
                id: showCreditsCheck
                implicitWidth: 0
                Layout.fillWidth: true
                text: i18n("Credits")
            }

            Controls.CheckBox {
                id: showSpendCheck
                objectName: "panelSpendCheck"
                implicitWidth: 0
                Layout.fillWidth: true
                text: i18n("Spend budget")
            }

            Components.PlainControlsLabel {
                visible: showSpendCheck.checked
                Layout.fillWidth: true
                Layout.preferredWidth: Kirigami.Units.gridUnit * 24
                Layout.maximumWidth: Kirigami.Units.gridUnit * 24
                text: i18n("Appears only with a monetary budget. Prepaid balances are excluded.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
                wrapMode: Text.WordWrap
            }


        }

        Components.DisclosureButton {
            alignWithForm: true
            objectName: "panelProvidersButton"
            plainText: i18n("Panel providers")
            expanded: page.providersExpanded
            onClicked: page.providersExpanded = !page.providersExpanded
            Accessible.description: page.providersExpanded
                ? i18n("Collapse options. %1", page.providersSummary)
                : i18n("Expand options. %1", page.providersSummary)
        }

        Components.PlainControlsLabel {
            objectName: "panelProvidersSummary"
            Layout.fillWidth: true
            Layout.preferredWidth: Kirigami.Units.gridUnit * 24
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            text: page.providersSummary
            leftPadding: page.mirrored ? 0 : Kirigami.Units.iconSizes.small + Kirigami.Units.largeSpacing
            rightPadding: page.mirrored ? Kirigami.Units.iconSizes.small + Kirigami.Units.largeSpacing : 0
            visible: !page.providersExpanded
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.WordWrap
        }

        Kirigami.FormLayout {
            objectName: "panelProviderSelection"
            wideMode: false
            Layout.fillWidth: true
            Layout.maximumWidth: page.providersExpanded ? Infinity : 0
            visible: page.providersExpanded

            Components.PlainControlsLabel {
                Layout.fillWidth: true
                Layout.preferredWidth: Kirigami.Units.gridUnit * 24
                Layout.maximumWidth: Kirigami.Units.gridUnit * 24
                text: i18n("The panel keeps your selection and shows the meters that fit. The popup lists all enabled providers.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
                wrapMode: Text.WordWrap
            }

            Components.PlainControlsLabel {
                Layout.fillWidth: true
                visible: page.panelProviderRosterLoading
                text: i18n("Loading providers…")
                opacity: 0.7
            }

            Components.PlainControlsLabel {
                Layout.fillWidth: true
                visible: !page.panelProviderRosterLoading
                    && page.orderedPanelProviderRoster.length === 0
                    && page.panelProviderRosterError.length === 0
                text: i18n("No enabled providers available.")
                opacity: 0.7
                wrapMode: Text.WordWrap
            }

            Components.PlainInlineMessage {
                Layout.fillWidth: true
                type: Kirigami.MessageType.Error
                plainText: page.panelProviderRosterError
                visible: page.panelProviderRosterError.length > 0
            }

            Repeater {
                model: page.orderedPanelProviderRoster

                delegate: Controls.CheckBox {
                    implicitWidth: 0
                    Layout.fillWidth: true
                    required property var modelData

                    readonly property bool selected: page.panelProviderSelected(modelData.provider)

                    text: SafeText.plainTextAsRichText(modelData.displayName)
                    Kirigami.MnemonicData.label: SafeText.plainTextAsMnemonicRichText(modelData.displayName)
                    Accessible.name: modelData.displayName
                    checked: selected
                    enabled: ProviderOrder.storableProviderID(modelData.provider).length > 0
                        && (selected || page.resolvedPanelProviderIDs.length < ProviderOrder.maximumProviderItems)
                    onClicked: {
                        page.togglePanelProvider(modelData.provider, checked)
                        // Clicking severs the binding on `checked`; restore it so
                        // the box reflects the actual selection, including the
                        // preview of the automatic first providers.
                        checked = Qt.binding(function() { return selected })
                    }
                }
            }

            Controls.Button {
                text: i18n("Use all enabled providers automatically")
                enabled: PanelProviders.selectionActive(page.cfg_panelProviderIDs)
                onClicked: page.cfg_panelProviderIDs = ""
            }
        }

        Components.DisclosureButton {
            id: advancedButton
            alignWithForm: true
            objectName: "panelAdvancedButton"
            plainText: i18n("Quota, order and visibility")
            expanded: page.advancedExpanded
            onClicked: page.advancedExpanded = !page.advancedExpanded
            Accessible.description: page.advancedExpanded
                ? i18n("Collapse options. %1", page.advancedSummary)
                : i18n("Expand options. %1", page.advancedSummary)
        }

        Components.PlainControlsLabel {
            objectName: "panelAdvancedSummary"
            Layout.fillWidth: true
            Layout.preferredWidth: Kirigami.Units.gridUnit * 24
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            visible: !page.advancedExpanded
            text: page.advancedSummary
            leftPadding: page.mirrored ? 0 : Kirigami.Units.iconSizes.small + Kirigami.Units.largeSpacing
            rightPadding: page.mirrored ? Kirigami.Units.iconSizes.small + Kirigami.Units.largeSpacing : 0
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.WordWrap
        }

        Kirigami.FormLayout {
            objectName: "panelAdvancedOptions"
            wideMode: false
            Layout.fillWidth: true
            // FormLayout includes hidden children's implicit widths in its hints.
            Layout.maximumWidth: page.advancedExpanded ? Infinity : 0
            visible: page.advancedExpanded

            Controls.ComboBox {
                id: panelQuotaCombo
                objectName: "panelQuotaCombo"
                Kirigami.FormData.label: i18n("Panel quota:")
                Accessible.name: panelQuotaCombo.Kirigami.FormData.label + " " + panelQuotaCombo.displayText
                textRole: "text"
                valueRole: "value"
                model: [
                    {text: i18n("Automatic"), value: "auto"},
                    {text: i18n("Primary"), value: "primary"},
                    {text: i18n("Secondary"), value: "secondary"},
                    {text: i18n("Tertiary"), value: "tertiary"}
                ]
                currentIndex: page.quotaLaneIndex(page.cfg_panelQuotaLane)
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                enabled: showProviderCheck.checked || showPercentCheck.checked
                    || showCreditsCheck.checked || showSpendCheck.checked || showMultiProviderCheck.checked
                onActivated: function(index) { page.cfg_panelQuotaLane = valueAt(index) }
            }

            Components.PlainControlsLabel {
                Layout.fillWidth: true
                Layout.preferredWidth: Kirigami.Units.gridUnit * 24
                Layout.maximumWidth: Kirigami.Units.gridUnit * 24
                text: i18n("Automatic shows the primary and secondary quotas. Select a specific quota to show only that one. Missing quotas stay hidden.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
                wrapMode: Text.WordWrap
            }

            Item {
                Kirigami.FormData.label: i18n("Element order:")
                Kirigami.FormData.labelAlignment: Qt.AlignTop
                Layout.fillWidth: true
                Layout.preferredWidth: Kirigami.Units.gridUnit * 24
                Layout.maximumWidth: Kirigami.Units.gridUnit * 24
                // Keep FormLayout from querying a rebuilding Repeater layout's
                // attached size hints during Qt's layout polish.
                implicitWidth: panelOrderLayout.implicitWidth
                implicitHeight: panelOrderLayout.implicitHeight

                ColumnLayout {
                    id: panelOrderLayout
                    objectName: "panelOrderLayout"
                    width: parent.width
                    spacing: Kirigami.Units.smallSpacing / 2

                    Repeater {
                        id: panelOrderRepeater

                        model: PanelElements.normalizedOrder(page.cfg_panelElementOrder)

                        delegate: RowLayout {
                            required property var modelData
                            required property int index
                            readonly property string orderKey: modelData
                            readonly property Item upButton: panelMoveUp
                            readonly property Item downButton: panelMoveDown
                            onYChanged: page.revealFocusedOrderButton(upButton, downButton)

                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing

                            Components.PlainControlsLabel {
                                text: i18n("%1.", index + 1)
                                Layout.minimumWidth: Math.max(implicitWidth, Kirigami.Units.iconSizes.small)
                                opacity: 0.7
                            }

                            Components.PlainControlsLabel {
                                text: page.panelElementTitle(modelData)
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            Controls.ToolButton {
                                id: panelMoveUp

                                icon.name: "go-up"
                                enabled: index > 0
                                Accessible.name: i18n("Move %1 up", page.panelElementTitle(modelData))

                                Components.PlainToolTip {
                                    parent: panelMoveUp
                                    plainText: panelMoveUp.Accessible.name
                                    visible: panelMoveUp.hovered || panelMoveUp.visualFocus
                                    delay: Kirigami.Units.toolTipDelay
                                }

                                onClicked: page.movePanelElement(index, -1, visualFocus)
                            }

                            Controls.ToolButton {
                                id: panelMoveDown

                                icon.name: "go-down"
                                enabled: index < PanelElements.defaultOrder.length - 1
                                Accessible.name: i18n("Move %1 down", page.panelElementTitle(modelData))

                                Components.PlainToolTip {
                                    parent: panelMoveDown
                                    plainText: panelMoveDown.Accessible.name
                                    visible: panelMoveDown.hovered || panelMoveDown.visualFocus
                                    delay: Kirigami.Units.toolTipDelay
                                }

                                onClicked: page.movePanelElement(index, 1, visualFocus)
                            }
                        }
                    }
                }
            }

            Components.PlainControlsLabel {
                Layout.fillWidth: true
                Layout.preferredWidth: Kirigami.Units.gridUnit * 24
                Layout.maximumWidth: Kirigami.Units.gridUnit * 24
                text: i18n("The default order groups text with its provider's meters. Custom orders place them separately.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
                wrapMode: Text.WordWrap
            }

            Kirigami.Separator {
                Kirigami.FormData.label: i18n("Panel visibility")
                Kirigami.FormData.isSection: true
            }

            Components.PanelRuleEditor {
                configPage: page
                elementID: "text"
                Kirigami.FormData.label: i18n("Show panel text:")
                Layout.fillWidth: true
                Layout.preferredWidth: Kirigami.Units.gridUnit * 24
                Layout.maximumWidth: Kirigami.Units.gridUnit * 24
                enabled: showProviderCheck.checked || showPercentCheck.checked
                    || showCreditsCheck.checked || showSpendCheck.checked
            }

            Components.PanelRuleEditor {
                configPage: page
                elementID: "meters"
                Kirigami.FormData.label: i18n("Show each meter:")
                Layout.fillWidth: true
                Layout.preferredWidth: Kirigami.Units.gridUnit * 24
                Layout.maximumWidth: Kirigami.Units.gridUnit * 24
                enabled: showMultiProviderCheck.checked
            }

            Components.PlainControlsLabel {
                Layout.fillWidth: true
                Layout.preferredWidth: Kirigami.Units.gridUnit * 24
                Layout.maximumWidth: Kirigami.Units.gridUnit * 24
                text: i18n("A provider’s meters appear if any displayed quota meets the condition. The text condition also applies to the provider name, credits, and spend budget. Missing data cannot satisfy a condition.")
                font: Kirigami.Theme.smallFont
                opacity: 0.7
                wrapMode: Text.WordWrap
            }

            Controls.CheckBox {
                id: autoSelectProviderCheck
                implicitWidth: 0
                Layout.fillWidth: true
                text: i18n("Auto-select highest-usage provider")
            }
        }
    }
}

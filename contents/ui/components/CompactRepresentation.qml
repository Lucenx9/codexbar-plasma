import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../PanelElements.js" as PanelElements
import "../PanelProviders.js" as PanelProviders
import "../PanelTextFit.js" as PanelTextFit
import "../ThemeContrast.js" as ThemeContrast
import "../ProviderNormalizer.mjs" as Normalizer

Item {
    id: compactRoot

    required property var applet
    property bool animationsEnabled: true
    property bool interactive: true
    property bool fitPanelMeters: false

    readonly property bool verticalPanel: applet.verticalFormFactor
    readonly property bool ringMeters: applet.panelMeterShape === "rings"
    readonly property int ringDiameter: Math.max(16, Math.min(48, (verticalPanel ? width : height) - 2))
    readonly property int ringMarkerWidth: Math.ceil(Math.max(
        ringMarkerMetrics.advanceWidth("?"), ringMarkerMetrics.advanceWidth("~")))
    readonly property int ringMarkerHeight: Math.ceil(ringMarkerMetrics.height)
    readonly property bool minimalStyle: applet.minimalPanel === true
    readonly property var meterCandidates: applet.compactProviders()
    readonly property int visibleMeterCount: fitPanelMeters
        ? meterCountWithinExtent(verticalPanel ? height : width) : meterCandidates.length
    readonly property var meterProviders: fitPanelMeters
        ? meterCandidates.slice(0, visibleMeterCount) : meterCandidates
    readonly property bool hasProviderMeters: visibleMeterCount > 0
    readonly property var incidentProvider: applet.providerPresentation(applet.primaryIncidentProvider())
    readonly property int incidentMeterIndex: incidentProvider ? meterCandidates.findIndex(function(provider) {
        return provider.provider === incidentProvider.provider
            && provider.hasIncident === true && provider.statusKnown !== false
    }) : -1
    // The incident dot must sit on the incident provider's own icon. The
    // standalone status element stays only when no rendered meter, and no
    // vertical identity icon, can carry the badge.
    readonly property bool incidentProviderHasMeterBadge: incidentMeterIndex >= 0 && incidentMeterIndex < visibleMeterCount
    // Panel text competes with the meter row for a bounded width. Rather than
    // eliding one composed string into a fragment, the renderer measures every
    // composition PanelTextFit offers and shows the widest one that fits. The
    // full composition stays in fullText for tooltips and accessible names.
    readonly property var textCompositions: PanelTextFit.texts(
        PanelTextFit.compositions(applet.compactTextSegments()))
    readonly property var textCompositionWidths: [
        Math.ceil(firstCompositionMeasurer.implicitWidth),
        Math.ceil(secondCompositionMeasurer.implicitWidth),
        Math.ceil(thirdCompositionMeasurer.implicitWidth),
        Math.ceil(fourthCompositionMeasurer.implicitWidth),
        Math.ceil(fifthCompositionMeasurer.implicitWidth),
        Math.ceil(sixthCompositionMeasurer.implicitWidth)
    ].slice(0, textCompositions.length)
    readonly property string fullText: textCompositions.length > 0 ? textCompositions[0] : ""
    // What the row spends before any text, so the budget offers the label every
    // pixel the panel actually has. A flat allowance either surrenders segments
    // that would have fitted or overruns the maximum and clips the row.
    // Both slots are computed from the meter row alone: deriving them from the
    // rendered text would feed the chosen composition back into its own budget.
    readonly property int statusSlotExtent: Math.ceil(Kirigami.Units.smallSpacing * 1.5) + Kirigami.Units.smallSpacing
    readonly property int statusSlotWidth: statusElementVisible ? statusSlotExtent : 0
    readonly property int meterRowWidth: meterGroupExtent(visibleMeterCount, meterWidth)
    // A superset of showPrimaryIdentity: reserving the icon slot while it turns
    // out hidden costs the label a few pixels, never a clipped row.
    readonly property bool standaloneIdentityVisible: !hasProviderMeters
        || (!verticalPanel && (meterProviders.length > 1 || !selectedProviderHasMeter))
    readonly property int textSlotOffset: (fitPanelMeters ? panelPadding : Kirigami.Units.smallSpacing * 2)
        + statusSlotWidth + meterRowWidth
    readonly property int textWidthLimit: fitPanelMeters ? Math.floor(width) : maximumCompactWidth
    // Inline text sits inside the selected meter, one meter spacing after its
    // capsules, so that gap always exists. The standalone element stands in its
    // own layout cell and pays a gap per neighbour it actually has: the layout
    // skips hidden elements, so hiding the meters removes that gap with them.
    readonly property int inlineTextBudget: Math.max(0,
        textWidthLimit - textSlotOffset - meterSpacing)
    readonly property int standaloneTextBudget: Math.max(0,
        textWidthLimit - textSlotOffset
            - (hasProviderMeters ? Kirigami.Units.smallSpacing : 0)
            - (standaloneIdentityVisible
                ? meterIconSize + Kirigami.Units.smallSpacing : 0))
    readonly property int inlineTextIndex: PanelTextFit.fittedIndex(textCompositionWidths, inlineTextBudget)
    readonly property int textCompositionIndex: inlinePrimaryText
        ? inlineTextIndex
        : PanelTextFit.fittedIndex(textCompositionWidths, standaloneTextBudget)
    // The chosen index and the arrays it indexes are separate bindings, so a
    // configuration change can re-evaluate one before the other and leave the
    // index pointing past a list that has already shrunk. Read through these
    // instead of indexing directly: an intermediate frame must fall back to no
    // text, never assign undefined to the rendered width.
    readonly property string primaryText: compositionText(textCompositionIndex)
    readonly property int primaryTextWidth: compositionWidth(textCompositionIndex)
    readonly property int standaloneTextWidth: fitPanelMeters
        ? Math.min(Math.max(Kirigami.Units.gridUnit * 2, primaryTextWidth), standaloneTextBudget)
        : Math.max(Kirigami.Units.gridUnit * 2, primaryTextWidth)
    readonly property bool showStandaloneText: !verticalPanel && primaryText.length > 0
        && !inlinePrimaryText && standaloneTextWidth > 0
    readonly property var selectedProvider: applet.providerPresentation(applet.selectedCompactProvider())
    readonly property bool selectedProviderHasMeter: selectedProvider !== null && selectedProvider !== undefined
        && meterProviders.some(function(provider) { return provider.provider === selectedProvider.provider })
    // Without rendered meters in a vertical panel the identity icon is the only
    // anchor, so it carries the badge only when the primary incident belongs to
    // the selected provider. Any other incident keeps the standalone status
    // element available so the outage never loses its marker.
    readonly property bool identityCarriesIncidentBadge: verticalPanel
        && !hasProviderMeters
        && incidentProvider !== null
        && selectedProvider !== null && selectedProvider !== undefined
        && incidentProvider.provider === selectedProvider.provider
    readonly property bool statusElementVisible: (!verticalPanel || hasProviderMeters
            || !identityCarriesIncidentBadge)
        && incidentProvider !== null
        && incidentProvider.hasIncident
        && !incidentProviderHasMeterBadge
    // Independent text still needs its identity when several meters are shown.
    readonly property bool groupPrimaryText: applet.panelElementOrder().join(",") === PanelElements.defaultOrder.join(",")
    readonly property bool inlinePrimaryText: !verticalPanel && fullText.length > 0
        && inlineTextWidth > 0
        && groupPrimaryText
        && selectedProviderHasMeter
    readonly property bool showPrimaryIdentity: !hasProviderMeters
        || (showStandaloneText
            && (meterProviders.length > 1 || !selectedProviderHasMeter))
    readonly property int compactExtent: Kirigami.Units.iconSizes.smallMedium
        + Kirigami.Units.smallSpacing * 2
    readonly property int meterContentHeight: Math.max(0,
        (verticalPanel ? width : height) - Kirigami.Units.smallSpacing * 2)
    // Use the same icon cell with and without quotas. Narrow vertical panels
    // stack identity above the meters instead of crushing the quota scale.
    readonly property int meterIconSize: Math.min(Kirigami.Units.iconSizes.medium,
        Math.max(Kirigami.Units.iconSizes.small,
            meterContentHeight < Kirigami.Units.iconSizes.smallMedium
                ? Kirigami.Units.iconSizes.small
                : (meterContentHeight < Kirigami.Units.iconSizes.medium
                    ? Kirigami.Units.iconSizes.smallMedium : Kirigami.Units.iconSizes.medium)))
    readonly property int meterSpacing: ringMeters
        ? Math.max(1, Math.round(Kirigami.Units.smallSpacing / 2)) : Kirigami.Units.smallSpacing
    readonly property int providerSpacing: ringMeters ? meterSpacing : Kirigami.Units.smallSpacing * 2
    readonly property int quotaSpacing: Math.max(2, Math.round(meterIconSize / 10))
    readonly property real mutedMeterChromaReduction: 0.75
    readonly property int meterBarHeight: Math.max(3, Math.round(meterIconSize / 5))
    readonly property int meterBarWidth: verticalPanel
        ? Math.max(8, Math.min(meterContentHeight, meterIconSize + meterSpacing))
        : Math.max(Kirigami.Units.iconSizes.smallMedium, meterIconSize) + meterSpacing
    readonly property int meterWidth: ringMeters
        ? ringDiameter + (verticalPanel ? 0 : meterSpacing + ringMarkerWidth) : verticalPanel
        ? Math.max(meterIconSize, meterBarWidth)
        : meterIconSize + meterSpacing * 2 + meterBarWidth
    readonly property int meterHeight: ringMeters
        ? ringDiameter + (verticalPanel ? meterSpacing + ringMarkerHeight : 0) : meterIconSize + meterSpacing * 3
        + meterBarHeight * 2 + quotaSpacing
    readonly property int metersExtent: meterGroupExtent(visibleMeterCount, meterHeight)
    readonly property int maximumCompactWidth: Kirigami.Units.gridUnit * 20
        + Math.min(meterCandidates.length, PanelProviders.automaticMeterLimit)
            * Math.max(0, meterIconSize - Kirigami.Units.iconSizes.smallMedium) * 2
    readonly property int panelPadding: ringMeters ? 2 : Kirigami.Units.smallSpacing * 2
    readonly property int minimumAdaptiveExtent: compactExtent + panelPadding
        + (incidentProvider && incidentProvider.hasIncident ? statusSlotExtent : 0)
    readonly property int inlineTextWidth: Math.min(compositionWidth(inlineTextIndex),
        inlineTextBudget)
    readonly property int desiredWidth: verticalPanel
        ? Kirigami.Units.iconSizes.small + Kirigami.Units.iconSizes.smallMedium + meterSpacing * 4
        : fitPanelMeters ? preferredPanelExtent()
        : Math.min(maximumCompactWidth, Math.max(ringMeters ? compactExtent : Kirigami.Units.gridUnit * 4.8,
            compactRow.implicitWidth + Kirigami.Units.smallSpacing * 2))
    readonly property int desiredHeight: verticalPanel
        ? (fitPanelMeters ? preferredPanelExtent() : Math.ceil(compactRow.implicitHeight + Kirigami.Units.smallSpacing * 2))
        : compactExtent

    Layout.minimumWidth: verticalPanel
        ? (meterCandidates.length > 0 ? Kirigami.Units.iconSizes.small * 2 : compactExtent)
        : fitPanelMeters ? minimumAdaptiveExtent : desiredWidth
    Layout.preferredWidth: desiredWidth
    Layout.maximumWidth: verticalPanel ? Infinity : desiredWidth
    Layout.fillWidth: verticalPanel
    Layout.minimumHeight: verticalPanel ? (fitPanelMeters ? minimumAdaptiveExtent : desiredHeight) : 0
    Layout.preferredHeight: desiredHeight
    Layout.maximumHeight: verticalPanel ? desiredHeight : Infinity

    implicitWidth: desiredWidth
    implicitHeight: desiredHeight
    clip: true

    function meterGroupExtent(count, meterExtent) {
        return count * meterExtent + Math.max(0, count - 1) * providerSpacing
    }

    function needsStatusSlot(count) {
        return incidentProvider && incidentProvider.hasIncident && (incidentMeterIndex < 0 || incidentMeterIndex >= count)
    }

    function meterCountWithinExtent(extent) {
        var pitch = (verticalPanel ? meterHeight : meterWidth) + providerSpacing
        var available = extent - panelPadding + providerSpacing
        var count = Math.min(meterCandidates.length, Math.floor(available / pitch))
        // If the badge's meter is outside the prefix, leave room for the status dot.
        if (needsStatusSlot(count)) {
            count = Math.min(count, Math.floor((available - statusSlotExtent) / pitch))
        }
        return Math.max(0, count)
    }

    function preferredPanelExtent() {
        // The roster and cross-axis thickness determine the preferred length.
        var count = meterCandidates.length
        var extent = panelPadding + meterGroupExtent(count, verticalPanel ? meterHeight : meterWidth)
            + (needsStatusSlot(count) ? statusSlotExtent : 0)
        if (!verticalPanel && fullText.length > 0) {
            const selectedHasMeter = selectedProvider && meterCandidates.some(function(provider) {
                return provider.provider === selectedProvider.provider
            })
            const inlineText = groupPrimaryText && selectedHasMeter
            extent += inlineText ? meterSpacing + compositionWidth(0)
                : Kirigami.Units.smallSpacing + Math.max(Kirigami.Units.gridUnit * 2, compositionWidth(0))
                    + (count > 1 || !selectedHasMeter ? meterIconSize + Kirigami.Units.smallSpacing : 0)
        }
        return Math.max(minimumAdaptiveExtent, extent)
    }

    FontMetrics {
        id: ringMarkerMetrics
        font.family: Kirigami.Theme.smallFont.family
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        font.bold: true
    }

    // Visibility rules can filter a hovered meter out while its provider
    // stays in the roster. Its destroyed MouseArea delivers no reliable
    // hover-exit, so drop the stale hover here instead of letting the tooltip
    // stay narrowed to a meter that is no longer rendered. The empty-string
    // default keeps the settings preview (which has no hover state and never
    // sets one outside interactive mode) a no-op.
    onMeterProvidersChanged: {
        var hovered = String(compactRoot.applet.hoveredPanelProviderID || "")
        if (hovered.length > 0 && !meterProviders.some(function(meter) {
                return meter && meter.provider === hovered
            })) {
            compactRoot.applet.clearHoveredPanelProvider(hovered)
        }
    }

    function compositionText(index) {
        var text = textCompositions[index]
        return typeof text === "string" ? text : ""
    }

    function compositionWidth(index) {
        var width = textCompositionWidths[index]
        return typeof width === "number" && isFinite(width) && width > 0 ? width : 0
    }

    // Plasma hides an open popup when a press deactivates it, before the click
    // arrives. Pointer handlers decide from the state seen at press, like the
    // stock Plasma applets, so a click on the panel closes the popup.
    MouseArea {
        id: compactBackgroundMouse
        property bool wasExpanded: false
        anchors.fill: parent
        enabled: compactRoot.interactive
        cursorShape: Qt.PointingHandCursor
        onPressed: wasExpanded = compactRoot.applet.expanded
        onClicked: compactRoot.applet.expanded = !wasExpanded
    }

    // Measure outside the Loader so its layout-assigned width cannot feed back
    // into the label's preferred width and collapse the compact representation.
    // Every candidate composition gets its own measurer, so choosing one cannot
    // feed its own width back into the choice. There are at most six: the
    // full composition, optional quota name removal, surrendered segments,
    // and compact usage. These are the same
    // label type the panel renders, because shaped label widths and raw font
    // metrics disagree by a fraction of a pixel and a composition measured a
    // pixel short is elided by the renderer that was asked to make it fit.
    PlainPlasmaLabel {
        id: firstCompositionMeasurer

        visible: false
        font.features: { "tnum": 1 }
        text: compactRoot.textCompositions.length > 0 ? compactRoot.textCompositions[0] : ""
    }

    PlainPlasmaLabel {
        id: secondCompositionMeasurer

        visible: false
        font.features: { "tnum": 1 }
        text: compactRoot.textCompositions.length > 1 ? compactRoot.textCompositions[1] : ""
    }

    PlainPlasmaLabel {
        id: thirdCompositionMeasurer

        visible: false
        font.features: { "tnum": 1 }
        text: compactRoot.textCompositions.length > 2 ? compactRoot.textCompositions[2] : ""
    }

    PlainPlasmaLabel {
        id: fourthCompositionMeasurer

        visible: false
        font.features: { "tnum": 1 }
        text: compactRoot.textCompositions.length > 3 ? compactRoot.textCompositions[3] : ""
    }

    PlainPlasmaLabel {
        id: fifthCompositionMeasurer

        visible: false
        font.features: { "tnum": 1 }
        text: compactRoot.textCompositions.length > 4 ? compactRoot.textCompositions[4] : ""
    }

    PlainPlasmaLabel {
        id: sixthCompositionMeasurer

        visible: false
        font.features: { "tnum": 1 }
        text: compactRoot.textCompositions.length > 5 ? compactRoot.textCompositions[5] : ""
    }

    GridLayout {
        id: compactRow

        columns: compactRoot.verticalPanel ? 1 : -1
        rows: compactRoot.verticalPanel ? -1 : 1

        // The applet keeps a minimum panel width, so a short content set (meters
        // without panel text) leaves spare room. Centre the row instead of
        // letting all of it pile up on the right of the content.
        anchors.centerIn: parent
        width: Math.max(0, Math.min(compactRoot.width - compactRoot.panelPadding,
            implicitWidth))
        height: compactRoot.verticalPanel ? implicitHeight
            : Math.max(0, compactRoot.height - (compactRoot.ringMeters ? 2 : Kirigami.Units.smallSpacing * 2))
        rowSpacing: Kirigami.Units.smallSpacing
        columnSpacing: Kirigami.Units.smallSpacing

        Repeater {
            model: compactRoot.applet.panelElementOrder()

            delegate: Loader {
                id: elementLoader

                required property var modelData

                readonly property bool isTextElement: modelData === "text"
                readonly property bool elementVisible: modelData === "identity"
                    ? compactRoot.showPrimaryIdentity
                    : (modelData === "status"
                    ? compactRoot.statusElementVisible
                    : (modelData === "text"
                    ? compactRoot.showStandaloneText
                    : compactRoot.hasProviderMeters))

                sourceComponent: modelData === "identity"
                    ? identityElement
                    : (modelData === "status"
                    ? statusElement
                    : (modelData === "text" ? textElement : metersElement))
                visible: elementVisible
                Layout.fillWidth: isTextElement && elementVisible
                Layout.preferredWidth: !elementVisible
                    ? 0
                    : (modelData === "identity"
                    ? compactRoot.meterIconSize
                    : (modelData === "status"
                    ? Kirigami.Units.smallSpacing * 1.5
                    : (modelData === "meters"
                    ? (compactRoot.verticalPanel ? compactRoot.meterWidth
                        : compactRoot.meterRowWidth
                            + (compactRoot.inlinePrimaryText ? compactRoot.inlineTextWidth + compactRoot.meterSpacing : 0))
                    : compactRoot.standaloneTextWidth)))
                Layout.preferredHeight: compactRoot.verticalPanel
                    ? (modelData === "meters" ? compactRoot.metersExtent
                        : (modelData === "status" ? Kirigami.Units.smallSpacing * 1.5 : compactRoot.compactExtent))
                    : compactRow.height
                Layout.alignment: Qt.AlignVCenter
            }
        }
    }

    Component {
        id: identityElement

        Item {
            id: compactIdentity

            function activate() {
                if (!compactRoot.interactive) {
                    return
                }
                if (compactRoot.selectedProvider) {
                    compactRoot.applet.openProviderFromPanel(compactRoot.selectedProvider.provider)
                } else {
                    compactRoot.applet.expanded = !compactRoot.applet.expanded
                }
            }

            function click(wasExpanded) {
                if (wasExpanded && compactRoot.interactive) {
                    compactRoot.applet.expanded = false
                } else {
                    activate()
                }
            }

            activeFocusOnTab: compactRoot.interactive && visible
            Accessible.role: compactRoot.interactive ? Accessible.Button : Accessible.Graphic
            Accessible.name: compactRoot.selectedProvider
                ? i18n("Open %1", compactRoot.selectedProvider.title) : "CodexBar"
            Accessible.description: visible && compactRoot.selectedProvider && !compactRoot.selectedProviderHasMeter
                ? compactRoot.applet.panelProviderToolTipText(compactRoot.selectedProvider) : ""
            Accessible.ignored: !compactRoot.interactive
            Accessible.onPressAction: activate()

            Keys.onPressed: function(event) {
                switch (event.key) {
                case Qt.Key_Space:
                case Qt.Key_Enter:
                case Qt.Key_Return:
                case Qt.Key_Select:
                    compactIdentity.activate()
                    event.accepted = true
                    break
                }
            }

            MouseArea {
                property bool wasExpanded: false
                anchors.fill: parent
                enabled: compactRoot.interactive
                cursorShape: Qt.PointingHandCursor
                onPressed: wasExpanded = compactRoot.applet.expanded
                onClicked: compactIdentity.click(wasExpanded)
            }

            // Keyboard users get the same focus ring the provider meters draw,
            // so the standalone icon shows when it is the active control.
            Rectangle {
                objectName: "panelIdentityFocusBorder"

                anchors.fill: parent
                visible: compactIdentity.activeFocus && compactRoot.interactive
                radius: Kirigami.Units.smallSpacing
                color: "transparent"
                border.width: 1
                border.color: Kirigami.Theme.focusColor
            }

            readonly property string compactProvider: compactRoot.applet.selectedCompactProvider()
                ? compactRoot.applet.selectedCompactProvider().provider
                : "codex"

            visible: compactRoot.showPrimaryIdentity
            implicitWidth: compactRoot.meterIconSize
            implicitHeight: compactRoot.meterIconSize

            Kirigami.Icon {
                id: compactIdentityIcon
                objectName: "panelIdentityIcon"

                anchors.centerIn: parent
                width: compactRoot.meterIconSize
                height: width
                source: compactRoot.applet.providerIconSource(parent.compactProvider)
                fallback: "view-statistics"
                isMask: compactRoot.minimalStyle || compactRoot.applet.providerIconIsMask(parent.compactProvider)
                color: compactRoot.minimalStyle
                    ? Kirigami.Theme.textColor
                    : ThemeContrast.readableAccentColor(
                        compactRoot.applet.providerReadableColor(parent.compactProvider, Kirigami.Theme.backgroundColor),
                        Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 4.5)

                Rectangle {
                    id: compactVerticalStatusBadge
                    objectName: "panelIdentityBadge"

                    // Without meters this icon is the only anchor, so it may
                    // carry the badge only for its own provider's incident.
                    visible: compactRoot.identityCarriesIncidentBadge
                    anchors.top: parent.top
                    anchors.right: parent.right
                    width: Math.round(compactRoot.meterIconSize / 3)
                    height: width
                    radius: width / 2
                    color: compactRoot.selectedProvider
                        ? compactRoot.applet.statusBadgeColor(compactRoot.selectedProvider.statusSeverity)
                        : "transparent"
                    border.width: 1
                    border.color: Kirigami.Theme.backgroundColor
                }
            }
        }
    }

    Component {
        id: statusElement

        Item {
            id: compactStatusBadge

            visible: compactRoot.statusElementVisible
            implicitWidth: Kirigami.Units.smallSpacing * 1.5
            implicitHeight: implicitWidth

            // The Loader gives this item the full panel row height. Keep the
            // status dot square inside it instead of stretching into a pill.
            Rectangle {
                id: panelStatusDot
                objectName: "panelStatusDot"

                anchors.centerIn: parent
                width: parent.implicitWidth
                height: width
                radius: width / 2
                color: compactRoot.incidentProvider
                    ? compactRoot.applet.statusBadgeColor(compactRoot.incidentProvider.statusSeverity)
                    : "transparent"
                border.width: 1
                border.color: Kirigami.Theme.backgroundColor

                PlainToolTip {
                    visible: compactStatusMouse.containsMouse
                    plainText: compactRoot.incidentProvider
                        ? i18n("%1: %2", compactRoot.incidentProvider.title, compactRoot.incidentProvider.status)
                        : ""
                }
            }

            MouseArea {
                id: compactStatusMouse

                anchors.fill: parent
                enabled: compactRoot.interactive
                hoverEnabled: true
                // A binding avoids Qt rejecting a bare zero enum literal.
                acceptedButtons: (0)
            }
        }
    }

    Component {
        id: textElement

        PlainPlasmaLabel {
            objectName: "panelStandaloneText"
            visible: !compactRoot.verticalPanel && compactRoot.primaryText.length > 0
            text: compactRoot.primaryText
            Accessible.name: compactRoot.fullText
            elide: Text.ElideRight
            font.features: { "tnum": 1 }
            // The loader stretches this label to the full row height, so the
            // default top alignment would sit the text above the centred
            // provider icon beside it.
            verticalAlignment: Text.AlignVCenter
        }
    }

    Component {
        id: metersElement

        GridLayout {
            columns: compactRoot.verticalPanel ? 1 : -1
            rows: compactRoot.verticalPanel ? -1 : 1
            rowSpacing: compactRoot.providerSpacing
            columnSpacing: compactRoot.providerSpacing

            Repeater {
                // Keep focus and pointer presses on the same meter while its readings update.
                model: compactRoot.meterCandidates.map(function(provider) { return provider.provider })

                delegate: Item {
                    id: compactMeter
                    objectName: "panelProviderMeter"

                    required property var modelData
                    required property int index
                    modelData: compactRoot.meterCandidates[index] || ({provider: "", title: ""})
                    visible: index < compactRoot.visibleMeterCount
                    enabled: visible
                    readonly property bool showsPrimaryText: compactRoot.inlinePrimaryText
                        && modelData.provider === compactRoot.selectedProvider.provider
                    readonly property var quotaRows: compactRoot.applet.panelMeterRows(modelData)
                    readonly property color accent: compactRoot.minimalStyle ? Kirigami.Theme.textColor
                        : compactRoot.applet.providerReadableColor(modelData.provider, Kirigami.Theme.backgroundColor)
                    // Capsules carry no text, so a brand hue close to the warning or
                    // critical color would read as an alert. Such capsules use a muted
                    // brand color; the icon keeps the full brand color. Minimal style
                    // keeps capsules in the theme text color, so it is never muted.
                    readonly property real meterChromaShare: Math.max(
                        compactRoot.mutedMeterChromaReduction, ThemeContrast.chromaReduction(accent))
                    readonly property color meterAccent: compactRoot.minimalStyle ? accent
                        : ThemeContrast.distinctAccentColor(accent,
                            [compactRoot.applet.statusBadgeColor("major"), compactRoot.applet.statusBadgeColor("minor")],
                            ThemeContrast.mutedAccentColor(accent, meterChromaShare,
                                Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor))

                    function activate() {
                        if (!compactRoot.interactive || !visible) {
                            return
                        }
                        compactRoot.applet.openProviderFromPanel(compactMeter.modelData.provider)
                    }

                    // The meter of the provider the open popup showed at press
                    // closes it; any other meter switches the popup to its provider.
                    function showsPopup() {
                        return compactRoot.applet.expanded
                            && compactRoot.applet.selectedProviderID === modelData.provider
                    }

                    function click(wasShown) {
                        if (wasShown && compactRoot.interactive && visible) {
                            compactRoot.applet.expanded = false
                        } else {
                            activate()
                        }
                    }

                    Layout.preferredWidth: compactRoot.meterWidth
                        + (showsPrimaryText ? compactRoot.inlineTextWidth + compactRoot.meterSpacing : 0)
                    Layout.preferredHeight: compactRoot.verticalPanel ? compactRoot.meterHeight : compactRow.height
                    activeFocusOnTab: compactRoot.interactive

                    Accessible.role: compactRoot.interactive ? Accessible.Button : Accessible.Graphic
                    Accessible.name: compactRoot.interactive ? i18n("Open %1", modelData.title) : modelData.title
                    Accessible.description: compactRoot.applet.panelProviderToolTipText(modelData)
                        + (showsPrimaryText ? ". " + compactRoot.fullText : "")
                    Accessible.ignored: !compactRoot.interactive
                    Accessible.onPressAction: compactMeter.activate()

                    Keys.onPressed: function(event) {
                        switch (event.key) {
                        case Qt.Key_Space:
                        case Qt.Key_Enter:
                        case Qt.Key_Return:
                        case Qt.Key_Select:
                            compactMeter.activate()
                            event.accepted = true
                            break
                        }
                    }

                    Rectangle {
                        id: providerFeedback
                        objectName: "panelProviderFeedback"
                        // The marker slot stays clickable, but its empty space
                        // must not pull an icon-only ring's feedback off center.
                        readonly property bool followsRing: compactRoot.ringMeters && !compactMeter.showsPrimaryText
                        x: followsRing ? meterContents.x + meterIconCell.x : 0
                        y: followsRing ? meterContents.y + meterIconCell.y : 0
                        width: followsRing ? meterIconCell.width : parent.width
                        height: followsRing ? meterIconCell.height : parent.height
                        radius: Kirigami.Units.smallSpacing
                        color: compactRoot.applet.withAlpha(Kirigami.Theme.textColor,
                            compactMeterMouse.pressed ? 0.14 : (compactMeterMouse.containsMouse ? 0.07 : 0))

                        Behavior on color {
                            enabled: compactRoot.animationsEnabled && !compactMeterMouse.pressed
                            ColorAnimation {
                                duration: Kirigami.Units.shortDuration
                            }
                        }
                    }

                    Rectangle {
                        objectName: "panelProviderFocus"
                        anchors.fill: providerFeedback
                        visible: compactMeter.activeFocus
                        radius: Kirigami.Units.smallSpacing
                        color: "transparent"
                        border.width: 1
                        border.color: Kirigami.Theme.focusColor
                    }

                    GridLayout {
                        id: meterContents
                        anchors.centerIn: parent
                        columns: compactRoot.verticalPanel ? 1 : 4
                        rowSpacing: compactRoot.meterSpacing
                        columnSpacing: compactRoot.meterSpacing

                        Item {
                            id: meterIconCell
                            Layout.alignment: Qt.AlignCenter
                            Layout.preferredWidth: compactRoot.ringMeters ? compactRoot.ringDiameter : compactRoot.meterIconSize
                            Layout.preferredHeight: Layout.preferredWidth

                            PanelQuotaRings {
                                id: quotaRings
                                anchors.fill: parent
                                visible: compactRoot.ringMeters
                                meters: compactRoot.ringMeters ? compactMeter.quotaRows.map(function(row) {
                                    return {
                                        percent: compactRoot.applet.displayPercent(row),
                                        color: compactRoot.applet.quotaMeterColor(row, compactMeter.meterAccent),
                                        warning: compactRoot.applet.quotaSeverity(row).length > 0
                                    }
                                }) : []
                                trackColor: ThemeContrast.readableAccentColor(
                                    ThemeContrast.interpolateColor(Kirigami.Theme.backgroundColor,
                                        Kirigami.Theme.textColor, 0.35),
                                    Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor)
                                animationsEnabled: compactRoot.animationsEnabled
                                opacity: compactMeter.modelData.usageStale === true ? 0.55 : 1
                            }

                            Kirigami.Icon {
                                objectName: "panelProviderIcon"
                                source: compactRoot.applet.providerIconSource(compactMeter.modelData.provider)
                                fallback: "view-statistics"
                                isMask: compactRoot.minimalStyle || compactRoot.applet.providerIconIsMask(compactMeter.modelData.provider)
                                color: ThemeContrast.readableAccentColor(compactMeter.accent,
                                    Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 4.5)
                                anchors.centerIn: parent
                                width: compactRoot.ringMeters && compactMeter.quotaRows.length > 0
                                    ? quotaRings.logoSize : compactRoot.meterIconSize
                                height: width
                            }

                            PlainPlasmaLabel {
                                objectName: "panelConfidenceMarker"
                                visible: text.length > 0
                                x: compactRoot.ringMeters
                                    ? (compactRoot.verticalPanel ? (parent.width - width) / 2
                                        : (LayoutMirroring.enabled ? -width - compactRoot.meterSpacing
                                            : parent.width + compactRoot.meterSpacing)) : parent.width - width
                                y: compactRoot.ringMeters && compactRoot.verticalPanel
                                    ? parent.height + compactRoot.meterSpacing : parent.height - height
                                text: {
                                    var confidence = compactMeter.quotaRows.map(function(row) {
                                        return Normalizer.usageConfidence(row.dataConfidence)
                                    })
                                    return confidence.indexOf("unknown") >= 0 ? "?"
                                        : confidence.indexOf("estimated") >= 0 ? "~" : ""
                                }
                                font: ringMarkerMetrics.font
                                color: Kirigami.Theme.textColor
                                Rectangle {
                                    anchors.fill: parent
                                    z: -1
                                    radius: Kirigami.Units.smallSpacing / 2
                                    color: Kirigami.Theme.backgroundColor
                                }
                            }

                            Rectangle {
                                id: meterIncidentBadge
                                objectName: "panelIncidentBadge"

                                // Refreshes keep the rendered providers, so the
                                // badge must not flicker away with loading.
                                visible: compactMeter.modelData.hasIncident === true
                                    && compactMeter.modelData.statusKnown !== false
                                anchors.top: parent.top
                                anchors.right: parent.right
                                width: Math.max(4, Math.round(compactRoot.meterIconSize / 3))
                                height: width
                                radius: width / 2
                                color: compactRoot.applet.statusBadgeColor(compactMeter.modelData.statusSeverity)
                                border.width: 1
                                border.color: Kirigami.Theme.backgroundColor
                            }
                        }

                        // Reserve the marker slot even for exact readings, so a
                        // confidence update cannot shift neighbouring providers.
                        Item {
                            visible: compactRoot.ringMeters
                            Layout.preferredWidth: compactRoot.verticalPanel
                                ? compactRoot.ringDiameter : compactRoot.ringMarkerWidth
                            Layout.preferredHeight: compactRoot.verticalPanel
                                ? compactRoot.ringMarkerHeight : compactRoot.ringDiameter
                        }

                        ColumnLayout {
                            visible: !compactRoot.ringMeters
                            spacing: compactRoot.quotaSpacing
                            Layout.alignment: Qt.AlignCenter
                            opacity: compactMeter.modelData.usageStale === true ? 0.55 : 1

                            Repeater {
                                model: compactMeter.quotaRows

                                delegate: Rectangle {
                                    id: quotaCapsule
                                    required property var modelData
                                    readonly property real meter: compactRoot.applet.displayPercent(modelData)
                                    readonly property color meterColor: compactRoot.applet.quotaMeterColor(modelData, compactMeter.meterAccent)
                                    readonly property bool warning: compactRoot.applet.quotaSeverity(modelData).length > 0

                                    objectName: "panelMeterTrack"
                                    Layout.preferredWidth: compactRoot.meterBarWidth
                                    Layout.preferredHeight: compactRoot.meterBarHeight
                                    radius: height / 2
                                    // The track remains identifiable at zero, including an
                                    // exhausted quota when displaying the remaining amount.
                                    color: compactRoot.applet.withAlpha(meterColor, warning ? 0.18 : 0.08)
                                    border.width: 1
                                    border.color: warning ? meterColor
                                        : ThemeContrast.readableAccentColor(
                                            ThemeContrast.interpolateColor(Kirigami.Theme.backgroundColor,
                                                Kirigami.Theme.textColor, 0.35),
                                            Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor)
                                    clip: true

                                    Rectangle {
                                        objectName: "panelMeterFill"
                                        // Tiny readings reach one pixel inside the outline, rather than
                                        // a full-height dot that exaggerates their magnitude.
                                        width: quotaCapsule.meter > 0
                                            ? Math.max(parent.border.width + 1, parent.width * Math.min(100, quotaCapsule.meter) / 100)
                                            : 0
                                        height: parent.height
                                        radius: Math.min(height / 2, width / 2)
                                        color: quotaCapsule.meterColor

                                        // Every popup meter grows into a new
                                        // reading; this capsule jumped to it.
                                        // The settings preview renders static
                                        // frames, so it opts out.
                                        Behavior on width {
                                            enabled: compactRoot.animationsEnabled

                                            NumberAnimation {
                                                duration: Kirigami.Units.longDuration
                                                easing.type: Easing.OutCubic
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        PlainPlasmaLabel {
                            objectName: "panelProviderText"
                            visible: compactMeter.showsPrimaryText
                            text: visible ? compactRoot.primaryText : ""
                            // Surrendered segments stay available to assistive
                            // technology even when the panel has no room.
                            Accessible.name: compactRoot.fullText
                            Layout.preferredWidth: compactRoot.inlineTextWidth
                            Layout.maximumWidth: compactRoot.inlineTextWidth
                            Layout.alignment: Qt.AlignVCenter
                            elide: Text.ElideRight
                            font.features: { "tnum": 1 }
                        }
                    }

                    MouseArea {
                        id: compactMeterMouse

                        anchors.fill: parent
                        enabled: compactRoot.interactive
                        z: 1
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        property bool wasShown: false
                        onPressed: wasShown = compactMeter.showsPopup()
                        onClicked: compactMeter.click(wasShown)
                        // The plasmoid tooltip narrows to the hovered meter, so
                        // each panel icon reports only its own provider. Clearing
                        // only the matching id keeps a fast move between two
                        // meters from ending on an empty tooltip.
                        onContainsMouseChanged: {
                            if (!compactRoot.interactive) {
                                return
                            }
                            if (containsMouse) {
                                compactRoot.applet.setHoveredPanelProvider(compactMeter.modelData.provider)
                            } else {
                                compactRoot.applet.clearHoveredPanelProvider(compactMeter.modelData.provider)
                            }
                        }
                    }
                }
            }
        }
    }
}

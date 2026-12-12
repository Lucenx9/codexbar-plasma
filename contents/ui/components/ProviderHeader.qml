import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../ThemeContrast.js" as ThemeContrast

RowLayout {
    id: providerHeaderRow

    required property var applet
    required property var providerData
    readonly property alias refreshControl: providerRefreshButton
    readonly property bool hasAccount: providerData
        && providerData.account && providerData.account.length > 0
    readonly property bool hasPlan: providerData
        && providerData.planText && providerData.planText.length > 0
    readonly property color accent: applet.providerReadableColor(
        providerData ? providerData.provider : "",
        Kirigami.Theme.backgroundColor)

    Layout.fillWidth: true
    Layout.rightMargin: Kirigami.Units.smallSpacing
    spacing: Kirigami.Units.largeSpacing

    Rectangle {
        id: providerIdentitySurface

        Layout.alignment: Qt.AlignTop
        Layout.preferredWidth: Kirigami.Units.iconSizes.medium + Kirigami.Units.smallSpacing * 2
        Layout.preferredHeight: Layout.preferredWidth
        radius: providerHeaderRow.applet.nestedSurfaceRadius
        color: providerHeaderRow.applet.withAlpha(providerHeaderRow.accent, 0.12)
        border.width: 1
        border.color: providerHeaderRow.applet.withAlpha(Kirigami.Theme.textColor, 0.1)

        Kirigami.Icon {
            id: providerHeaderIcon

            anchors.centerIn: parent
            source: providerHeaderRow.providerData
                ? providerHeaderRow.applet.providerIconSource(providerHeaderRow.providerData.provider)
                : "view-statistics-symbolic"
            fallback: "view-statistics"
            isMask: providerHeaderRow.providerData
                ? providerHeaderRow.applet.providerIconIsMask(providerHeaderRow.providerData.provider)
                : true
            color: providerHeaderRow.accent
            width: Kirigami.Units.iconSizes.medium
            height: Kirigami.Units.iconSizes.medium
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        spacing: Kirigami.Units.smallSpacing / 2

        RowLayout {
            id: providerTitleRow

            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlainHeading {
                id: providerTitleLabel

                text: providerHeaderRow.providerData ? providerHeaderRow.providerData.title : ""
                level: 2
                type: Kirigami.Heading.Type.Primary
                Layout.fillWidth: true
                elide: Text.ElideRight

                HoverHandler {
                    id: providerTitleHover
                }

                PlainToolTip {
                    parent: providerTitleLabel
                    visible: providerTitleLabel.truncated && providerTitleHover.hovered
                    plainText: providerTitleLabel.text
                }
            }

            // The popup states the incident in a pill directly below this
            // header, and that text always names the severity, so the badge
            // is only a fallback for an incident that has no pill text.
            Rectangle {
                id: providerStatusBadge

                visible: providerHeaderRow.providerData
                    && providerHeaderRow.providerData.hasIncident
                    && providerHeaderRow.providerData.statusKnown !== false
                    && !(providerHeaderRow.providerData.status
                        && providerHeaderRow.providerData.status.length > 0)
                Layout.preferredWidth: providerStatusBadgeLabel.implicitWidth + Kirigami.Units.smallSpacing * 2
                Layout.preferredHeight: Math.max(Kirigami.Units.gridUnit * 1.25,
                    providerStatusBadgeLabel.implicitHeight + Kirigami.Units.smallSpacing)
                radius: height / 2
                color: providerHeaderRow.providerData
                    ? providerHeaderRow.applet.statusBadgeColor(providerHeaderRow.providerData.statusSeverity)
                    : "transparent"

                PlainPlasmaLabel {
                    id: providerStatusBadgeLabel

                    anchors.centerIn: parent
                    text: providerHeaderRow.providerData
                        ? providerHeaderRow.applet.statusBadgeText(providerHeaderRow.providerData.statusSeverity)
                        : ""
                    color: ThemeContrast.readableTextColor(Kirigami.Theme.textColor, providerStatusBadge.color)
                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                    font.weight: Font.DemiBold
                }
            }

        }

        GridLayout {
            id: providerMetaRow

            // Unelided text widths keep this decision independent of the
            // geometry assigned to either label by the layout.
            readonly property bool stacked: providerHeaderRow.hasAccount && providerHeaderRow.hasPlan
                && Math.ceil(providerAccountLabel.implicitWidth) + Math.ceil(providerPlanLabel.implicitWidth)
                    + Math.ceil(providerMetaSeparator.implicitWidth) + columnSpacing * 3 > width

            visible: providerHeaderRow.hasAccount || providerHeaderRow.hasPlan
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            // Capped labels must not cap the grid after its filler disappears.
            Layout.maximumWidth: Infinity
            columns: stacked ? 1 : 4
            // The dot's own side bearings already separate it, so half the
            // usual gap matches the inline " · " used by other popup metadata.
            columnSpacing: Kirigami.Units.smallSpacing / 2
            rowSpacing: Kirigami.Units.smallSpacing / 2

            PlainPlasmaLabel {
                id: providerAccountLabel

                Layout.alignment: Qt.AlignBaseline
                visible: providerHeaderRow.hasAccount
                text: providerHeaderRow.providerData ? providerHeaderRow.providerData.account : ""
                font: Kirigami.Theme.smallFont
                opacity: providerHeaderRow.applet.secondaryTextOpacity
                elide: Text.ElideMiddle
                // Keep short metadata adjacent; each label gets the available
                // line when the pair would otherwise need to be abbreviated.
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.maximumWidth: Math.ceil(implicitWidth)

                HoverHandler {
                    id: providerAccountHover
                }

                PlainToolTip {
                    parent: providerAccountLabel
                    visible: providerAccountLabel.truncated && providerAccountHover.hovered
                    plainText: providerAccountLabel.text
                }
            }

            PlainPlasmaLabel {
                id: providerMetaSeparator

                Layout.alignment: Qt.AlignBaseline
                visible: providerHeaderRow.hasAccount && providerHeaderRow.hasPlan && !providerMetaRow.stacked
                text: "·"
                font: Kirigami.Theme.smallFont
                opacity: providerHeaderRow.applet.secondaryTextOpacity
                Accessible.ignored: true
            }

            PlainPlasmaLabel {
                id: providerPlanLabel

                Layout.alignment: Qt.AlignBaseline
                visible: providerHeaderRow.hasPlan
                text: providerHeaderRow.providerData ? providerHeaderRow.providerData.planText : ""
                font: Kirigami.Theme.smallFont
                opacity: providerHeaderRow.applet.secondaryTextOpacity
                horizontalAlignment: Text.AlignLeft
                elide: Text.ElideRight
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.maximumWidth: Math.ceil(implicitWidth)

                HoverHandler {
                    id: providerPlanHover
                }

                PlainToolTip {
                    parent: providerPlanLabel
                    visible: providerPlanLabel.truncated && providerPlanHover.hovered
                    plainText: providerPlanLabel.text
                }
            }

            Item {
                visible: !providerMetaRow.stacked
                Layout.fillWidth: true
            }
        }

        PlainPlasmaLabel {
            id: providerUpdatedLabel

            visible: text.length > 0
            text: providerHeaderRow.providerData
                ? providerHeaderRow.applet.providerUsageTimestamp(providerHeaderRow.providerData)
                : providerHeaderRow.applet.lastUpdatedText
            font: Qt.font(Object.assign({}, Kirigami.Theme.smallFont, { features: { "tnum": 1 } }))
            opacity: providerHeaderRow.applet.secondaryTextOpacity
            Layout.fillWidth: true
            elide: Text.ElideRight
            maximumLineCount: 1

            HoverHandler {
                id: providerUpdatedHover
            }

            PlainToolTip {
                parent: providerUpdatedLabel
                visible: providerUpdatedLabel.truncated && providerUpdatedHover.hovered
                plainText: providerUpdatedLabel.text
            }
        }
    }

    RefreshButton {
        id: providerRefreshButton

        Layout.alignment: Qt.AlignTop
        busy: providerHeaderRow.applet.loading
        label: i18n("Refresh")
        onRequested: providerHeaderRow.applet.refreshNow(true)
    }
}

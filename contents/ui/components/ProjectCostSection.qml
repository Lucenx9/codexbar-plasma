import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../CostPresentation.mjs" as CostPresentation
import "../CostAmounts.mjs" as CostAmounts
import "../AnalysisAmounts.mjs" as AnalysisAmounts

ColumnLayout {
    id: section
    objectName: "projectCostSection"

    required property var applet
    required property var providerCosts
    readonly property var projectData: CostPresentation.projectRows(providerCosts, applet.costHistoryShowsTokens)
    readonly property bool hasContent: projectData.rows.length > 0 || projectData.truncated

    visible: hasContent
    Layout.fillWidth: true
    spacing: Kirigami.Units.smallSpacing

    function valueText(row) {
        if (!CostAmounts.hasMetricValue(row, applet.costHistoryShowsTokens)) {
            return applet.costHistoryShowsTokens ? i18n("Tokens unavailable") : i18n("Cost unavailable");
        }
        return applet.costHistoryShowsTokens ? applet.usageCountText(row.tokens, "tokens") : applet.qualifiedCostValue(AnalysisAmounts.amountText(applet.costNumberFormat, row.cost, row.currency), row.valueMode);
    }

    PlainPlasmaLabel {
        text: i18n("Projects")
        font.weight: Font.DemiBold
        Layout.fillWidth: true
        elide: Text.ElideRight
    }

    PlainPlasmaLabel {
        text: section.applet.costHistoryShowsTokens ? i18n("Local token usage for the selected range.") : i18n("The CodexBar CLI reports costs for this range. Estimated costs can differ from actual charges.")
        opacity: section.applet.secondaryTextOpacity
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }

    Repeater {
        model: section.projectData.rows

        delegate: ColumnLayout {
            required property var modelData

            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing / 2

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing

                PlainPlasmaLabel {
                    text: modelData.label
                    Layout.fillWidth: true
                    // Preferred sizes express the ratio without depending on layout geometry.
                    Layout.preferredWidth: 55
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignTop
                    wrapMode: Text.Wrap
                }

                PlainPlasmaLabel {
                    text: section.valueText(modelData)
                    font.features: { "tnum": 1 }
                    opacity: section.applet.valueTextOpacity
                    Layout.fillWidth: true
                    Layout.preferredWidth: 45
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignTop
                    horizontalAlignment: Text.AlignRight
                    wrapMode: Text.Wrap
                }
            }

            PlainPlasmaLabel {
                text: section.applet.providerDisplayTitle(modelData.provider)
                opacity: section.applet.secondaryTextOpacity
                font: Kirigami.Theme.smallFont
                Layout.fillWidth: true
                wrapMode: Text.Wrap
            }
        }
    }

    PlainPlasmaLabel {
        visible: section.projectData.truncated
        text: i18n("This list omits some projects. Provider totals cover the full range in the reported data.")
        opacity: section.applet.secondaryTextOpacity
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
}

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "." as Components
import "../CostPresentation.mjs" as CostPresentation
import "../CostAmounts.mjs" as CostAmounts
import "../AnalysisAmounts.mjs" as AnalysisAmounts
import "../CostChart.mjs" as CostChart
import "../CostTrust.mjs" as CostTrust
import "../QuotaWindowCost.js" as QuotaWindowCost
import "../SubscriptionDates.mjs" as SubscriptionDates

ColumnLayout {
    id: tokenCostSection
    objectName: "providerLocalCostSection"

    required property var applet
    required property var providerData
    property string accountSelectionKey: applet.accountKey(providerData)
    property string accountSelectionLabel: applet.accountLabel(providerData)
    property bool presentationVisible: false
    property bool detailsExpanded: false
    property var daySelectionMemo: ({ points: [], index: -1 })
    readonly property bool costHistoryShowsTokens: applet.costHistoryShowsTokens
    // Pins belong to the shown account: the addressing identity and the raw
    // account label both participate, so a reselect under either spelling
    // clears them. The label is read from the unprojected snapshot because
    // privacy mode flattens it; the key additionally catches spacing-distinct
    // accounts that collapse to one label. Calendar ranges keep their identity
    // as their recorded day count grows on a later scan.
    readonly property string selectionScope: providerData ? JSON.stringify([providerData.provider, accountSelectionKey,
        accountSelectionLabel, tokenCost ? (CostPresentation.costPeriod(tokenCost.period) || tokenCost.historyDays) : 0]) : ""
    readonly property var selectedDay: CostChart.selectedCostDay(tokenCost ? tokenCost.daily : [], chartPoints, costChart.selectedIndex)
    readonly property bool hasVisibleDetails: detailsExpanded || selectedDay !== null

    onSelectionScopeChanged: {
        detailsExpanded = false;
        clearDaySelection();
    }
    onCostHistoryShowsTokensChanged: clearDaySelection()

    Components.CostLabels {
        id: costLabels
        numberFormat: applet.costNumberFormat
        showsTokens: tokenCostSection.costHistoryShowsTokens
        tokenCountText: function(tokens) { return applet.usageCountText(tokens, "tokens") }
    }

    function amountText(amounts, mode) {
        return CostAmounts.hasMetricValue(amounts, false) ? applet.qualifiedCostValue(AnalysisAmounts.amountText(applet.costNumberFormat, amounts.cost, amounts.currency), mode) : i18n("Cost unavailable");
    }

    function tokensText(amounts, partial) {
        if (!CostAmounts.hasMetricValue(amounts, true)) return i18n("Tokens unavailable");
        var text = applet.usageCountText(amounts.tokens, "tokens");
        return partial ? applet.qualifiedCostValue(text, "partial") : text;
    }

    function daySummaryText() {
        var summary = AnalysisAmounts.amountSummary(applet.costNumberFormat, selectedDay, function (tokens) {
            return applet.usageCountText(tokens, "tokens");
        });
        var excluded = excludedRequestsText(CostTrust.acceptedIncompleteRequests(selectedDay));
        return excluded.length > 0 ? summary + " · " + excluded : summary;
    }

    // The CLI left these requests out of the row's amounts; the count is stated
    // beside the row instead of being folded into a figure.
    function excludedRequestsText(count) {
        return count > 0 ? i18np("%1 incomplete request excluded", "%1 incomplete requests excluded", count) : "";
    }

    function clearDaySelection() {
        if (!costChart)
            return;
        daySelectionMemo = { points: costChart.points, index: -1 };
        costChart.selectedIndex = -1;
        costChart.hoveredIndex = -1;
    }

    function rememberDaySelection() {
        // Ignore the chart's index clamp while a new points array is awaiting reconciliation.
        if (daySelectionMemo.points === costChart.points)
            daySelectionMemo = { points: costChart.points, index: costChart.selectedIndex };
    }

    function reconcileDaySelection() {
        var points = costChart.points;
        var index = CostChart.costDayIndexAfterRefresh(daySelectionMemo.points, daySelectionMemo.index, points);
        daySelectionMemo = { points: points, index: index };
        costChart.selectedIndex = index;
        costChart.hoveredIndex = -1;
    }

    readonly property var tokenCost: tokenCostSection.providerData ? tokenCostSection.providerData.tokenCost : null
    // Mutated only by CostChart.memoizedChartPoints; never reassigned, so it adds no binding dependency.
    readonly property var chartPointsMemo: ({})
    readonly property var chartPoints: tokenCost ? applet.costChartPoints(tokenCost.daily, chartPointsMemo) : []
    readonly property var costTrustSummary: CostTrust.costTrustSummary(tokenCost ? [tokenCost] : [])
    readonly property string costErrorText: applet.privateErrorText(applet.costErrorText)
    readonly property bool supportsLocalCost: tokenCostSection.providerData && applet.tokenCostHint(tokenCostSection.providerData.provider).length > 0

    visible: tokenCostSection.tokenCost ? true : tokenCostSection.supportsLocalCost && tokenCostSection.costErrorText.length > 0
    Layout.fillWidth: true
    spacing: Kirigami.Units.smallSpacing

    Components.TimeLabels {
        id: timeLabels
    }

    Kirigami.Separator {
        Layout.fillWidth: true
        opacity: tokenCostSection.applet.secondaryTextOpacity
    }

    // Matches the gap above the separator so the metric toggle does not
    // crowd the rule.
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.smallSpacing

        PlainHeading {
            text: i18n("Cost")
            level: 4
            type: Kirigami.Heading.Type.Primary
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        Components.CostMetricToggle {
            objectName: "providerCostMetricToggle"
            visible: tokenCostSection.tokenCost !== null
            applet: tokenCostSection.applet
        }
    }

    PlainPlasmaLabel {
        visible: tokenCostSection.costErrorText.length > 0
        text: tokenCostSection.tokenCost
            ? i18n("Some local history is unavailable: %1", tokenCostSection.costErrorText)
            : i18n("Cost unavailable: %1", tokenCostSection.costErrorText)
        color: Kirigami.Theme.negativeTextColor
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
    }

    GridLayout {
        id: costSummaryGrid
        objectName: "costSummaryGrid"
        visible: tokenCostSection.tokenCost !== null
        Layout.fillWidth: true
        columns: 2
        columnSpacing: Kirigami.Units.largeSpacing

        Repeater {
            model: tokenCostSection.tokenCost ? [
                {
                    label: i18n("Today"),
                    amounts: CostAmounts.todayAmounts(tokenCostSection.tokenCost, tokenCostSection.applet.panelClockMs),
                    valueMode: "plain",
                    partialTokens: CostTrust.todayIncompleteTokenRequests(
                        tokenCostSection.tokenCost, tokenCostSection.applet.panelClockMs) > 0
                },
                {
                    label: tokenCostSection.tokenCost.windowLabel,
                    amounts: tokenCostSection.tokenCost.totals,
                    valueMode: tokenCostSection.tokenCost.valueMode,
                    partialTokens: CostTrust.incompleteTokenHistory(tokenCostSection.tokenCost)
                        || CostTrust.incompleteTokenRequests([tokenCostSection.tokenCost]) > 0
                }
            ] : []

            delegate: ColumnLayout {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                spacing: Kirigami.Units.smallSpacing / 2

                PlainPlasmaLabel {
                    text: modelData.label
                    font: Kirigami.Theme.smallFont
                    opacity: tokenCostSection.applet.secondaryTextOpacity
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                }
                PlainPlasmaLabel {
                    text: tokenCostSection.amountText(modelData.amounts, modelData.valueMode)
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.4
                    font.features: { "tnum": 1 }
                    font.weight: Font.DemiBold
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                }
                PlainPlasmaLabel {
                    objectName: "costSummaryTokensLabel"
                    text: tokenCostSection.tokensText(modelData.amounts, modelData.partialTokens)
                    font: Qt.font(Object.assign({}, Kirigami.Theme.smallFont, { features: { "tnum": 1 } }))
                    opacity: tokenCostSection.applet.secondaryTextOpacity
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                }
            }
        }
    }

    Components.CostTrustNotice {
        noticeScope: "provider:" + (tokenCostSection.providerData ? tokenCostSection.providerData.provider : "")
        stateOwner: tokenCostSection.applet
        presentationVisible: tokenCostSection.presentationVisible
        summary: tokenCostSection.costTrustSummary
    }

    Components.InteractiveChart {
        id: costChart
        objectName: "providerCostChart"
        onPointsChanged: tokenCostSection.reconcileDaySelection()
        onSelectedIndexChanged: tokenCostSection.rememberDaySelection()
        visible: tokenCostSection.chartPoints.length > 0
        applet: tokenCostSection.applet
        points: tokenCostSection.chartPoints
        accent: applet.providerReadableColor(providerData ? providerData.provider : "")
        kind: "bar"
        showPeak: true
        accessibleTitle: tokenCostSection.costHistoryShowsTokens ? i18n("Daily token history") : i18n("Daily cost history")
        // History is a separate group from the summary figures above it.
        Layout.topMargin: Kirigami.Units.largeSpacing
    }

    // The source note qualifies the figures above, so it stays beside them
    // rather than after the disclosure and the details it reveals.
    PlainPlasmaLabel {
        visible: tokenCostSection.tokenCost && tokenCostSection.tokenCost.hintLine.length > 0 ? true : false
        text: tokenCostSection.tokenCost ? tokenCostSection.tokenCost.hintLine : ""
        font: Kirigami.Theme.smallFont
        opacity: applet.secondaryTextOpacity
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.smallSpacing
        wrapMode: Text.WordWrap
    }

    // A disclosure, not a primary action: a flat button keeps it from
    // outweighing the figures it reveals.
    Components.DisclosureButton {
        objectName: "costDetailsToggle"
        visible: tokenCostSection.tokenCost !== null
        expanded: tokenCostSection.hasVisibleDetails
        plainText: tokenCostSection.hasVisibleDetails ? i18n("Hide details") : i18n("Show details")
        onClicked: {
            if (tokenCostSection.hasVisibleDetails) {
                tokenCostSection.detailsExpanded = false;
                tokenCostSection.clearDaySelection();
            } else {
                tokenCostSection.detailsExpanded = true;
            }
        }
    }

    ColumnLayout {
        id: costDrillDownSection

        readonly property var detailData: tokenCostSection.selectedDay ? {
            totals: tokenCostSection.selectedDay,
            models: tokenCostSection.selectedDay.models,
            modelsTruncated: tokenCostSection.selectedDay.modelsTruncated,
            tokenRanking: tokenCostSection.selectedDay.tokenRanking
        } : tokenCostSection.tokenCost
        readonly property var breakdownRows: costLabels.costBreakdownRows(detailData)
        readonly property var modelRows: costLabels.costModelRows(detailData)
        readonly property real metricValueColumnWidth: Kirigami.Units.gridUnit * 9

        objectName: "costDrillDownSection"
        visible: tokenCostSection.tokenCost !== null && tokenCostSection.hasVisibleDetails
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            id: costDetailsHeaderRow
            objectName: "costDetailsHeaderRow"
            Layout.fillWidth: true
            Layout.minimumHeight: costAllDaysButton.implicitHeight

            PlainPlasmaLabel {
                id: costDetailsTitle
                objectName: "costDetailsTitle"
                text: tokenCostSection.selectedDay ? i18n("Details for %1", costLabels.costDayLabel(tokenCostSection.selectedDay.label)) : i18n("Cost details")
                font.weight: Font.DemiBold
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                wrapMode: Text.Wrap
                maximumLineCount: 1
                elide: Text.ElideRight
                Accessible.name: text

                HoverHandler {
                    id: costDetailsTitleHover
                }

                PlainToolTip {
                    parent: costDetailsTitle
                    plainText: costDetailsTitle.text
                    visible: costDetailsTitle.truncated && costDetailsTitleHover.hovered
                }
            }

            // A secondary reset beside the heading, flat like the popup's
            // other inline row actions so it does not outweigh the figures.
            Components.PlainButton {
                id: costAllDaysButton
                objectName: "costAllDaysButton"
                flat: true
                icon.name: "view-calendar-symbolic"
                plainText: i18n("All days")
                visible: tokenCostSection.selectedDay !== null
                onClicked: {
                    costChart.focusPlot(Qt.TabFocusReason);
                    tokenCostSection.detailsExpanded = true;
                    tokenCostSection.clearDaySelection();
                }
            }
        }

        PlainPlasmaLabel {
            visible: tokenCostSection.selectedDay !== null
            text: tokenCostSection.daySummaryText()
            font.features: { "tnum": 1 }
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }

        PlainPlasmaLabel {
            objectName: "costModelsEmptyNotice"
            visible: costDrillDownSection.modelRows.length === 0
            text: tokenCostSection.selectedDay !== null ? i18n("No model data for this day.")
                : i18n("No model data for this period.")
            opacity: applet.secondaryTextOpacity
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }

        PlainPlasmaLabel {
            objectName: "costModelsPartialNotice"
            visible: CostPresentation.modelsTruncated(costDrillDownSection.detailData, tokenCostSection.costHistoryShowsTokens)
            text: i18n("Some models are not shown.")
            font: Kirigami.Theme.smallFont
            opacity: applet.secondaryTextOpacity
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }

        PlainPlasmaLabel {
            visible: !tokenCostSection.selectedDay && tokenCostSection.tokenCost && costLabels.costPerMillionLine(tokenCostSection.tokenCost).length > 0
            text: tokenCostSection.tokenCost ? costLabels.costPerMillionLine(tokenCostSection.tokenCost) : ""
            font: Kirigami.Theme.smallFont
            opacity: applet.secondaryTextOpacity
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        ColumnLayout {
            visible: costDrillDownSection.breakdownRows.length > 0
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing / 2

            Repeater {
                model: costDrillDownSection.breakdownRows

                delegate: RowLayout {
                    required property var modelData

                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    PlainPlasmaLabel {
                        text: modelData.label
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                        opacity: applet.secondaryTextOpacity
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    PlainPlasmaLabel {
                        id: costBreakdownValueLabel
                        objectName: "costBreakdownValueLabel"

                        text: modelData.value
                        font: Qt.font(Object.assign({}, Kirigami.Theme.smallFont, { weight: Font.Medium, features: { "tnum": 1 } }))
                        opacity: applet.valueTextOpacity
                        horizontalAlignment: Text.AlignRight
                        Layout.preferredWidth: costDrillDownSection.metricValueColumnWidth
                        Layout.maximumWidth: costDrillDownSection.metricValueColumnWidth
                        elide: Text.ElideRight
                    }
                }
            }
        }

        Kirigami.Separator {
            visible: costDrillDownSection.modelRows.length > 0
            Layout.fillWidth: true
            opacity: 0.55
        }

        ColumnLayout {
            visible: costDrillDownSection.modelRows.length > 0
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing / 2

            PlainPlasmaLabel {
                id: costModelsHeading

                text: i18n("Models")
                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                font.weight: Font.DemiBold
                opacity: applet.secondaryTextOpacity
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            Repeater {
                model: costDrillDownSection.modelRows

                delegate: ColumnLayout {
                    required property var modelData

                    Layout.fillWidth: true
                    spacing: 0

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        PlainPlasmaLabel {
                            text: modelData.label
                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                            opacity: applet.secondaryTextOpacity
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        PlainPlasmaLabel {
                            id: costModelValueLabel
                            objectName: "costModelValueLabel"

                            text: modelData.value
                            font: Qt.font(Object.assign({}, Kirigami.Theme.smallFont, { weight: Font.Medium, features: { "tnum": 1 } }))
                            opacity: applet.valueTextOpacity
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: costDrillDownSection.metricValueColumnWidth
                            Layout.maximumWidth: costDrillDownSection.metricValueColumnWidth
                            elide: Text.ElideRight
                        }
                    }

                    PlainPlasmaLabel {
                        objectName: "costModelExcludedRequests"
                        visible: text.length > 0
                        text: tokenCostSection.excludedRequestsText(modelData.incompleteRequests)
                        font: Kirigami.Theme.smallFont
                        opacity: applet.secondaryTextOpacity
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                    }
                }
            }
        }
    }

    ColumnLayout {
        id: quotaWindowSection

        // The weekly quota row supplies the boundaries; the local daily history
        // supplies the amounts. Only a row that reports its window length can
        // be split, so a restored cache row shows nothing until a live refresh.
        readonly property var weeklyRow: {
            var rows = tokenCostSection.providerData && Array.isArray(tokenCostSection.providerData.rows)
                ? tokenCostSection.providerData.rows : [];
            for (var i = 0; i < rows.length; i++) {
                if (rows[i] && rows[i].windowMinutes === 7 * 24 * 60 && typeof rows[i].resetsAt === "string")
                    return rows[i];
            }
            return null;
        }
        // Date.parse would roll an impossible reset date into another week.
        readonly property var weeklyReset: weeklyRow ? SubscriptionDates.date(weeklyRow.resetsAt, false, "reset") : null
        readonly property var windows: weeklyReset && tokenCostSection.tokenCost
            ? QuotaWindowCost.windows(tokenCostSection.tokenCost.daily, weeklyReset.timestampMs,
                weeklyRow.windowMinutes, applet.panelClockMs)
            : []
        readonly property bool anyEstimated: windows.some(function(window) {
            return window.startEstimated || window.endEstimated;
        })

        function instantText(timestampMs) {
            return timeLabels.monthDayTime(timestampMs);
        }
        function rangeText(window) {
            return i18n("%1 - %2", instantText(window.startMs), instantText(window.endMs));
        }
        function amountText(window) {
            var currency = tokenCostSection.tokenCost ? tokenCostSection.tokenCost.totals.currency : "USD";
            var historyIncomplete = tokenCostSection.tokenCost
                && tokenCostSection.tokenCost.historyCoverageEstablished === false;
            var cost = window.cost === null ? i18n("Cost unavailable")
                : (window.costPartial || historyIncomplete ? i18n("at least %1", AnalysisAmounts.amountText(applet.costNumberFormat, window.cost, currency, true))
                    : AnalysisAmounts.amountText(applet.costNumberFormat, window.cost, currency));
            var tokens = window.tokens === null ? i18n("Tokens unavailable")
                : (window.tokensPartial || historyIncomplete ? i18n("at least %1", applet.usageCountText(window.tokens, "tokens", true))
                    : applet.usageCountText(window.tokens, "tokens"));
            // Separators and the estimate mark are symbols, composed outside the
            // catalog like the other " · " joins in this section.
            var text = cost + " · " + tokens;
            return window.startEstimated || window.endEstimated ? "≈ " + text : text;
        }

        objectName: "quotaWindowSection"
        visible: tokenCostSection.detailsExpanded && windows.length > 0
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing / 2

        PlainPlasmaLabel {
            text: i18n("Quota weeks")
            font.weight: Font.DemiBold
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        Repeater {
            model: quotaWindowSection.windows

            delegate: RowLayout {
                required property var modelData

                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                PlainPlasmaLabel {
                    text: quotaWindowSection.rangeText(modelData)
                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                    font.weight: modelData.current ? Font.DemiBold : Font.Normal
                    opacity: modelData.current ? 1 : applet.secondaryTextOpacity
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                PlainPlasmaLabel {
                    objectName: "quotaWindowAmountLabel"
                    text: quotaWindowSection.amountText(modelData)
                    font: Qt.font(Object.assign({}, Kirigami.Theme.smallFont, { features: { "tnum": 1 } }))
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideLeft
                }
            }
        }

        PlainPlasmaLabel {
            visible: quotaWindowSection.anyEstimated
            text: "≈ " + i18n("The history groups usage by day. The widget counts a reset day in one quota week only.")
            font: Kirigami.Theme.smallFont
            opacity: applet.secondaryTextOpacity
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
    }

    ColumnLayout {
        id: costHistoryChartSection

        readonly property var rows: costLabels.costHistoryRows(tokenCostSection.tokenCost)
        readonly property string peakLine: tokenCostSection.tokenCost ? costLabels.costPeakLine(tokenCostSection.tokenCost.daily) : ""
        readonly property string averageLine: tokenCostSection.tokenCost ? costLabels.costAverageDailyLine(tokenCostSection.tokenCost.daily, tokenCostSection.tokenCost.averageDaily) : ""
        readonly property color accent: applet.providerReadableColor(tokenCostSection.providerData ? tokenCostSection.providerData.provider : "")

        visible: tokenCostSection.detailsExpanded && rows.length > 1
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing / 2

        RowLayout {
            id: costHistoryHeaderRow

            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlainPlasmaLabel {
                text: i18n("Cost history")
                font.weight: Font.DemiBold
                Layout.alignment: Qt.AlignBaseline
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            PlainPlasmaLabel {
                visible: costHistoryChartSection.averageLine.length > 0
                text: costHistoryChartSection.averageLine
                font: Qt.font(Object.assign({}, Kirigami.Theme.smallFont, { features: { "tnum": 1 } }))
                opacity: applet.secondaryTextOpacity
                horizontalAlignment: Text.AlignRight
                Layout.alignment: Qt.AlignBaseline
                elide: Text.ElideRight
            }
        }

        PlainPlasmaLabel {
            visible: costHistoryChartSection.peakLine.length > 0
            text: costHistoryChartSection.peakLine
            font: Qt.font(Object.assign({}, Kirigami.Theme.smallFont, { features: { "tnum": 1 } }))
            opacity: applet.secondaryTextOpacity
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        Repeater {
            model: costHistoryChartSection.rows

            delegate: ColumnLayout {
                required property var modelData

                Layout.fillWidth: true
                spacing: 0

                RowLayout {
                    id: costHistoryMetricRow

                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    PlainPlasmaLabel {
                        id: costHistoryDateLabel

                        text: modelData.label
                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                        opacity: applet.secondaryTextOpacity
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 5
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        id: costHistoryBarTrack

                        Layout.fillWidth: true
                        Layout.preferredHeight: applet.compactMeterTrackHeight
                        radius: height / 2
                        color: applet.withAlpha(Kirigami.Theme.textColor, 0.055)
                        clip: true
                        antialiasing: true

                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(100, modelData.percent)) / 100
                            height: parent.height
                            radius: parent.radius
                            antialiasing: true
                            gradient: Gradient {
                                orientation: Gradient.Horizontal

                                GradientStop {
                                    position: 0
                                    color: applet.withAlpha(costHistoryChartSection.accent, modelData.isPeak ? 0.72 : 0.46)
                                }

                                GradientStop {
                                    position: 1
                                    color: applet.withAlpha(costHistoryChartSection.accent, modelData.isPeak ? 1 : 0.8)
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

                    PlainPlasmaLabel {
                        id: costHistoryValueLabel
                        objectName: "costHistoryValueLabel"

                        text: modelData.value
                        font: Qt.font(Object.assign({}, Kirigami.Theme.smallFont, {
                            weight: modelData.isPeak ? Font.DemiBold : Font.Normal,
                            features: { "tnum": 1 }
                        }))
                        opacity: modelData.isPeak ? applet.valueTextOpacity : applet.secondaryTextOpacity
                        horizontalAlignment: Text.AlignRight
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 8
                        elide: Text.ElideRight
                    }
                }

                PlainPlasmaLabel {
                    objectName: "costHistoryExcludedRequests"
                    visible: text.length > 0
                    text: tokenCostSection.excludedRequestsText(modelData.incompleteRequests)
                    font: Kirigami.Theme.smallFont
                    opacity: applet.secondaryTextOpacity
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                }
            }
        }
    }

    Components.ProjectCostSection {
        visible: tokenCostSection.detailsExpanded && hasContent
        applet: tokenCostSection.applet
        providerCosts: tokenCostSection.tokenCost ? [tokenCostSection.tokenCost] : []
    }
}

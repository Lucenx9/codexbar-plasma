import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

PlainNote {
    id: noticeRoot

    property var stateOwner: null
    property string noticeScope: ""
    property bool presentationVisible: false
    property var summary: null
    property var noticeState: ({ key: "", dismissed: false, shouldShow: false })

    visible: false
    heading: i18n("Partial data")
    plainText: summary && (summary.valueMode === "partial" || summary.hasIncompleteHistory)
        ? summaryText() : ""
    type: summary && summary.level === "warning"
        ? Kirigami.MessageType.Warning
        : Kirigami.MessageType.Information
    showCloseButton: true
    Layout.fillWidth: true

    onSummaryChanged: scheduleRefreshNoticeState()
    onNoticeScopeChanged: {
        expanded = false
        scheduleRefreshNoticeState()
    }
    onStateOwnerChanged: scheduleRefreshNoticeState()
    onPlainTextChanged: syncVisibility()
    onClosed: {
        // Effective visibility also changes when an ancestor hides. Only the
        // note's explicit close action may change persistent dismissal state.
        if (presentationVisible
                && plainText.length > 0
                && noticeState.shouldShow === true) {
            dismissNotice()
        }
    }
    Component.onCompleted: scheduleRefreshNoticeState()

    Timer {
        id: noticeRefresh

        interval: 0
        repeat: false
        onTriggered: noticeRoot.refreshNoticeState()
    }

    function scheduleRefreshNoticeState() {
        // Provider selection updates the scope and bound summary separately.
        // Coalesce both bindings before touching the shared dismissal store so
        // one provider's warning cannot overwrite another provider's state.
        noticeRefresh.restart()
    }

    function refreshNoticeState() {
        updateNoticeState(false)
    }

    function dismissNotice() {
        updateNoticeState(true)
    }

    function updateNoticeState(shouldDismiss) {
        // Property bindings are installed one at a time while QML constructs
        // the component. A summary can therefore arrive before its owner during
        // that brief initialization window.
        if (!stateOwner
                || typeof stateOwner.updateCostTrustNoticeState !== "function") {
            noticeState = ({ key: "", dismissed: false, shouldShow: false })
            syncVisibility()
            return
        }
        var previousKey = noticeState.key
        noticeState = stateOwner.updateCostTrustNoticeState(
            noticeScope, summary, shouldDismiss)
        if (noticeState.key !== previousKey) expanded = false
        syncVisibility()
    }

    function syncVisibility() {
        visible = noticeState.shouldShow === true && plainText.length > 0
    }

    function coverageText() {
        if (!summary) {
            return ""
        }
        if (summary.hasUnpriced && summary.hasUnmetered) {
            return i18n("The cost total is incomplete. Some usage has no price. Some usage has no cost measurement.")
        }
        if (summary.hasUnpriced) {
            return i18n("The cost total is incomplete. Some usage has no price.")
        }
        if (summary.hasUnmetered) {
            return i18n("The cost total is incomplete. Some usage has no cost measurement.")
        }
        if (summary.hasEstimated
                && summary.sourceKind !== "listPrice"
                && summary.sourceKind !== "mixed") {
            return i18n("Some costs are estimates.")
        }
        return ""
    }

    // The CLI reports how many requests it excluded from the displayed amounts.
    // Keep it a separate sentence so the coverage and source wording that
    // translators already have stays untouched.
    function incompleteText() {
        var count = summary && typeof summary.incompleteRequests === "number"
            && isFinite(summary.incompleteRequests)
            ? Math.floor(summary.incompleteRequests)
            : 0
        if (count <= 0) {
            return ""
        }
        return i18np(
            "The totals exclude %1 request from this range because it has no final usage data.",
            "The totals exclude %1 requests from this range because they have no final usage data.",
            count)
    }

    function sourceText() {
        if (!summary) {
            return ""
        }
        switch (summary.sourceKind) {
        case "listPrice":
            return i18n("The total uses estimates from public list prices.")
        case "vendor":
            return i18n("The total uses cost measurements from providers.")
        case "mixed":
            return i18n("The total combines cost measurements from providers with estimates from public list prices.")
        case "unknown":
            return i18n("Could not verify the source of the cost total.")
        default:
            return ""
        }
    }

    function summaryText() {
        var sentences = []
        if (summary && summary.hasIncompleteHistory) {
            sentences.push(i18n("The local history scan is incomplete."))
        }
        var coverage = coverageText()
        if (coverage.length > 0) {
            sentences.push(coverage)
        }
        var incomplete = incompleteText()
        if (incomplete.length > 0) {
            sentences.push(incomplete)
        }
        var source = sourceText()
        if (source.length > 0) {
            sentences.push(source)
        }
        // Join with the sentence separator translators already have instead of
        // adding a placeholder-only message per sentence count.
        var text = sentences.length > 0 ? sentences[0] : ""
        for (var i = 1; i < sentences.length; i++) {
            text = i18n("%1 %2", text, sentences[i])
        }
        return text
    }
}

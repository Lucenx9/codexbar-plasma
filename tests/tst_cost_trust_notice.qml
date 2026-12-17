import QtQuick
import QtTest
import org.kde.kirigami as Kirigami
import "../contents/ui/components" as Components
import "../contents/ui/CostTrust.mjs" as CostTrust

TestCase {
    name: "CostTrustNotice"
    when: windowShown

    width: 400
    height: 200
    visible: true

    function i18n(text) {
        for (var i = 1; i < arguments.length; ++i) {
            text = text.replace("%" + i, arguments[i]);
        }
        return text;
    }
    function i18np(singular, plural, count) {
        return i18n(count === 1 ? singular : plural, count);
    }

    // Like the applet owner, keep semantic dismissal state across popup instances.
    QtObject {
        id: owner

        property var dismissals: []
        property var noticeStates: ({})

        function updateCostTrustNoticeState(scope, summary, shouldDismiss) {
            if (shouldDismiss) {
                dismissals = dismissals.concat([scope])
            }
            var result = CostTrust.costTrustNoticeStoreTransition(summary, noticeStates, scope, shouldDismiss)
            noticeStates = result.states
            return result.state
        }
    }

    Component {
        id: popupComponent
        Item {
            id: popup
            width: 400
            height: 200
            property alias view: view
            property alias notice: notice

            Item {
                id: view
                anchors.fill: parent

                Components.CostTrustNotice {
                    id: notice
                    width: parent.width
                    noticeScope: "spend"
                    stateOwner: owner
                    presentationVisible: view.visible
                    summary: ({ valueMode: "partial", hasUnpriced: true })
                }
            }
        }
    }

    Component {
        id: noticeComponent
        Components.CostTrustNotice {
            width: 400
            noticeScope: "spend"
            stateOwner: owner
            presentationVisible: true
            summary: ({ valueMode: "partial", hasUnpriced: true })
        }
    }

    function init() {
        owner.dismissals = []
        owner.noticeStates = ({})
    }

    function test_closeButtonDismissesTheScope_data() {
        return [{ tag: "pointer", keyboard: false }, { tag: "keyboard", keyboard: true }]
    }

    function test_closeButtonDismissesTheScope(data) {
        var notice = createTemporaryObject(noticeComponent, this)
        tryVerify(function() { return notice.visible })
        verify(waitForPolish(notice))

        var details = findChild(notice, "plainNoteDetailsButton")
        mouseClick(details)
        verify(notice.expanded)

        var close = findChild(notice, "plainNoteCloseButton")
        if (data.keyboard) {
            close.forceActiveFocus(Qt.TabFocusReason)
            keyClick(Qt.Key_Space)
        } else {
            mouseClick(close)
        }

        verify(!notice.visible)
        compare(owner.dismissals, ["spend"])

        var recreated = createTemporaryObject(noticeComponent, this)
        wait(0)
        verify(!recreated.visible)
        // A different meaning still revives the notice after an explicit dismissal.
        recreated.summary = { valueMode: "partial", hasUnmetered: true }
        tryVerify(function() { return recreated.visible })
    }

    function test_hiddenPresentationDoesNotDismiss() {
        var notice = createTemporaryObject(noticeComponent, this)
        tryVerify(function() { return notice.visible })
        verify(waitForPolish(notice))

        notice.presentationVisible = false
        notice.visible = false

        compare(owner.dismissals, [])
    }

    function test_explanationStartsCollapsedAndCanBeOpened_data() {
        return [{ tag: "pointer", keyboard: false }, { tag: "keyboard", keyboard: true }]
    }

    function test_explanationStartsCollapsedAndCanBeOpened(data) {
        var notice = createTemporaryObject(noticeComponent, this)
        tryVerify(function() { return notice.visible })
        verify(waitForPolish(notice))
        var label = findChild(notice, "plainNoteLabel")
        var details = findChild(notice, "plainNoteDetailsButton")
        verify(!label.visible)
        if (data.keyboard) {
            details.forceActiveFocus(Qt.TabFocusReason)
            keyClick(Qt.Key_Space)
        } else {
            mouseClick(details)
        }
        verify(label.visible)
        compare(label.text, "The cost total is incomplete. Some usage has no price.")

        notice.summary = { valueMode: "partial", hasUnpriced: true }
        wait(0)
        verify(label.visible)
        notice.summary = { valueMode: "partial", hasUnmetered: true }
        tryVerify(function() { return !label.visible })
        compare(owner.dismissals, [])
    }

    function test_scopeChangeCollapsesExplanationAndRestoresFocus() {
        var notice = createTemporaryObject(noticeComponent, this)
        tryVerify(function() { return notice.visible })
        verify(waitForPolish(notice))
        var details = findChild(notice, "plainNoteDetailsButton")
        mouseClick(details)
        findChild(notice, "plainNoteCloseButton").forceActiveFocus(Qt.TabFocusReason)
        notice.noticeScope = "provider:codex"
        tryVerify(function() { return !notice.expanded })
        verify(details.activeFocus)
        compare(owner.dismissals, [])
    }

    function test_partialTokensKeepAVisibleQualifierWithoutCost() {
        var notice = createTemporaryObject(noticeComponent, this, {
            summary: CostTrust.costTrustSummary([{totals: {cost: null, tokens: 20},
                trust: {incompleteRequests: 2}}])
        })
        tryVerify(function() { return notice.visible })
        verify(waitForPolish(notice))
        compare(findChild(notice, "plainNoteDetailsButton").plainText, "Partial data")
        verify(!findChild(notice, "plainNoteLabel").visible)
    }

    function test_incompleteTokenHistoryUsesPartialHeading() {
        var tokenOnly = createTemporaryObject(noticeComponent, this, {
            summary: CostTrust.costTrustSummary([{
                totals: {cost: null, tokens: 50000},
                historyCoverageEstablished: false
            }])
        })
        tryVerify(function() { return tokenOnly.visible })
        verify(waitForPolish(tokenOnly))
        compare(tokenOnly.type, Kirigami.MessageType.Warning)
        compare(findChild(tokenOnly, "plainNoteDetailsButton").plainText, "Partial data")
        compare(findChild(tokenOnly, "plainNoteLabel").text, "The local history scan is incomplete.")

        var mixedSummary = CostTrust.costTrustSummary([
            {totals: {cost: 1, tokens: 10, currency: "USD"}, trust: {sourceKind: "vendor"}},
            {totals: {cost: null, tokens: 50000}, historyCoverageEstablished: false}
        ])
        compare(mixedSummary.valueMode, "approximate")
        verify(mixedSummary.hasIncompleteHistory)
        var mixed = createTemporaryObject(noticeComponent, this, {
            noticeScope: "spend-mixed-incomplete",
            summary: mixedSummary
        })
        tryVerify(function() { return mixed.visible })
        verify(waitForPolish(mixed))
        compare(mixed.type, Kirigami.MessageType.Warning)
        compare(findChild(mixed, "plainNoteDetailsButton").plainText, "Partial data")
    }

    function test_pricingAloneHasNoDisclosure_data() {
        return ["unknown", "listPrice", "vendor", "mixed"].map(function(source) {
            return { tag: source, source: source }
        })
    }

    function test_pricingAloneHasNoDisclosure(data) {
        var notice = createTemporaryObject(noticeComponent, this)
        tryVerify(function() { return notice.visible })
        notice.summary = CostTrust.costTrustSummary([{
            totals: {cost: 3.31, currency: "USD"},
            trust: {sourceKind: data.source, coverage: {priced: 1, estimated: 1, unpriced: 0, unmetered: 0}}
        }])
        tryVerify(function() { return !notice.visible })
        compare(notice.plainText, "")
        compare(owner.dismissals, [])
    }

    function test_enlargedTranslatedDisclosureFitsNarrowWidth() {
        var notice = createTemporaryObject(noticeComponent, this, {
            width: 240, heading: "Unvollständige Daten"
        })
        tryVerify(function() { return notice.visible })
        verify(waitForPolish(notice))
        var details = findChild(notice, "plainNoteDetailsButton")
        details.font.pointSize = 24
        verify(waitForPolish(notice.Window.window))
        verify(details.width > 0)
        verify(details.mapToItem(notice, 0, 0).x >= 0)
        verify(details.mapToItem(notice, details.width, 0).x <= notice.width)
        details.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Space)
        verify(waitForPolish(notice.Window.window))
        verify(findChild(notice, "plainNoteLabel").visible)
        verify(details.mapToItem(notice, details.width, 0).x <= notice.width)
        compare(details.Accessible.name, "Unvollständige Daten")
    }

    function test_hidingAncestorsPreservesTheNotice_data() {
        return [{ tag: "switch-tab", hideView: true }, { tag: "close-popup", hideView: false }]
    }

    function test_hidingAncestorsPreservesTheNotice(data) {
        var popup = createTemporaryObject(popupComponent, this)
        tryVerify(function() { return popup.notice.visible })

        var ancestor = data.hideView ? popup.view : popup
        ancestor.visible = false
        verify(!popup.notice.visible)
        compare(owner.dismissals, [])

        ancestor.visible = true
        tryVerify(function() { return popup.notice.visible })
        popup.destroy()
        wait(0)
        var recreated = createTemporaryObject(popupComponent, this)
        tryVerify(function() { return recreated.notice.visible })
        compare(owner.dismissals, [])
    }
}

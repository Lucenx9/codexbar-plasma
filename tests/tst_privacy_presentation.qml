import QtQuick
import QtTest
import "../contents/ui/PrivacyPresentation.js" as Privacy
import "../contents/ui/CostResponse.mjs" as CostResponse
import "../contents/ui/OverviewProviders.js" as OverviewProviders

TestCase {
    name: "PrivacyPresentation"

    function labels() {
        return { title: "Codex", account: "Account hidden", status: "Issue",
            error: "Details hidden", placeholder: "No usage", usage: "Usage",
            rowLabels: ["Session", "Usage"] }
    }

    function quota() {
        return { lane: "primary", label: "confidential deployment", hasPercent: true,
            usedPercent: 42, leftPercent: 58, paceKnown: true, pacePercent: 20,
            paceOnTop: false, paceEtaSeconds: 7200, resetsAt: "2026-09-08T17:00:00Z",
            paceObservedAtMs: 1788868800000,
            resetDescription: "confidential reset owner", reset: "confidential fallback",
            pace: "confidential organization" }
    }

    function cost() {
        return { provider: "codex", historyDays: 7, historyCoverageEstablished: false,
            sessionLine: "confidential history", monthLine: "confidential period",
            today: { cost: 2, tokens: 50, currency: "USD" },
            totals: { cost: 0, tokens: 100, inputTokens: 90, outputTokens: 10, currency: "USD" },
            trust: { sourceKind: "listPrice", coverage: { priced: 1, estimated: 2, unpriced: 3, unmetered: 4 }, note: "confidential" },
            daily: [{ label: "2026-09-08", cost: null, tokens: 100, currency: "USD" }],
            models: [{ label: "confidential custom model", cost: 0, tokens: 100, currency: "USD" }],
            projects: { rows: [{ label: "confidential project", cost: 0, tokens: 100, currency: "USD" }], truncated: true }
        }
    }

    function test_providerHidesIdentityAndFreeFormDetailsWithoutMutatingSource() {
        var row = quota()
        var source = { provider: "codex", title: "confidential alias",
            account: "private@example.test", organization: "confidential", loginMethod: "confidential",
            source: "confidential file", version: "confidential", planText: "confidential team",
            rows: [row], primaryRow: row, providerDetails: [{title: "Details", rows: [
                {label: "Private metric", value: "confidential detail", severity: "critical"}]}],
            usageDashboard: { summaryRows: [{ value: "confidential dashboard" }] },
            providerCost: { spendLine: "confidential billing period", percentUsed: 40 },
            tokenCost: cost(), credits: 14, status: "confidential incident", statusKnown: true,
            statusSeverity: "minor", hasIncident: true, error: "private@example.test failed",
            placeholder: "confidential placeholder", updatedAt: "2026-09-08T12:00:00Z",
            futureDisplayField: "confidential" }
        var before = JSON.stringify(source)
        var result = Privacy.provider(source, true, labels())
        verify(JSON.stringify(result).indexOf("confidential") === -1)
        verify(JSON.stringify(result).indexOf("private@example.test") === -1)
        compare(result.title, "Codex")
        compare(result.account, "Account hidden")
        compare(result.statusSeverity, "minor")
        compare(result.error, "Details hidden")
        compare(result.providerDetails, [])
        compare(source.providerDetails[0].rows[0].severity, "critical")
        compare(result.usageDashboard, null)
        compare(result.providerCost, { percentUsed: 40 })
        compare(result.primaryRow, result.rows[0])
        compare(result.rows[0].usedPercent, 42)
        compare(result.rows[0].paceEtaSeconds, 7200)
        compare(result.rows[0].paceObservedAtMs, 1788868800000)
        compare(result.rows[0].resetsAt, "2026-09-08T17:00:00.000Z")
        compare(result.credits, 14)
        compare(JSON.stringify(source), before)
        compare(Privacy.provider(source, false, labels()), source)
    }

    // The popup drops "No usage yet" beside a cost section by this kind.
    function test_providerKeepsThePlaceholderKind() {
        var source = { provider: "litellm", placeholderKind: "noUsage", placeholder: "No usage yet" }
        var result = Privacy.provider(source, true, labels())
        compare(result.placeholder, "No usage")
        compare(OverviewProviders.placeholderText(result, true), "")
        compare(OverviewProviders.placeholderText(result, false), "No usage")
        source.placeholderKind = "limitsUnavailable"
        compare(OverviewProviders.placeholderText(Privacy.provider(source, true, labels()), true), "No usage")
        source.placeholderKind = "confidential"
        compare(Privacy.provider(source, true, labels()).placeholderKind, "")
    }

    function test_quotaPreservesOnlyBoundedSemanticPaceParts() {
        var row = quota()
        row.dataConfidence = "percentOnly"
        row.paceParts = [
            {kind: "fallback", text: "confidential prose"},
            {kind: "expected", percent: 43, text: "confidential extra"},
            {kind: "runsOut", seconds: 64800, token: "confidential token"}
        ]
        var before = JSON.stringify(row)
        var result = Privacy.quota(row, true, "Usage")
        compare(result.paceParts, [{kind: "expected", percent: 43}, {kind: "runsOut", seconds: 64800}])
        verify(JSON.stringify(result).indexOf("confidential") < 0)
        compare(JSON.stringify(row), before)
        result.paceParts[0].percent = 20
        compare(row.paceParts[1].percent, 43)
        for (var confidence of ["estimated", "unknown"]) {
            row.dataConfidence = confidence
            compare(Privacy.quota(row, true, "Usage").paceParts, [])
        }
        row.dataConfidence = "exact"
        row.paceParts = [null, [], {kind: "expected", percent: "43"},
            {kind: "expected", percent: Infinity}, {kind: "expected", percent: -1},
            {kind: "runsOut", seconds: 31536001}]
        compare(Privacy.quota(row, true, "Usage").paceParts, [])
        row.paceParts = [{kind: "onTrack"}, {kind: "deficit", percent: 5},
            {kind: "reserve", percent: 2}, {kind: "expected", percent: 0},
            {kind: "lasts"}, {kind: "runsOut", seconds: 0}]
        compare(Privacy.quota(row, true, "Usage").paceParts, row.paceParts)
        while (row.paceParts.length < 100) row.paceParts.push({kind: "onTrack"})
        compare(Privacy.quota(row, true, "Usage").paceParts.length, 6)
    }

    function test_costKeepsMissingAndZeroAmountsWhileRemovingNames() {
        var source = cost()
        var before = JSON.stringify(source)
        var result = Privacy.cost(source, true)
        verify(JSON.stringify(result).indexOf("confidential") === -1)
        compare(result.totals.cost, 0)
        compare(result.daily[0].cost, null)
        compare(result.daily[0].label, "2026-09-08")
        compare(result.models[0].tokens, 100)
        compare(result.projects.rows[0].label, "")
        compare(result.projects.truncated, true)
        compare(result.trust.sourceKind, "listPrice")
        compare(result.trust.coverage.unpriced, 3)
        compare(result.historyCoverageEstablished, false)
        compare(JSON.stringify(source), before)
        compare(Privacy.cost(source, false), source)
    }

    function test_costKeepsOnlyAKnownReportingPeriod() {
        var source = cost()
        compare(Privacy.cost(source, true).period, "")
        source.period = "month-to-date"
        compare(Privacy.cost(source, true).period, "month-to-date")
        source.period = "confidential period"
        compare(Privacy.cost(source, true).period, "")
        compare(Privacy.cost(source, true).averageDaily, null)
        source.averageDaily = { cost: { value: 2.5, currency: "USD", label: "confidential" },
            tokens: { value: "confidential" } }
        compare(Privacy.cost(source, true).averageDaily,
            { cost: { value: 2.5, currency: "USD" }, tokens: null })
    }

    function test_sessionHidesHostNamesAndUnknownStatesAndSources() {
        var source = { provider: "claude", projectName: "confidential project",
            sessionName: "confidential session", host: "private@example.test",
            state: "confidential state", source: "confidential source", activityMs: 1234 }
        var before = JSON.stringify(source)
        var result = Privacy.session(source, true)
        compare(result, { provider: "claude", dialect: "", projectName: "", sessionName: "", host: "",
            state: "unknown", source: "unknown", activityMs: 1234 })
        compare(JSON.stringify(source), before)
        compare(Privacy.session(source, false), source)
        source.state = "active"
        source.source = "cli"
        compare(Privacy.session(source, true).state, "active")
        compare(Privacy.session(source, true).source, "cli")
        source.dialect = "omp"
        compare(Privacy.session(source, true).dialect, "omp")
        source.dialect = "confidential dialect"
        compare(Privacy.session(source, true).dialect, "")
    }

    function test_quotaKeepsTheNonIdentifyingWindowLength() {
        // Quota weeks need the length in privacy mode too; it names nothing.
        var row = quota()
        row.windowMinutes = 10080
        row.resetsAt = "2026-09-29T20:56:06Z"
        var result = Privacy.quota(row, true, "Usage")
        compare(result.windowMinutes, 10080)
        compare(result.resetsAt, "2026-09-29T20:56:06.000Z")
        row.windowMinutes = "10080"
        compare(Privacy.quota(row, true, "Usage").windowMinutes, 0)
    }

    function test_quotaDropsInvalidDatesAndProseFallbacks() {
        var row = quota()
        row.resetsAt = "private@example.test"
        var result = Privacy.quota(row, true, "Usage")
        compare(result.resetsAt, "")
        compare(result.resetDescription, "")
        compare(result.reset, "")
        compare(result.pace, "")
        compare(Privacy.quota(row, false, "Usage"), row)
    }

    function test_projectionIgnoresInheritedFieldsAndMalformedNumbers() {
        var inherited = Object.create({ account: "confidential", error: "confidential", rows: [quota()] })
        inherited.provider = "codex"
        inherited.credits = Infinity
        var result = Privacy.provider(inherited, true, labels())
        compare(result.account, "")
        compare(result.error, "")
        compare(result.rows, [])
        compare(result.credits, null)
        var day = { label: "confidential", cost: "5", tokens: NaN, currency: "private@example.test" }
        var privateCost = Privacy.cost({ daily: [day], totals: day }, true)
        compare(privateCost.daily[0].label, "")
        compare(privateCost.totals.cost, null)
        compare(privateCost.totals.tokens, null)
        compare(privateCost.totals.currency, "")
        compare(Privacy.provider(null, true, labels()), null)
        compare(Privacy.cost(null, true), null)
        compare(Privacy.session(null, true), null)
        compare(Privacy.errorText({ message: "confidential" }, true, "Hidden"), "")
    }

    function test_projectionBoundsCollections() {
        var source = cost()
        while (source.daily.length < 400) source.daily.push(source.daily[0])
        while (source.models.length < 10) source.models.push(source.models[0])
        while (source.projects.rows.length < 140) source.projects.rows.push(source.projects.rows[0])
        var result = Privacy.cost(source, true)
        compare(result.daily.length, 365)
        compare(result.models.length, 6)
        compare(result.projects.rows.length, 128)
    }

    function test_missingTrustStaysAbsentAndMalformedCoverageStaysUnknown() {
        compare(Privacy.cost({}, true).trust, null)
        compare(Privacy.cost({ trust: {} }, true).trust, null)
        var source = { trust: { sourceKind: "vendor", coverage: { priced: 4 } } }
        compare(Privacy.cost(source, true).trust,
            { sourceKind: "vendor", coverage: null, incompleteRequests: 0 })
        source.trust.coverage = { priced: 1, estimated: 0, unpriced: -1, unmetered: 0 }
        compare(Privacy.cost(source, true).trust.coverage, null)
        source.trust.sourceKind = "confidential"
        compare(Privacy.cost(source, true).trust, null)
    }

    // A hidden extra window stays hidden in privacy mode, so its identifier
    // passes through the projection; the title does not.
    function test_extraWindowIDSurvivesPrivacyProjection() {
        var rows = Privacy.provider({ provider: "claude", rows: [
            { lane: "extra", label: "Private title", windowId: "opus-weekly", hasPercent: true, usedPercent: 1, leftPercent: 99 },
            { lane: "extra", label: "Other", windowId: "bad id", hasPercent: true, usedPercent: 1, leftPercent: 99 }
        ] }, true, { usage: "Usage", title: "Claude" }).rows
        compare(rows[0].windowId, "opus-weekly")
        compare(rows[0].label, "Usage")
        compare(rows[1].windowId, "")
    }

    function test_excludedRequestCountSurvivesPrivacyRedaction() {
        // The count is a bounded figure with no identity, and it is the only
        // evidence that the redacted totals are partial.
        var counted = Privacy.cost({ trust: { incompleteRequests: 3 } }, true)
        verify(counted.trust !== null)
        compare(counted.trust.incompleteRequests, 3)
        compare(counted.trust.sourceKind, "")
        compare(counted.trust.coverage, null)

        compare(Privacy.cost({ trust: { incompleteRequests: -1 } }, true).trust, null)
        compare(Privacy.cost({ trust: { incompleteRequests: "3" } }, true).trust, null)
        compare(Privacy.cost({
            trust: { sourceKind: "vendor", incompleteRequests: 1.5 }
        }, true).trust.incompleteRequests, 0)

        // Model rows keep their own count beside the redacted amounts.
        var models = Privacy.cost({ models: [
            { label: "secret-model", cost: 1, tokens: 2, currency: "USD", incompleteRequests: 4 },
            { label: "other", cost: 1, tokens: 2, currency: "USD", incompleteRequests: "4" }
        ] }, true).models
        compare(models.map(function(model) { return model.incompleteRequests }), [4, 0])
        compare(models[0].label, undefined)
    }

    function test_invalidQuotaRowsCannotCreateFalseZeroMeters() {
        var source = { rows: [null, "confidential", [], { hasPercent: true }] }
        var result = Privacy.provider(source, true, labels())
        compare(result.rows.length, 1)
        compare(result.rows[0].hasPercent, false)
        compare(Privacy.quota(null, true, "Usage"), null)
        compare(Privacy.quota([], true, "Usage"), null)
    }

    function test_localResetCreditLabelsAreCopiedWithoutUnknownFields() {
        var source = { resetCredits: { title: "Reset credits", line: "2 available", extra: "confidential" } }
        var result = Privacy.provider(source, true, labels())
        compare(result.resetCredits, { title: "Reset credits", line: "2 available" })
        result.resetCredits.line = "different"
        compare(source.resetCredits.line, "2 available")
        source.resetCredits = Object.create({ title: "confidential", line: "confidential" })
        compare(Privacy.provider(source, true, labels()).resetCredits, null)
    }

    function test_invalidCurrencyDoesNotTurnIntoAnInventedDollarAmount() {
        var result = Privacy.cost({ totals: { cost: 100, tokens: 20, currency: "confidential" } }, true)
        compare(result.totals.cost, null)
        compare(result.totals.tokens, 20)
        compare(result.totals.currency, "")
    }

    function test_averageCurrency_data() {
        return [
            {tag: "private-text", currency: "confidential", accepted: false},
            {tag: "missing", currency: undefined, accepted: false},
            {tag: "empty", currency: "", accepted: false},
            {tag: "object", currency: {name: "USD"}, accepted: false},
            {tag: "array", currency: ["USD"], accepted: false},
            {tag: "lowercase", currency: "usd", accepted: false},
            {tag: "dollars", currency: "USD", accepted: true},
            {tag: "euros", currency: "EUR", accepted: true}
        ]
    }

    function test_averageCurrency(data) {
        for (var amount of [0, 100]) {
            var source = { averageDaily: {
                cost: { value: amount, currency: data.currency },
                tokens: { value: amount, currency: data.currency }
            } }
            var before = JSON.stringify(source)
            compare(Privacy.cost(source, false), source)
            var result = Privacy.cost(source, true)
            compare(result.averageDaily.cost,
                data.accepted ? {value: amount, currency: data.currency} : null)
            compare(result.averageDaily.tokens.value, amount)
            verify(JSON.stringify(result).indexOf("confidential") === -1)
            compare(JSON.stringify(source), before)
        }
    }

    function test_allHistoryPrivacyKeepsCurrencyValidationAcrossChartBound_data() {
        return [
            {tag: "charted", days: 30},
            {tag: "dense-average", days: 400},
            {tag: "sparse-average", days: 2500}
        ]
    }

    function test_allHistoryPrivacyKeepsCurrencyValidationAcrossChartBound(data) {
        var scan = new Date(Date.UTC(2026, 9, 21))
        var first = new Date(scan.getTime() - (data.days - 1) * 86400000)
        var payload = [{provider: "codex", reportingPeriod: "all",
            currencyCode: "confidential", updatedAt: scan.toISOString().slice(0, 10),
            totals: {totalCost: 100, totalTokens: 200},
            daily: [{date: first.toISOString().slice(0, 10), totalCost: 100, totalTokens: 200}]}]
        var response = CostResponse.response(JSON.stringify(payload), "", 30, 0)
        compare(response.outcome, "success")
        var source = response.costs.codex
        var result = Privacy.cost(source, true)
        compare(result.totals.cost, null)
        verify(result.daily.every(function(day) { return day.cost === null }))
        if (data.days > 365) {
            compare(source.averageDaily.cost.currency, "confidential")
            compare(source.averageDaily.cost.value, 100 / data.days)
            compare(result.averageDaily.cost, null)
            compare(result.averageDaily.tokens.value, 200 / data.days)
        } else {
            compare(result.averageDaily, null)
        }
    }

    function test_errorsAreHiddenOnlyWhileModeIsEnabled() {
        compare(Privacy.errorText("private@example.test failed", true, "Details hidden"), "Details hidden")
        compare(Privacy.errorText("", true, "Details hidden"), "")
        compare(Privacy.errorText("private@example.test failed", false, "Details hidden"), "private@example.test failed")
    }

    function test_providerCostKeepsOnlyTheBoundedQuotaFallback() {
        var values = [null, undefined, "40", -1, NaN, Infinity, false]
        for (var i = 0; i < values.length; i++) {
            compare(Privacy.provider({ providerCost: { percentUsed: values[i] } }, true, labels()).providerCost, null)
        }
        var inherited = Object.create({ percentUsed: 40 })
        compare(Privacy.provider({ providerCost: inherited }, true, labels()).providerCost, null)
        for (var percent of [0, 40, 100, 120]) {
            var source = { providerCost: { percentUsed: percent, title: "confidential", spendLine: "confidential" } }
            compare(Privacy.provider(source, true, labels()).providerCost, { percentUsed: Math.min(100, percent) })
            compare(source.providerCost.percentUsed, percent)
        }
    }

    function test_dailyAndPeriodModelsKeepAmountsAndIndependentCoverage() {
        var source = cost()
        source.modelsTruncated = true
        source.daily[0].models = source.models
        var before = JSON.stringify(source)
        var result = Privacy.cost(source, true)
        compare(result.modelsTruncated, true)
        compare(result.daily[0].modelsTruncated, false)
        compare(result.daily[0].models[0].tokens, 100)
        compare(result.daily[0].models[0].cost, 0)
        verify(JSON.stringify(result).indexOf("confidential") === -1)
        compare(JSON.stringify(source), before)
        source.daily[0].modelsTruncated = true
        compare(Privacy.cost(source, true).daily[0].modelsTruncated, true)
        while (source.daily[0].models.length < 9) source.daily[0].models.push(source.models[0])
        result = Privacy.cost(source, true)
        compare(result.daily[0].models.length, 6)
        verify(result.daily[0].modelsTruncated)
        result = Privacy.cost({ daily: [{ models: [] }, {}] }, true)
        compare(result.daily[0].models, [])
        compare(result.daily[0].modelsTruncated, false)
        compare(result.daily[1].models, [])
        compare(result.totals.tokens, null)
        compare(result.totals.inputTokens, null)
    }
}

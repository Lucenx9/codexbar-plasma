import QtQuick
import QtTest
import "../contents/ui/UsageCache.js" as Cache
import "../contents/ui/ProviderNormalizer.mjs" as Normalizer
import "../contents/ui/ProviderSnapshot.js" as ProviderSnapshot
import "../contents/ui/PopupHiddenRows.js" as PopupHiddenRows
import "../contents/ui/PanelDisplay.js" as PanelDisplay
import "../contents/ui/PrivacyPresentation.js" as Privacy

TestCase {
    name: "UsageCache"

    readonly property double nowMs: Date.parse("2026-09-09T12:00:00Z")
    readonly property string context: "0123456789abcdef0123456789abcdef"

    function snapshot(provider, percent, account) {
        var row = {
            lane: "primary",
            label: "Sensitive label",
            hasPercent: true,
            usedPercent: percent,
            leftPercent: 100 - percent,
            resetsAt: "2026-09-09T14:00:00Z",
            paceKnown: true,
            paceEtaSeconds: 60,
            pace: "Sensitive forecast"
        };
        return {
            provider: provider,
            account: account || "secret@example.test",
            rows: [row],
            primaryRow: row,
            error: "",
            title: "Private name",
            updatedAt: "2026-09-09T11:52:00Z",
            status: "Private incident",
            credits: 20,
            cwd: "/private/path",
            auth: "Bearer sensitive"
        };
    }

    function failed(provider, account) {
        return {
            provider: provider,
            account: account || "",
            rows: [],
            primaryRow: null,
            error: "Synthetic failure",
            updatedAt: ""
        };
    }

    function fresh() {
        return Cache.reconcile([], [snapshot("codex", 72), snapshot("claude", 28)], nowMs);
    }

    function test_restoreExclusionsStayBoundedAcrossChangingRosters() {
        var saved = Cache.encode(fresh(), context, nowMs);
        var first = Cache.restoreExclusions({}, [snapshot("codex", 0)], "");
        var roster = [];
        for (var i = 1; i < Normalizer.maximumProviderSnapshots; i++)
            roster.push(snapshot("provider-" + i, 0));
        var full = Cache.restoreExclusions(first, roster, "");
        compare(Cache.decode(saved, context, nowMs, full).map(function(item) { return item.provider }), ["claude"]);
        compare(Object.keys(first), ["codex"]);
        var overflow = Cache.restoreExclusions(full, [], "another");
        compare(Cache.decode(saved, context, nowMs, overflow), []);
        compare(Cache.decode(saved, context, nowMs, Cache.restoreExclusions(overflow, [], "")), []);
    }

    function test_invalidResetCannotBecomeValidThroughCache_data() {
        return [
            {tag: "impossible-day", reset: "2026-09-31T12:00:00Z"},
            {tag: "hour-overflow", reset: "2026-09-10T24:00:00Z"},
            {tag: "invalid-offset", reset: "2026-09-10T12:00:00+14:01"},
            {tag: "local-time", reset: "2026-09-10T12:00:00"},
            {tag: "date-only", reset: "2026-09-10"},
            {tag: "numeric-text", reset: "1"}
        ];
    }

    function test_invalidResetCannotBecomeValidThroughCache(data) {
        var live = fresh();
        live[0].rows[0].resetsAt = data.reset;
        var encoded = Cache.encode(live, context, nowMs);
        var saved = JSON.parse(encoded);
        compare(saved.snapshots[0].windows.primary.usedPercent, 72);
        compare(saved.snapshots[0].windows.primary.resetsAt, "");
        compare(live[0].rows[0].resetsAt, data.reset);

        // Older or edited cache records must not bypass the live validation.
        saved.snapshots[0].windows.primary.resetsAt = data.reset;
        var restored = Cache.decode(JSON.stringify(saved), context, nowMs);
        compare(restored[0].usage.primary.usedPercent, 72);
        compare(restored[0].usage.primary.resetsAt, "");
        compare(restored[1].usage.primary.usedPercent, 28);
    }

    function test_failureKeepsMeasurementTimeAndDoesNotMutateInputs() {
        var previous = fresh();
        var next = Cache.reconcile(previous, [failed("codex"), snapshot("claude", 45)], nowMs + 60000);
        compare(next[0].rows[0].usedPercent, 72);
        compare(next[0].lastGoodAtMs, nowMs - 480000);
        verify(next[0].usageStale);
        compare(next[0].error, "Synthetic failure");
        verify(!next[0].rows[0].paceKnown);
        compare(next[0].rows[0].paceEtaSeconds, 0);
        compare(next[0].primaryRow, next[0].rows[0]);
        verify(!previous[0].usageStale);
        verify(previous[0].rows[0].paceKnown);
        compare(next[1].rows[0].usedPercent, 45);
        verify(!next[1].usageStale);
        var retried = Cache.reconcile(next, [failed("codex")], nowMs + 120000);
        compare(retried[0].lastGoodAtMs, next[0].lastGoodAtMs);
        compare(retried.length, 1);
    }

    function test_recoveryAndMeasuredZeroReplaceOldData() {
        var stale = Cache.reconcile(fresh(), [failed("codex")], nowMs);
        var zero = Cache.reconcile(stale, [snapshot("codex", 0)], nowMs)[0];
        compare(zero.rows[0].usedPercent, 0);
        compare(zero.error, "");
        verify(!zero.usageStale);
        var empty = failed("codex");
        empty.error = "";
        compare(Cache.reconcile(stale, [empty], nowMs)[0].rows.length, 0);
        compare(Cache.reconcile(stale, [], nowMs).length, 0);
    }

    function test_accountMismatchAndFirstFailureCannotBorrowQuotas() {
        compare(Cache.reconcile(fresh(), [failed("codex", "other@example.test")], nowMs)[0].rows.length, 0);
        compare(Cache.reconcile([], [failed("codex")], nowMs)[0].rows.length, 0);
    }

    function test_failuresStopReusingExpiredMeasurements() {
        var previous = fresh();
        var deadline = previous[0].lastGoodAtMs + Cache.maximumAgeMs;
        var stale = Cache.reconcile(previous, [failed("codex")], deadline);
        verify(stale[0].usageStale);
        compare(Cache.expiredProviderIDs(stale, deadline), []);
        compare(Cache.expiredProviderIDs(stale, deadline + 1), ["codex"]);
        compare(Cache.expiredProviderIDs(stale, previous[0].lastGoodAtMs - 1), ["codex"]);
        compare(Cache.expiredProviderIDs(previous, deadline + 1), []);
        for (var items of [previous, stale]) {
            var expired = Cache.reconcile(items, [failed("codex")], deadline + 1)[0];
            compare(expired.rows.length, 0);
            compare(expired.lastGoodAtMs, 0);
            verify(!expired.usageStale);
            compare(expired.error, "Synthetic failure");
        }
    }

    function test_failedPayloadWithQuotasCannotReplaceLastSuccess() {
        var incoming = snapshot("codex", 0);
        incoming.error = "Synthetic failure";
        var result = Cache.reconcile(fresh(), [incoming], nowMs);
        verify(result[0].usageStale);
        compare(result[0].rows[0].usedPercent, 72);
    }

    function test_freshStatusSurvivesQuotaFailureAndExpiry() {
        var previous = fresh();
        var incoming = Object.assign(failed("codex"), {
            statusKnown: true, status: "New outage", statusSeverity: "major",
            statusIncidentKey: "incident-2", hasIncident: true,
            statusUrl: "https://status.openai.com/"
        });
        var retained = Cache.reconcile(previous, [incoming], nowMs)[0];
        verify(retained.usageStale && retained.statusKnown && retained.hasIncident);
        compare(retained.rows[0].usedPercent, 72);
        compare(retained.status, incoming.status);
        compare(retained.statusSeverity, incoming.statusSeverity);
        compare(retained.statusIncidentKey, incoming.statusIncidentKey);
        compare(retained.statusUrl, incoming.statusUrl);
        compare(previous[0].status, "Private incident");
        var unavailable = Cache.reconcile([retained], [failed("codex")], nowMs)[0];
        verify(!unavailable.statusKnown);
        // An unknown status must not keep showing the previous outage:
        // badges gate on hasIncident alone.
        compare(unavailable.status, "");
        compare(unavailable.statusSeverity, "");
        compare(unavailable.statusIncidentKey, "");
        verify(!unavailable.hasIncident);
        compare(unavailable.statusUrl, "");
        var expired = Cache.withCurrentStatus(failed("codex"), retained);
        verify(expired.statusKnown && expired.hasIncident);
        compare(expired.rows.length, 0);
        incoming.hasIncident = false;
        incoming.statusSeverity = "";
        incoming.statusIncidentKey = "";
        incoming.status = "Operational";
        var recovered = Cache.reconcile([unavailable], [incoming], nowMs)[0];
        verify(recovered.usageStale && recovered.statusKnown && !recovered.hasIncident);
        compare(recovered.status, "Operational");
        compare(recovered.statusSeverity, "");
        compare(recovered.statusIncidentKey, "");
    }

    function test_restoreRetainsMissingCachedProvidersAcrossPartialRefresh() {
        var previous = fresh();
        // Live refresh returned only codex (e.g. single-provider refresh or early startup response)
        var liveFresh = [snapshot("codex", 85)];
        var restored = Cache.restore(previous, liveFresh, nowMs);
        compare(restored.length, 2);
        compare(restored[0].provider, "codex");
        compare(restored[0].rows[0].usedPercent, 85);
        verify(!restored[0].usageStale);
        compare(restored[1].provider, "claude");
        compare(restored[1].rows[0].usedPercent, 28);
        verify(restored[1].usageStale);

        // When live has a failed provider and missing provider
        var liveFailed = [failed("codex")];
        var restoredFailed = Cache.restore(previous, liveFailed, nowMs);
        compare(restoredFailed.length, 2);
        compare(restoredFailed[0].provider, "codex");
        compare(restoredFailed[0].rows[0].usedPercent, 72);
        verify(restoredFailed[0].usageStale);
        compare(restoredFailed[1].provider, "claude");
        compare(restoredFailed[1].rows[0].usedPercent, 28);
        verify(restoredFailed[1].usageStale);

        // When live is empty, cached items are restored as stale
        var restoredEmpty = Cache.restore(previous, [], nowMs);
        compare(restoredEmpty.length, 2);
        compare(restoredEmpty[0].provider, "codex");
        verify(restoredEmpty[0].usageStale);
        compare(restoredEmpty[1].provider, "claude");
        verify(restoredEmpty[1].usageStale);

        // When cached is empty, live items are returned intact
        compare(Cache.restore([], liveFresh, nowMs), liveFresh);

        var persisted = Cache.decode(Cache.encode(restored, context, nowMs), context, nowMs);
        compare(persisted.length, 2);
        compare(persisted[0].usage.primary.usedPercent, 85);
        compare(persisted[1].usage.primary.usedPercent, 28);
        compare(restored[1].lastGoodAtMs, previous[1].lastGoodAtMs);
        verify(!previous[1].usageStale);
    }

    function test_restoreKeepsSuccessfulEmptyUsageAuthoritative() {
        var empty = failed("codex");
        empty.error = "";
        var restored = Cache.restore(fresh(), [empty, snapshot("claude", 0)], nowMs);
        compare(restored.length, 2);
        compare(restored[0].rows, []);
        verify(!restored[0].usageStale);
        compare(restored[1].rows[0].usedPercent, 0);
        verify(!restored[1].usageStale);
        var persisted = Cache.decode(Cache.encode(restored, context, nowMs), context, nowMs);
        compare(persisted.length, 1);
        compare(persisted[0].provider, "claude");
        compare(persisted[0].usage.primary.usedPercent, 0);
    }

    function test_liveDetailSeverityIsNotRetainedOrPersisted() {
        var item = snapshot("codex", 72);
        item.providerDetails = [{title: "Details", rows: [
            {label: "Private metric", value: "Private value", severity: "critical"}
        ]}];
        var live = Cache.reconcile([], [item], nowMs);
        compare(live[0].providerDetails[0].rows[0].severity, "critical");
        var encoded = Cache.encode(live, context, nowMs);
        verify(encoded.length > 0);
        verify(encoded.indexOf("severity") < 0);
        verify(encoded.indexOf("Private metric") < 0);
        var restored = Cache.decode(encoded, context, nowMs);
        verify(restored[0].usage.details === undefined);
        var stale = Cache.reconcile(live, [failed("codex")], nowMs + 60000);
        compare(stale[0].providerDetails, []);
        compare(live[0].providerDetails[0].rows[0].severity, "critical");
    }

    function test_extraLaneQuotasSurviveRestart() {
        var extra = {
            lane: "extra",
            label: "Sensitive extra",
            hasPercent: true,
            usedPercent: 90,
            leftPercent: 10,
            resetsAt: "2026-09-09T14:00:00Z",
            paceKnown: false,
            paceEtaSeconds: 0,
            pace: ""
        };
        var item = snapshot("codex", 72);
        item.rows.push(extra, Object.assign({}, extra, { usedPercent: 0 }));
        var encoded = Cache.encode(Cache.reconcile([], [item], nowMs), context, nowMs);
        verify(encoded.length > 0);
        var result = Cache.decode(encoded, context, nowMs);
        compare(result.length, 1);
        compare(result[0].usage.extraRateWindows.length, 2);
        compare(result[0].usage.extraRateWindows[0].window.usedPercent, 90);
        compare(result[0].usage.extraRateWindows[1].window.usedPercent, 0);
        compare(result[0].usage.primary.usedPercent, 72);
        var extraOnly = snapshot("claude", 28);
        extraOnly.rows = [extra];
        var extraEncoded = Cache.encode(Cache.reconcile([], [extraOnly], nowMs), context, nowMs);
        verify(extraEncoded.length > 0);
        compare(Cache.decode(extraEncoded, context, nowMs)[0].usage.extraRateWindows[0].window.usedPercent, 90);
        for (var secret of ["Sensitive extra"])
            verify(extraEncoded.indexOf(secret) < 0, secret);
    }

    // A hidden extra window is keyed by its CLI window ID; a restored quota
    // must keep that key or the row reappears until the next live refresh.
    function test_extraWindowIdSurvivesRestartForHiddenRows() {
        var live = ProviderSnapshot.normalize({ provider: "claude", usage: {
            updatedAt: "2026-09-09T11:52:00Z",
            extraRateWindows: [{ id: "weekly_opus", title: "Opus",
                window: { usedPercent: 40, resetsAt: "2026-09-10T00:00:00Z" } }]
        } }, nowMs);
        var liveKey = PopupHiddenRows.rowKey(live.rows[0]);
        compare(liveKey, "extra:weekly_opus");
        var encoded = Cache.encode(Cache.reconcile([], [live], nowMs), context, nowMs);
        verify(encoded.indexOf("Opus\"") < 0);
        var decoded = Cache.decode(encoded, context, nowMs);
        var restored = ProviderSnapshot.normalize(decoded[0], nowMs);
        compare(PopupHiddenRows.rowKey(restored.rows[0]), liveKey);
        compare(restored.rows[0].label, "weekly_opus");
    }

    function test_extraWindowsAreBoundedAndRebuiltWithoutProse() {
        var item = snapshot("codex", 72);
        var extra = Object.assign({}, item.rows[0], { lane: "extra" });
        item.rows = Array(Normalizer.maximumExtraRateWindows + 3).fill(extra);
        var encoded = Cache.encode(Cache.reconcile([], [item], nowMs), context, nowMs);
        var cache = JSON.parse(encoded);
        compare(cache.snapshots[0].windows.extraRateWindows.length, Normalizer.maximumExtraRateWindows);
        cache.snapshots[0].windows.extraRateWindows = [null, [], {window: {usedPercent: "90"}},
            {window: {usedPercent: 101}}, {title: "private title", id: "private id",
                window: {usedPercent: 0, auth: "private auth"}}];
        var decoded = Cache.decode(JSON.stringify(cache), context, nowMs);
        compare(decoded[0].usage.extraRateWindows, [{window: {usedPercent: 0, resetsAt: ""}}]);
        verify(JSON.stringify(decoded).indexOf("private") < 0);
        cache.snapshots[0].windows.extraRateWindows = Array(Normalizer.maximumExtraRateWindows + 3)
            .fill({window: {usedPercent: 90}});
        compare(Cache.decode(JSON.stringify(cache), context, nowMs)[0].usage.extraRateWindows.length,
            Normalizer.maximumExtraRateWindows);
        for (var malformed of [null, {}, "invalid", [null, {window: {usedPercent: -1}}]]) {
            cache.snapshots[0].windows.extraRateWindows = malformed;
            compare(Cache.decode(JSON.stringify(cache), context, nowMs).length, 0);
        }
    }

    function test_staleRetentionDropsSupplementalSections() {
        var item = snapshot("codex", 72);
        item.providerCost = { percentUsed: 32 };
        item.panelBudget = {used: 12, limit: 20, currency: "USD"};
        item.resetCredits = { availableCount: 2 };
        item.codexCreditLimit = { title: "t", used: 1, limit: 2, remaining: 1, usedPercent: 50, leftPercent: 50, resetsAt: "" };
        item.providerDetails = [{ title: "t", rows: [] }];
        var previous = Cache.reconcile([], [item], nowMs);
        var retained = Cache.reconcile(previous, [failed("codex")], nowMs)[0];
        verify(retained.usageStale);
        compare(retained.rows[0].usedPercent, 72);
        compare(retained.providerDetails.length, 0);
        verify(retained.usageDashboard === null);
        verify(retained.providerCost === null);
        compare(retained.panelBudget, null);
        verify(retained.resetCredits === null);
        verify(retained.tokenCost === null);
        verify(retained.codexCreditLimit === null);
        verify(retained.credits === null);
    }

    function test_retainedExhaustedQuotaDoesNotGainAutomaticPriority() {
        var item = snapshot("codex", 40);
        var secondary = Object.assign({}, item.rows[0], {lane: "secondary", usedPercent: 100, leftPercent: 0});
        item.rows.push(secondary);
        var live = Cache.reconcile([], [item], nowMs);
        compare(PanelDisplay.candidateRows(live[0].rows, "codex", null, "")[0].lane, "secondary");
        var retained = Cache.reconcile(live, [failed("codex")], nowMs)[0];
        compare(PanelDisplay.candidateRows(retained.rows, "codex", null, "")[0].lane, "primary");
        var privateRows = retained.rows.map(function(row) {return Privacy.quota(row, true, "Usage");});
        compare(PanelDisplay.candidateRows(privateRows, "codex", null, "")[0].lane, "primary");
        var restored = Cache.restore(live, [], nowMs);
        compare(PanelDisplay.candidateRows(restored[0].rows, "codex", null, "")[0].lane, "primary");
        var merged = Cache.restore(live, [snapshot("claude", 20)], nowMs);
        compare(PanelDisplay.candidateRows(merged[1].rows, "codex", null, "")[0].lane, "primary");
        var fresh = Cache.reconcile([retained], [item], nowMs + 1000);
        compare(PanelDisplay.candidateRows(fresh[0].rows, "codex", null, "")[0].lane, "secondary");
    }

    function test_ancientMeasurementCannotStampFresh() {
        var item = snapshot("codex", 72);
        item.updatedAt = "2026-09-07T11:00:00Z";
        item.tokenCost = { totals: { cost: 12 } };
        item.providerDetails = [{ title: "Old details", rows: [] }];
        var result = Cache.reconcile([], [item], nowMs)[0];
        verify(result.usageStale);
        compare(result.lastGoodAtMs, Date.parse("2026-09-07T11:00:00Z"));
        verify(result.tokenCost === null);
        compare(result.providerDetails, []);
        compare(item.tokenCost.totals.cost, 12);
        var measuredZero = snapshot("codex", 0);
        measuredZero.updatedAt = item.updatedAt;
        var oldZero = Cache.reconcile([], [measuredZero], nowMs)[0];
        verify(oldZero.usageStale);
        compare(oldZero.rows[0].usedPercent, 0);
        var missing = snapshot("claude", 28);
        missing.updatedAt = "";
        var fallback = Cache.reconcile([], [missing], nowMs)[0];
        verify(!fallback.usageStale);
        compare(fallback.lastGoodAtMs, nowMs);
    }

    function test_oldTimestampWithoutMeasuredQuotas_data() {
        return [
            { tag: "empty", rows: [], credits: null, details: [] },
            { tag: "credits", rows: [], credits: 12, details: [] },
            { tag: "zero-credits", rows: [], credits: 0, details: [] },
            { tag: "unknown-quota", rows: [{lane: "primary", hasPercent: false}], credits: null,
                details: [{title: "Current details", rows: []}] }
        ];
    }

    function test_oldTimestampWithoutMeasuredQuotas(data) {
        var incoming = snapshot("codex", 72);
        incoming.updatedAt = "2026-09-07T11:00:00Z";
        incoming.rows = data.rows;
        incoming.primaryRow = data.rows[0] || null;
        incoming.credits = data.credits;
        incoming.providerDetails = data.details;
        for (var previous of [[], fresh(), Cache.reconcile(fresh(), [failed("codex")], nowMs)]) {
            var result = Cache.reconcile(previous, [incoming], nowMs);
            verify(!result[0].usageStale);
            compare(result[0].lastGoodAtMs, nowMs);
            compare(result[0].rows, data.rows);
            compare(result[0].credits, data.credits);
            compare(result[0].providerDetails, data.details);
            compare(result[0].error, "");
            compare(Cache.expiredProviderIDs(result, nowMs + 60000), []);
            compare(Cache.encode(result, context, nowMs), "");
        }
    }

    function test_futureLiveMeasurementsUseReceiptTime() {
        for (var skew of [1, 60000, Cache.maximumAgeMs + 1]) {
            var item = snapshot("codex", 72);
            item.updatedAt = new Date(nowMs + skew).toISOString();
            var result = Cache.reconcile([], [item], nowMs);
            verify(!result[0].usageStale);
            compare(result[0].lastGoodAtMs, nowMs);
            compare(Cache.expiredProviderIDs(result, nowMs + 60000), []);
            var retained = Cache.reconcile(result, [failed("codex")], nowMs + 60000);
            verify(retained[0].usageStale);
            compare(retained[0].lastGoodAtMs, nowMs);
            compare(retained[0].rows[0].usedPercent, 72);
            compare(Cache.decode(Cache.encode(result, context, nowMs), context, nowMs)[0].usage.updatedAt,
                new Date(nowMs).toISOString());
        }
    }

    function test_receiptFallbackPreservesCachedMeasurementAge() {
        var receivedAtMs = nowMs - 60000;
        for (var updatedAt of ["", "invalid", "2026-02-30T11:00:00Z",
                "2026-09-08T24:00:00Z", new Date(receivedAtMs + 1).toISOString()]) {
            var item = snapshot("codex", 0);
            item.updatedAt = updatedAt;
            item.usageReceivedAtMs = receivedAtMs;
            var before = JSON.stringify(item);
            var result = Cache.reconcile([], [item], nowMs);
            verify(!result[0].usageStale, updatedAt);
            compare(result[0].lastGoodAtMs, receivedAtMs, updatedAt);
            var deadline = receivedAtMs + Cache.maximumAgeMs;
            var expired = Cache.reconcile([], [item], deadline + 1);
            verify(expired[0].usageStale);
            compare(expired[0].lastGoodAtMs, receivedAtMs);
            verify(!expired[0].rows[0].paceKnown);
            compare(Cache.expiredProviderIDs(expired, deadline + 1), ["codex"]);
            compare(Cache.decode(Cache.encode(result, context, nowMs), context, deadline + 1), []);
            compare(JSON.stringify(item), before);
        }
        for (var receipt of [undefined, null, "123", NaN, Infinity, -1, 0, nowMs + 1]) {
            var unknown = snapshot("codex", 0);
            unknown.updatedAt = "";
            unknown.usageReceivedAtMs = receipt;
            compare(Cache.reconcile([], [unknown], nowMs)[0].lastGoodAtMs, nowMs);
        }
        var dated = snapshot("codex", 0);
        dated.usageReceivedAtMs = receivedAtMs;
        compare(Cache.reconcile([], [dated], nowMs)[0].lastGoodAtMs, Date.parse(dated.updatedAt));
    }

    function test_fractionalMeasurementKeepsTheOriginalRetentionDeadline() {
        var item = snapshot("codex", 72);
        item.updatedAt = "2026-09-08T13:59:59.999999999+02:00";
        var lastGoodAtMs = nowMs - Cache.maximumAgeMs - 1;
        var reconciled = Cache.reconcile([], [item], nowMs - 1);
        compare(reconciled[0].lastGoodAtMs, lastGoodAtMs);
        verify(!reconciled[0].usageStale);
        var encoded = Cache.encode(reconciled, context, nowMs - 1);
        compare(Cache.decode(encoded, context, nowMs - 1)[0].usage.primary.usedPercent, 72);
        compare(Cache.decode(encoded, context, nowMs), []);
        compare(Cache.reconcile(reconciled, [failed("codex")], nowMs)[0].rows.length, 0);
    }

    function test_redactedRoundTripAndContextIsolation() {
        var encoded = Cache.encode(fresh(), context, nowMs);
        for (var secret of ["secret@", "Sensitive", "Private", "Bearer", "/private", "credits", "account"])
            verify(encoded.indexOf(secret) < 0, secret);
        var result = Cache.decode(encoded, context, nowMs);
        compare(result.length, 2);
        compare(result[0].provider, "codex");
        compare(result[0].usage.primary.usedPercent, 72);
        compare(result[0].usage.updatedAt, "2026-09-09T11:52:00.000Z");
        compare(result[0].usage.primary.resetsAt, "2026-09-09T14:00:00.000Z");
        compare(Cache.decode(encoded, "fedcba9876543210fedcba9876543210", nowMs).length, 0);
        compare(Cache.decode(encoded, "", nowMs).length, 0);
        compare(Cache.encode(fresh(), "", nowMs), "");
    }

    function test_expiredFutureAndInvalidTimestampsDoNotRestore() {
        var encoded = JSON.parse(Cache.encode(fresh(), context, nowMs));
        for (var value of [nowMs - Cache.maximumAgeMs - 1, nowMs + 1, 0, -1, "123", null]) {
            encoded.snapshots.forEach(function (item) {
                item.measuredAt = value;
            });
            compare(Cache.decode(JSON.stringify(encoded), context, nowMs).length, 0);
        }
        encoded.snapshots[0].measuredAt = nowMs - Cache.maximumAgeMs;
        compare(Cache.decode(JSON.stringify(encoded), context, nowMs).length, 1);
    }

    function test_corruptOversizedAndUnknownVersionCachesAreIgnored() {
        for (var raw of ["", "{", "null", "[]", "true", "42", Array(Cache.maximumBytes + 2).join("x")])
            compare(Cache.decode(raw, context, nowMs).length, 0);
        var value = JSON.parse(Cache.encode(fresh(), context, nowMs));
        value.version = 2;
        compare(Cache.decode(JSON.stringify(value), context, nowMs).length, 0);
        value.version = 1;
        value.snapshots = Array(Cache.maximumEntries + 1).fill(value.snapshots[0]);
        compare(Cache.decode(JSON.stringify(value), context, nowMs).length, 0);
    }

    function test_restorationRebuildsOnlyValidQuotaFields() {
        var value = JSON.parse(Cache.encode(fresh(), context, nowMs));
        var item = value.snapshots[0];
        item.account = "must not survive";
        item.windows.primary.auth = "must not survive";
        item.windows.primary.resetsAt = "not a timestamp";
        item.windows.secondary = {
            usedPercent: 0
        };
        item.windows.tertiary = {
            usedPercent: "75"
        };
        item.windows.extra = {
            usedPercent: 90,
            label: "must not survive"
        };
        value.snapshots.push(item);
        value.snapshots.push({
            provider: "__proto__",
            measuredAt: nowMs,
            windows: item.windows
        });
        var result = Cache.decode(JSON.stringify(value), context, nowMs);
        compare(result.length, 2);
        compare(result[0].usage.primary.resetsAt, "");
        compare(result[0].usage.secondary.usedPercent, 0);
        verify(result[0].usage.tertiary === undefined);
        verify(JSON.stringify(result).indexOf("must not survive") < 0);
        for (var percent of [-1, 101, null, "0"]) {
            item.windows.primary.usedPercent = percent;
            verify(Cache.decode(JSON.stringify(value), context, nowMs)[0].usage.primary === undefined);
        }
    }

    function test_persistenceHasBoundedProviderCountAndNoArbitraryLanes() {
        var items = [];
        for (var i = 0; i < Cache.maximumEntries + 10; i++)
            items.push(snapshot("future-provider-" + i, 0));
        var encoded = Cache.encode(Cache.reconcile([], items, nowMs), context, nowMs);
        verify(encoded.length < Cache.maximumBytes);
        compare(Cache.decode(encoded, context, nowMs).length, Cache.maximumEntries);
    }

    function test_byteLimitAppliesBeforeSavingAndCountsUtf8OnRead() {
        var oversized = snapshot(Array(Cache.maximumBytes + 1).join("x"), 72);
        compare(Cache.encode(Cache.reconcile([], [oversized], nowMs), context, nowMs), "");
        var cache = JSON.parse(Cache.encode(fresh(), context, nowMs));
        cache.ignored = Array(Cache.maximumBytes / 2).join("界");
        var raw = JSON.stringify(cache);
        verify(raw.length < Cache.maximumBytes);
        compare(Cache.decode(raw, context, nowMs).length, 0);
        var unicode = Cache.reconcile([], [snapshot("future-界", 72)], nowMs);
        compare(Cache.decode(Cache.encode(unicode, context, nowMs), context, nowMs)[0].provider, "future-界");
    }

    function test_stopsAtFirstOverflowEvenWhenLaterQuotaWouldFit() {
        var items = [];
        for (var i = 0; i < Cache.maximumEntries; i++) {
            var item = snapshot("future-provider-" + i, 42);
            item.lastGoodAtMs = nowMs;
            for (var j = 1; j < 27; j++) {
                item.rows.push(Object.assign({}, item.primaryRow, {
                    lane: j === 1 ? "secondary" : j === 2 ? "tertiary" : "extra",
                    windowId: String(j).padStart(64, "x")
                }));
            }
            items.push(item);
        }
        // Seventeen snapshots fit. The eighteenth ends the prefix, so even
        // reading a smaller nineteenth snapshot would be wasted work.
        var smaller = fresh()[0];
        var visitedTail = false;
        Object.defineProperty(items, "18", { get: function() {
            visitedTail = true;
            return smaller;
        }});
        var encoded = Cache.encode(items, context, nowMs);
        verify(!visitedTail);
        compare(encoded.length, 62248);
        compare(Cache.decode(encoded, context, nowMs).map(item => item.provider),
            items.slice(0, 17).map(item => item.provider));
    }

    function test_exactUtf8BudgetIncludesDelimitersAndEscapedText() {
        var items = fresh();
        items[0].provider = 'a"\\é界\ud83d\ude80';
        items[0].dataConfidence = "exact";
        var saved = items.map(item => ({
            provider: item.provider, measuredAt: item.lastGoodAtMs,
            windows: { primary: { usedPercent: item.primaryRow.usedPercent, resetsAt: "2026-09-09T14:00:00.000Z" } }
        }));
        saved[0].dataConfidence = "exact";
        var cache = { version: 1, context: context, snapshots: saved };
        // é, 界 and the surrogate pair need 1, 2 and 2 additional UTF-8 bytes.
        items[1].provider += "x".repeat(Cache.maximumBytes - JSON.stringify(cache).length - 5);
        saved[1].provider = items[1].provider;
        var skipped = fresh();
        skipped[0].provider = "expired";
        skipped[0].lastGoodAtMs = 0;
        skipped[1].rows[0].usedPercent = 101;
        var input = [skipped[0], items[0], skipped[1], fresh()[0], items[1]];
        var accounts = { codex: "private" };
        verify(Cache.encode(input, context, nowMs, accounts) === JSON.stringify(cache));
        items[1].provider += "x";
        saved.pop();
        compare(Cache.encode(input, context, nowMs, accounts), JSON.stringify(cache));
    }

    function test_unpairedSurrogatesRespectEngineJsonEscaping() {
        var items = fresh();
        var prefix = Cache.encode([items[0]], context, nowMs);
        for (var unit of ["\ud800", "\udc00"]) {
            items[1].provider = "future-" + unit;
            // Some engines escape lone surrogates. Only raw ones invalidate UTF-8.
            var escaped = JSON.stringify(unit).indexOf(unit) < 0;
            var encoded = Cache.encode(items, context, nowMs);
            if (escaped)
                compare(JSON.parse(encoded).snapshots[1].provider, items[1].provider);
            else
                compare(encoded, prefix);
            compare(Cache.decode(prefix.replace("{", '{"ignored":"' + unit + '",'), context, nowMs), []);
        }
    }
}

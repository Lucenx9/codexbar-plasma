.pragma library
.import "Guards.js" as Guards
.import "ProviderNormalizer.mjs" as Normalizer
.import "UsageDetails.js" as UsageDetails
.import "LegacyUsageDashboard.js" as LegacyUsageDashboard
.import "PacePresentation.js" as PacePresentation
.import "SafeText.mjs" as SafeText
.import "SubscriptionDates.mjs" as SubscriptionDates

function message(value) {
    return SafeText.cliMessage(SafeText.stripLoaderDiagnostics(value), SafeText.maximumCliMessageLength);
}

// Every later reader of the stored `resetsAt` parses it as a date string: the
// live countdown, the panel "resets within" rule, and absolute formatting. A
// numeric CLI date is epoch milliseconds, whose digits Date.parse cannot read,
// so it is stored in its ISO form instead.
function usableEpochMs(value) {
    return typeof value === "number" && isFinite(value) && Math.abs(value) <= 8640000000000000;
}

function resetsAtText(value) {
    if (typeof value === "number") {
        return usableEpochMs(value) ? new Date(value).toISOString() : "";
    }
    return Normalizer.boundedDisplayText(value === undefined || value === null ? "" : value, 128);
}

function windowSnapshot(window, pace, usageKnown, lane, label, receivedAtMs, confidence) {
    var presentDetails = Normalizer.canPresentQuotaDetails({dataConfidence: confidence});
    if (!presentDetails) {
        pace = null;
    }
    var result = Normalizer.rateWindowMetrics(window, pace, usageKnown);
    if (result === null) {
        return null;
    }
    result.dataConfidence = confidence;
    result.lane = lane;
    result.label = label;
    result.paceObservedAtMs = receivedAtMs;
    result.resetsAt = resetsAtText(window.resetsAt);
    result.resetDescription = Normalizer.boundedDisplayText(window.resetDescription || "", 500);
    // Initial reset formatting accepts numeric dates; the stored reset label
    // continues to use the bounded CLI text, as it does for live quota rows.
    // A number Date cannot read is dropped: it would otherwise render as raw
    // digits in the quota row instead of the empty reset.
    result.resetValue = usableEpochMs(window.resetsAt) ? window.resetsAt
        : (typeof window.resetsAt === "string" ? Normalizer.boundedDisplayText(window.resetsAt, 500) : "");
    result.paceParts = PacePresentation.summaryParts(pace);
    if (!presentDetails) {
        result.resetsAt = "";
        result.resetDescription = "";
        result.resetValue = "";
    }
    return result;
}

// The CLI's English title for a usage lane, such as llmman's "Memory". QML uses
// it only where its localized table has no entry for the provider.
function cliLaneLabel(labels, lane) {
    if (!Guards.hasOwnKey(labels, lane) || typeof labels[lane] !== "string") {
        return null;
    }
    var label = Normalizer.boundedDisplayText(labels[lane].trim(), 60);
    return label.length > 0 ? label : null;
}

function costFields(cost) {
    if (!Normalizer.isCliRecord(cost)) {
        return null;
    }
    var limit = Normalizer.ownField(cost, "limit");
    var result = {
        used: Normalizer.strictFiniteNumber(cost.used),
        limit: limit == null ? null : Normalizer.strictFiniteNumber(limit),
        personalUsed: Normalizer.strictFiniteNumber(cost.personalUsed),
        currencyCode: typeof cost.currencyCode === "string"
            ? Normalizer.boundedDisplayText(cost.currencyCode, 12) : "",
        period: cost.period ? Normalizer.boundedDisplayText(cost.period, 120) : null
    };
    if (Guards.hasOwnKey(cost, "balance")) {
        result.balance = Number.isFinite(cost.balance) && cost.balance >= 0 ? cost.balance : null;
    }
    return result;
}

function creditBalance(credits) {
    // Codex emits a placeholder zero when only a cap or credit availability is known.
    var readStatus = Normalizer.ownField(credits, "balanceReadSucceeded");
    if (readStatus !== undefined && readStatus !== true) {
        return null;
    }
    var remaining = Normalizer.strictFiniteNumber(Normalizer.ownField(credits, "remaining"));
    return isFinite(remaining) ? remaining : null;
}

// The current CLI projects usable inventory at observation time. Its raw
// legacy aggregate can still include expired credits, so only field absence
// permits the older fallback, never a reported zero or malformed summary.
function resetCreditSnapshot(providerID, item, usage) {
    var current = Guards.hasOwnKey(item, "resetCredits");
    if (current && providerID !== "codex") {
        return null;
    }
    var record = current ? item.resetCredits : usage.codexResetCredits;
    var field = current ? "available" : "availableCount";
    if (!Normalizer.isCliRecord(record) || !Guards.hasOwnKey(record, field)) {
        return null;
    }
    var count = current ? record[field] : Normalizer.strictFiniteNumber(record[field]);
    if (!current) {
        return count > 0 ? {availableCount: count} : null;
    }
    return typeof count === "number" && isFinite(count) && count > 0
        && Math.floor(count) === count && count <= Number.MAX_SAFE_INTEGER
        ? {availableCount: count} : null;
}

var quotaLanes = ["primary", "secondary", "tertiary"];

function hasQuotaWindows(usage) {
    var extras = usage.extraRateWindows;
    if (extras != null && !Array.isArray(extras)) return true;
    if (extras && extras.length > 0) return true;
    return quotaLanes.some(function(lane) { return usage[lane] != null; });
}

// A reply that offered windows but produced no rows must not clear the last
// quota or mask a healthy duplicate. One usable row still wins over bad siblings.
function recordFailed(item, rows) {
    if (item.error != null) return true;
    if (item.usage == null || rows.length > 0) return false;
    return !Normalizer.isCliRecord(item.usage) || hasQuotaWindows(item.usage);
}

// Only snapshots can supply an accountKey. Derive it from the CLI fields
// before any display truncation, whitespace folding or redaction.
function accountIdentity(item) {
    var usage = Normalizer.isCliRecord(item.usage) ? item.usage : {};
    var identity = Normalizer.isCliRecord(usage.identity) ? usage.identity : {};
    return {
        account: Normalizer.firstValidAccountIdentity([item.account, identity.accountEmail, usage.accountEmail]),
        organization: Normalizer.firstValidAccountIdentity([identity.accountOrganization, usage.accountOrganization]),
        loginMethod: Normalizer.firstValidAccountIdentity([identity.loginMethod, usage.loginMethod])
    };
}

// Shared by usage refreshes and account discovery. Only bounded semantic data
// survives; QML adds localized labels, provider links, and the current costs.
function normalize(item, receivedAtMs) {
    if (!Normalizer.isCliRecord(item)) {
        return null;
    }
    var providerID = Normalizer.providerSnapshotKey(item.provider || "unknown") || "unknown";
    var usage = Normalizer.isCliRecord(item.usage) ? item.usage : {};
    var confidence = Normalizer.usageConfidenceField(usage);
    var pace = Normalizer.isCliRecord(item.pace) ? item.pace : {};
    var laneLabels = Normalizer.isCliRecord(item.rateWindowLabels) ? item.rateWindowLabels : {};
    var rows = [];
    for (var i = 0; i < quotaLanes.length; i++) {
        var lane = quotaLanes[i];
        var row = windowSnapshot(usage[lane], pace[lane], true, lane, null, receivedAtMs, confidence);
        if (row) {
            row.cliLabel = cliLaneLabel(laneLabels, lane);
            rows.push(row);
        }
    }
    var extras = Array.isArray(usage.extraRateWindows) ? usage.extraRateWindows : [];
    for (var j = 0; j < Math.min(extras.length, Normalizer.maximumExtraRateWindows); j++) {
        var extra = extras[j];
        if (Normalizer.isCliRecord(extra) && Normalizer.isCliRecord(extra.window)) {
            var label = extra.title || extra.id;
            var extraRow = windowSnapshot(extra.window, null, extra.usageKnown !== false, "extra",
                label ? Normalizer.boundedDisplayText(label, 120) : null, receivedAtMs, confidence);
            if (extraRow) {
                extraRow.windowId = Normalizer.extraWindowID(extra.id);
                rows.push(extraRow);
            }
        }
    }
    var identity = accountIdentity(item);
    var error = Normalizer.isCliRecord(item.error) ? item.error : null;
    var commandFailed = recordFailed(item, rows);
    var errorMessage = error ? message(Normalizer.safeScalarText(error.message)) : "";
    var status = Normalizer.isCliRecord(item.status) ? item.status : null;
    var credits = Normalizer.isCliRecord(item.credits) ? item.credits : null;
    var codexCreditLimit = Normalizer.normalizeCodexCreditLimit(providerID,
        credits && Guards.hasOwnKey(credits, "codexCreditLimit") ? credits.codexCreditLimit : null);
    var providerDetails = UsageDetails.normalizeSections(usage.details);
    var dashboard = providerDetails.length > 0 ? null : LegacyUsageDashboard.normalize(usage, item);
    var subscriptionDates = SubscriptionDates.normalize(usage);
    var hasSupplementalUsage = providerDetails.length > 0 || dashboard !== null || codexCreditLimit !== null
        || subscriptionDates.length > 0;
    var placeholder = "";
    if (rows.length === 0 && !hasSupplementalUsage && (!commandFailed || errorMessage === "Found sessions, but no rate limit events yet.")) {
        var hasIdentity = Normalizer.accountLabel(identity).length > 0;
        placeholder = ["antigravity", "doubao", "codex"].indexOf(providerID) >= 0 && hasIdentity
            && !usage.primary && !usage.secondary && !usage.tertiary ? "limitsUnavailable" : "noUsage";
    }
    var displayName = null;
    for (var candidate of [item.displayName, item.title]) {
        if ((typeof candidate === "string" || typeof candidate === "number" || typeof candidate === "boolean") && candidate) {
            var candidateText = Normalizer.boundedDisplayText(candidate, 120);
            if (candidateText.length > 0) {
                displayName = candidateText;
                break;
            }
        }
    }
    return {
        provider: providerID, displayName: displayName, dataConfidence: confidence,
        source: Normalizer.boundedDisplayText(item.source || "", 120),
        version: Normalizer.boundedDisplayText(item.version || "", 120),
        account: Normalizer.boundedDisplayText(identity.account, 256),
        organization: Normalizer.boundedDisplayText(identity.organization, 256),
        loginMethod: Normalizer.boundedDisplayText(identity.loginMethod, 120),
        planMethod: Normalizer.boundedDisplayText(identity.loginMethod, Normalizer.maximumAccountIdentityLength),
        accountKey: Normalizer.accountKey(identity),
        rows: rows, providerDetails: providerDetails, usageDashboard: dashboard,
        subscriptionDates: subscriptionDates,
        providerCost: costFields(usage.providerCost),
        resetCredits: resetCreditSnapshot(providerID, item, usage),
        codexCreditLimit: codexCreditLimit,
        credits: creditBalance(credits),
        statusRecord: status ? {indicator: Normalizer.boundedDisplayText(Normalizer.safeScalarText(status.indicator), 500),
            description: Normalizer.boundedDisplayText(Normalizer.safeScalarText(status.description).trim(), 500)} : null,
        statusUrl: status ? Normalizer.boundedDisplayText(status.url || "", 4096) : "",
        statusSeverity: Normalizer.statusSeverity(status),
        statusIncidentKey: Normalizer.boundedDisplayText(Normalizer.statusIncidentKey(status), 128),
        commandFailed: commandFailed, error: errorMessage, placeholder: placeholder,
        usageReceivedAtMs: receivedAtMs,
        updatedAt: Normalizer.boundedDisplayText(usage.updatedAt || (credits && rows.length === 0 ? credits.updatedAt : ""), 128)
    };
}

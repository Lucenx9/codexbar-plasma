.pragma library
.import "ProviderNormalizer.mjs" as Normalizer
.import "Guards.js" as Guards
.import "SubscriptionDates.mjs" as SubscriptionDates

// Builds the only data AI Insights may send: an explicit allowlist of
// numeric facts and deterministic signals over already-normalized provider
// snapshots. Nothing is copied wholesale, so account identities, CLI prose,
// labels, projects, paths, and model names can never reach the request.

var maximumProviders = 8
var maximumQuotas = 4
var maximumSignals = 12
var comparisonDays = 7
var changeSignalPercent = 25
var providerPattern = new RegExp("^[a-z0-9][a-z0-9._-]{0,63}$")
var lanes = ["primary", "secondary", "tertiary", "extra"]
var severities = ["minor", "major", "critical", "maintenance"]

function field(record, key) {
    return record && typeof record === "object" && Guards.hasOwnKey(record, key) ? record[key] : undefined
}

function hours(ms) {
    var value = ms / 3600000
    return value < 10 ? Math.round(value * 10) / 10 : Math.round(value)
}

function quota(row, nowMs) {
    if (!Normalizer.authoritativeQuota(row) || field(row, "hasPercent") !== true || !Guards.isFiniteNumber(field(row, "usedPercent"))) {
        return null
    }
    var result = {
        window: lanes.indexOf(field(row, "lane")) >= 0 ? row.lane : "extra",
        usedPercent: Math.max(0, Math.min(100, row.usedPercent))
    }
    var minutes = field(row, "windowMinutes")
    if (Guards.isFiniteNumber(minutes) && minutes > 0) {
        result.windowHours = hours(minutes * 60000)
    }
    var reset = SubscriptionDates.date(field(row, "resetsAt"), false, "reset")
    if (reset && reset.timestampMs > nowMs) {
        result.resetsInHours = hours(reset.timestampMs - nowMs)
    }
    // Forecasts come from the CLI pace record; nothing is extrapolated here.
    if (field(row, "paceKnown") === true) {
        var eta = field(row, "paceEtaSeconds")
        // The ETA is a duration observed with one usage snapshot, so advance
        // it from that observation like the panel countdown. Without an
        // observation time the raw value is the only data available.
        var observedAt = field(row, "paceObservedAtMs")
        if (Guards.isFiniteNumber(eta) && Guards.isFiniteNumber(observedAt) && observedAt > 0 && observedAt <= nowMs) {
            eta = Math.max(0, eta - (nowMs - observedAt) / 1000)
        }
        if (field(row, "paceOnTop") === false && Guards.isFiniteNumber(eta) && eta > 0) {
            result.forecast = "runsOutBeforeReset"
            result.runsOutInHours = hours(eta * 1000)
        } else if (field(row, "paceOnTop") !== false) {
            result.forecast = "lastsUntilReset"
        }
    }
    var expected = field(row, "pacePercent")
    if (Guards.isFiniteNumber(expected) && expected >= 0) {
        result.expectedUsedPercentNow = Math.round(Math.min(100, expected))
    }
    return result
}

function dateKey(date) {
    var month = date.getMonth() + 1
    var day = date.getDate()
    return date.getFullYear() + "-" + (month < 10 ? "0" : "") + month + "-" + (day < 10 ? "0" : "") + day
}

function historyDates(daily) {
    var byDate = ({})
    for (var i = 0; i < daily.length && i < 400; i++) {
        var label = field(daily[i], "label")
        if (typeof label === "string" && /^\d{4}-\d{2}-\d{2}$/.test(label) && !Guards.isUnsafeObjectKey(label)) {
            // The row limit can preserve a duplicate date as an explicit marker.
            byDate[label] = Guards.hasOwnKey(byDate, label) || field(daily[i], "ambiguousDate") === true
                ? null : daily[i]
        }
    }
    return byDate
}

function periodTotals(byDate, now, metric) {
    var sums = [0, 0]
    var incomplete = false
    for (var offset = 1; offset <= comparisonDays * 2; offset++) {
        // Construct at local noon so a spring-forward transition at 00:00
        // cannot roll the calendar day back into the previous date.
        var day = new Date(now.getFullYear(), now.getMonth(), now.getDate() - offset, 12)
        var record = Guards.hasOwnKey(byDate, dateKey(day)) ? byDate[dateKey(day)] : null
        var value = field(record, metric)
        if (!Guards.isFiniteNumber(value) || value < 0) {
            return null
        }
        var slot = offset <= comparisonDays ? 0 : 1
        var next = sums[slot] + value
        // Two finite values can still overflow; that total is unknown.
        if (!Guards.isFiniteNumber(next)) {
            return null
        }
        sums[slot] = next
        incomplete = incomplete || (Guards.isFiniteNumber(field(record, "incompleteRequests")) && record.incompleteRequests > 0)
    }
    return {sums: sums, incomplete: incomplete}
}

// Scaling first keeps exact half points such as 29/200 (14.5%). Divide
// first only when the intermediate product would overflow.
function scaledRatio(amount, previous, scale) {
    var scaled = amount * scale
    return Guards.isFiniteNumber(scaled) ? scaled / previous : amount / previous * scale
}

function roundTokenRatio(amount, previous, scale, ratio) {
    if (!Number.isSafeInteger(amount) || !Number.isSafeInteger(previous)) return Math.round(ratio)
    // Compare against the half point in whole tokens. Split the denominator
    // before multiplying so that scaling a large count cannot erase a token.
    var lower = Math.floor(ratio)
    var numerator = 2 * lower + 1
    var divisor = 2 * scale
    var remainder = previous % divisor
    var cutoff = (previous - remainder) / divisor * numerator + Math.ceil(remainder * numerator / divisor)
    return amount >= cutoff ? lower + 1 : lower
}

function roundedChange(amount, previous, scale, relativeTolerance) {
    var ratio = scaledRatio(amount, previous, scale)
    if (relativeTolerance === 0 && scale > 1) return roundTokenRatio(amount, previous, scale, ratio)
    // At extreme ratios the error bound can exceed a whole display unit.
    var margin = relativeTolerance * scale
    return Math.round(margin < 0.5 ? ratio + margin : ratio)
}

function changeMultiple(current, previous, relativeTolerance) {
    var scale = current / previous < 10 ? 10 : 1
    return roundedChange(current, previous, scale, relativeTolerance) / scale
}

function periodChange(current, previous, isSpend, providerCount = 1) {
    if (!(previous > 0)) return null
    var delta = current - previous
    var percent = scaledRatio(delta, previous, 100)
    if (!Guards.isFiniteNumber(percent)) return null
    // Include rounding from the daily spend sums and from combining provider
    // totals. Token comparisons use no decimal tolerance.
    var tolerance = isSpend
        ? Math.max(current, previous) * Number.EPSILON * (comparisonDays + providerCount - 1)
        : 0
    var relativeTolerance = tolerance / previous
    var significantChange = Math.abs(delta / previous) >= changeSignalPercent / 100 - relativeTolerance
    if (current <= previous * 4 + tolerance) {
        var rounded = roundedChange(delta, previous, 100, relativeTolerance)
        var value = !significantChange && Math.abs(rounded) === changeSignalPercent ? percent : rounded
        return {key: "changePercent", value: value, significantChange: significantChange}
    }
    // Keep one precomputed form; small models otherwise confuse multiples and percentages.
    return {key: "changeMultiple", value: changeMultiple(current, previous, relativeTolerance), significantChange: true}
}

function periodComparison(totals, metric) {
    var result = {last7Days: totals.sums[0], previous7Days: totals.sums[1]}
    var change = periodChange(totals.sums[0], totals.sums[1], metric === "cost")
    if (change) {
        result[change.key] = change.value
        result.significantChange = change.significantChange
    }
    if (totals.incomplete) result.incomplete = true
    return result
}

// Two complete, adjacent seven-day periods ending yesterday, or nothing. Today
// is partial and a missing or unknown day would make the comparison invented.
// After a clock rollback even a scan from tomorrow can contain today's row.
// Legacy snapshots without a scan date still rely on that row alone.
function periods(tokenCost, nowMs, metric) {
    var daily = field(tokenCost, "daily")
    if (!Array.isArray(daily) || field(tokenCost, "historyCoverageEstablished") === false) return null
    var now = new Date(nowMs)
    var today = dateKey(now)
    var scanDay = field(tokenCost, "scanDay")
    if (scanDay && scanDay !== today) return null
    var byDate = historyDates(daily)
    if (!Guards.hasOwnKey(byDate, today) || byDate[today] === null) return null
    var totals = periodTotals(byDate, now, metric)
    return totals ? periodComparison(totals, metric) : null
}

function spend(tokenCost, nowMs) {
    var result = unroundedSpend(tokenCost, nowMs)
    if (!result) return null
    result.last7Days = Math.round(result.last7Days * 100) / 100
    result.previous7Days = Math.round(result.previous7Days * 100) / 100
    // Rounding to cents can overflow a huge-but-finite total; that amount is unknown.
    return Guards.isFiniteNumber(result.last7Days) && Guards.isFiniteNumber(result.previous7Days) ? result : null
}

// Analytics aggregates these totals before calculating the change. The AI
// snapshot keeps its existing bounded, cent-rounded representation above.
function unroundedSpend(tokenCost, nowMs) {
    var currency = field(tokenCost, "currency")
    // Amounts stay per provider in their own currency; nothing is summed across.
    if (typeof currency !== "string" || !/^[A-Z]{3}$/.test(currency)) {
        return null
    }
    var result = periods(tokenCost, nowMs, "cost")
    if (!result) {
        return null
    }
    result.currency = currency
    // Keep the qualifier the widget shows beside the amount. Unpriced or
    // unmetered requests make it partial, and an estimated share still makes
    // it an estimate even then.
    var trust = field(tokenCost, "trust")
    var sourceKind = field(trust, "sourceKind")
    var coverage = field(trust, "coverage")
    var valueMode = field(tokenCost, "valueMode")
    if (valueMode === "partial") {
        result.incomplete = true
    }
    if (sourceKind === "listPrice" || sourceKind === "mixed" || sourceKind === "unknown"
            || valueMode === "estimated" || valueMode === "approximate"
            || (Guards.isFiniteNumber(field(coverage, "estimated")) && coverage.estimated > 0)) {
        result.estimated = true
    }
    return result
}

function tokens(tokenCost, nowMs) {
    var result = periods(tokenCost, nowMs, "tokens")
    if (result) {
        result.last7Days = Math.round(result.last7Days)
        result.previous7Days = Math.round(result.previous7Days)
    }
    return result
}

function providerRecord(item, nowMs) {
    var id = field(item, "provider")
    if (typeof id !== "string" || !providerPattern.test(id)) {
        return null
    }
    if (field(item, "usageStale") === true) return null
    // History loads independently and can still be present after usage failed.
    var error = field(item, "error")
    if (typeof error === "string" && error.length > 0) return null
    var record = {id: id, quotas: []}
    var rows = field(item, "rows")
    for (var i = 0; Array.isArray(rows) && i < rows.length && record.quotas.length < maximumQuotas; i++) {
        var row = quota(rows[i], nowMs)
        if (row) {
            record.quotas.push(row)
        }
    }
    var tokenCost = field(item, "tokenCost")
    var spent = tokenCost ? spend(tokenCost, nowMs) : null
    var used = tokenCost ? tokens(tokenCost, nowMs) : null
    if (spent) {
        record.spend = spent
    }
    if (used) {
        record.tokens = used
    }
    var severity = field(item, "statusSeverity")
    if (field(item, "statusKnown") === true && severities.indexOf(severity) >= 0) {
        record.incident = severity
    }
    return record.quotas.length > 0 || spent || used ? record : null
}

function quotaSignal(provider, q, warningPercent) {
    if (q.usedPercent >= 100) {
        return {kind: "quotaExhausted", provider: provider, window: q.window, resetsInHours: q.resetsInHours}
    }
    if (q.forecast === "runsOutBeforeReset") {
        return {kind: "quotaRunsOutBeforeReset", provider: provider, window: q.window,
            runsOutInHours: q.runsOutInHours, resetsInHours: q.resetsInHours}
    }
    return q.usedPercent >= warningPercent
        ? {kind: "quotaNearLimit", provider: provider, window: q.window, usedPercent: q.usedPercent} : null
}

function takeChangeSignal(provider, period, kind) {
    if (!period) return null
    var significant = period.significantChange
    // Only the derived signal belongs in the serialized evidence.
    delete period.significantChange
    if (!significant) return null
    var signal = {kind: kind, provider: provider}
    if (Guards.isFiniteNumber(period.changeMultiple)) signal.changeMultiple = period.changeMultiple
    else signal.changePercent = period.changePercent
    if (period.currency) signal.currency = period.currency
    return signal
}

function signals(records, warningPercent) {
    var result = []
    function add(signal) {
        if (signal && result.length < maximumSignals) result.push(signal)
    }
    for (var i = 0; i < records.length; i++) {
        var record = records[i]
        for (var j = 0; record.quotas && j < record.quotas.length; j++) {
            add(quotaSignal(record.id, record.quotas[j], warningPercent))
        }
        add(takeChangeSignal(record.id, record.spend, "spendChange"))
        add(takeChangeSignal(record.id, record.tokens, "tokenChange"))
        if (record.incident) add({kind: "serviceIncident", provider: record.id, severity: record.incident})
    }
    return result
}

// FNV-1a over the serialized snapshot identifies the data an insight describes.
function identity(text) {
    var hash = 0x811c9dc5
    for (var i = 0; i < text.length; i++) {
        hash ^= text.charCodeAt(i)
        hash = Math.imul(hash, 0x01000193) >>> 0
    }
    return ("0000000" + hash.toString(16)).slice(-8)
}

function build(items, nowMs, warningPercent) {
    var records = []
    var seen = ({})
    for (var i = 0; Array.isArray(items) && i < items.length && records.length < maximumProviders; i++) {
        var record = providerRecord(items[i], nowMs)
        if (record && !Guards.hasOwnKey(seen, record.id)) {
            seen[record.id] = true
            records.push(record)
        }
    }
    var sufficient = records.length > 0
    var snapshot = {
        version: 1,
        notes: "Quota percentages are per provider window. Spend and token periods are the last 7 complete days versus the 7 days before.",
        providers: records,
        signals: signals(records, Guards.isFiniteNumber(warningPercent) ? warningPercent : 80)
    }
    var text = JSON.stringify(snapshot)
    return {text: sufficient ? text : "", id: sufficient ? identity(text) : "", sufficient: sufficient}
}

// Question IDs are application-owned intents, never free-form instructions.
function forQuestion(text, question) {
    if (["summary", "changes", "headroom", "investigate"].indexOf(question) < 0) return {text: "", id: ""}
    var snapshot = questionSnapshot(text)
    if (!snapshot) return {text: "", id: ""}
    if (question === "summary") return {text: text, id: identity(text)}
    snapshot.question = question
    var result = JSON.stringify(snapshot)
    return {text: result, id: identity(result)}
}

function questionSnapshot(text) {
    if (typeof text !== "string" || !text || text.length > 16384) return null
    try {
        var snapshot = JSON.parse(text)
        return Guards.isRecord(snapshot) && Array.isArray(snapshot.providers) ? snapshot : null
    } catch (error) {
        return null
    }
}

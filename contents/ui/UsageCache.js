.pragma library
.import "Guards.js" as Guards
.import "ProviderNormalizer.mjs" as Normalizer
.import "SubscriptionDates.mjs" as SubscriptionDates

var maximumAgeMs = 24 * 60 * 60 * 1000
var maximumEntries = 64
var maximumBytes = 65536
var lanes = ["primary", "secondary", "tertiary"]

function timestamp(value) {
    var date = SubscriptionDates.date(value, false, "measurement")
    return date && date.timestampMs > 0 ? date.timestampMs : NaN
}

function hasQuota(item) {
    return item && Array.isArray(item.rows) && item.rows.some(function(row) {
        return row && row.hasPercent === true
    })
}

// Forecasts can arrive without a percentage. They age with the measurement
// but cannot make it eligible for reuse or persistence.
function hasTimedUsage(item) {
    return hasQuota(item) || (Array.isArray(item.rows) && item.rows.some(function(row) {
        return row && (row.paceKnown === true || (Array.isArray(row.paceParts) && row.paceParts.length > 0))
    }))
}

function withCurrentStatus(snapshot, source) {
    var next = Guards.copyObject(snapshot)
    next.statusKnown = source ? source.statusKnown === true : false
    if (next.statusKnown) {
        ["status", "statusSeverity", "statusIncidentKey", "hasIncident", "statusUrl"].forEach(function(key) {
            next[key] = source[key]
        })
    } else {
        // Badges gate on hasIncident alone, so an unknown status must not
        // keep showing the previous outage as if it were current.
        next.status = ""
        next.statusSeverity = ""
        next.statusIncidentKey = ""
        next.hasIncident = false
        next.statusUrl = ""
    }
    return next
}

// Explicit account selections are memory-only and absent from the disk cache
// context, so a provider with an override is neither saved nor restored: its
// quota must never come back as the default account's after a restart, and the
// default account's saved quota must never fill in for the selected one.
function accountOverridden(accounts, providerID) {
    return Normalizer.isCliRecord(accounts)
        && Guards.hasOwnKey(accounts, providerID)
        && typeof accounts[providerID] === "string"
        && accounts[providerID].length > 0
}

function canRetainQuota(old, incoming, nowMs) {
    if (!(incoming.error.length > 0) || !hasQuota(old) || !recent(old.lastGoodAtMs, nowMs)) return false
    var account = Normalizer.accountKey(incoming)
    return account.length === 0 || account === Normalizer.accountKey(old)
}

function measurementTime(item, nowMs) {
    var measuredAt = timestamp(item.updatedAt)
    // Account selection must not renew a missing/future timestamp's receipt time.
    var receivedAt = typeof item.usageReceivedAtMs === "number"
        && isFinite(item.usageReceivedAtMs) && item.usageReceivedAtMs > 0
        && item.usageReceivedAtMs <= nowMs ? item.usageReceivedAtMs : nowMs
    return !isFinite(measuredAt) || measuredAt > receivedAt ? receivedAt : measuredAt
}

// Compare the original measurement times. If a failed retry followed an
// empty result, only a reading newer than the retry can safely replace it.
function canPreviewAccount(current, option, nowMs) {
    if (!current) return true
    var baseline = current.lastGoodAtMs || current.usageReceivedAtMs || 0
    return option.error === "" && measurementTime(option, nowMs) > baseline
}

// Until the first checksum, a retry can omit a provider or lose its account
// identity. Neither should make an older, anonymous disk quota eligible again.
function restoreExclusions(previous, items, invalidatedProvider) {
    if (previous === null) return null
    var excluded = Guards.copyObject(previous)
    if (invalidatedProvider) excluded[invalidatedProvider] = true
    items.forEach(function(item) {
        if (item.error.length === 0 || Normalizer.accountKey(item).length > 0)
            excluded[item.provider] = true
    })
    // On overflow, skip this restore so no earlier exclusion is forgotten.
    return Object.keys(excluded).length <= Normalizer.maximumProviderSnapshots ? excluded : null
}

function currentSnapshot(item, nowMs) {
    var next = Guards.copyObject(item)
    var measuredAt = measurementTime(item, nowMs)
    var expired = nowMs - measuredAt > maximumAgeMs
    // An error can accompany a measured quota. Its age still governs forecasts
    // and expiry, but a failed refresh cannot establish a reusable reading.
    // A delayed cache restore can revisit a row whose forecast was stripped.
    next.usageStale = expired && (item.usageStale === true || hasTimedUsage(item))
    if (next.usageStale)
        next.lastGoodAtMs = measuredAt
    else if (item.error.length !== 0)
        next.lastGoodAtMs = 0
    else
        next.lastGoodAtMs = expired ? nowMs : measuredAt
    return next
}

function staleSnapshot(item) {
    var next = Guards.copyObject(item)
    // A retained measurement cannot support live forecasts or supplemental data.
    next.rows = next.rows.map(function(row) {
        var copy = Guards.copyObject(row)
        copy.usageStale = true
        copy.paceKnown = false
        copy.pace = ""
        copy.paceParts = []
        copy.pacePercent = -1
        copy.paceEtaSeconds = 0
        return copy
    })
    next.primaryRow = next.rows.filter(function(row) { return row.lane === "primary" })[0] || null
    next.subscriptionDates = []
    next.providerDetails = []
    next.usageDashboard = null
    next.providerCost = null
    next.panelBudget = null
    next.resetCredits = null
    next.tokenCost = null
    next.codexCreditLimit = null
    next.credits = null
    return next
}

// A successful empty result replaces quotas; only failure can reuse the same account.
function reconcile(previous, incoming, nowMs) {
    var byProvider = ({})
    previous.forEach(function(item) { byProvider[item.provider] = item })
    return incoming.map(function(item) {
        var old = byProvider[item.provider]
        var next
        if (canRetainQuota(old, item, nowMs)) {
            next = withCurrentStatus(old, item)
            next.error = item.error
            next.usageStale = true
        } else {
            next = currentSnapshot(item, nowMs)
        }
        return next.usageStale ? staleSnapshot(next) : next
    })
}

// Restores cached provider snapshots during widget initialization, merging any
// cached providers missing from live results while keeping live data fresh.
function restore(cached, live, nowMs, accounts) {
    cached = Array.isArray(cached) ? cached.filter(function(item) {
        return !accountOverridden(accounts, item.provider)
    }) : []
    if (cached.length === 0) {
        return Array.isArray(live) ? live : []
    }
    if (!Array.isArray(live) || live.length === 0) {
        return cached.map(function(item) {
            var copy = Guards.copyObject(item)
            copy.usageStale = true
            return staleSnapshot(copy)
        })
    }
    var reconciled = reconcile(cached, live, nowMs).map(function(item, index) {
        var current = live[index]
        return recent(current.lastGoodAtMs, nowMs) ? current : item
    })
    var seen = ({})
    reconciled.forEach(function(item) {
        seen[item.provider] = true
    })
    var result = reconciled.slice()
    for (var i = 0; i < cached.length; i++) {
        var item = cached[i]
        if (!Guards.hasOwnKey(seen, item.provider)) {
            seen[item.provider] = true
            var staleItem = Guards.copyObject(item)
            staleItem.usageStale = true
            result.push(staleSnapshot(staleItem))
        }
    }
    return result
}

function validContext(value) {
    return typeof value === "string" && /^[a-f0-9]{32}$/.test(value)
}

function cacheByteLength(value) {
    if (typeof value !== "string" || value.length > maximumBytes) {
        return Infinity
    }
    if (!/[^\x00-\x7f]/.test(value)) return value.length
    try {
        return encodeURIComponent(value).replace(/%[0-9A-F]{2}/g, "x").length
    } catch (error) {
        return Infinity
    }
}

function withinByteLimit(value) {
    return cacheByteLength(value) <= maximumBytes
}

function recent(value, nowMs) {
    return typeof value === "number" && isFinite(value) && value > 0
        && value <= nowMs && nowMs - value <= maximumAgeMs
}

function expiredProviderIDs(items, nowMs) {
    return items.filter(function(item) {
        if (item.usageStale === true) return !recent(item.lastGoodAtMs, nowMs)
        // A live quota paired with an error has no last-good timestamp.
        return !!item.error && hasTimedUsage(item) && !recent(measurementTime(item, nowMs), nowMs)
    }).map(function(item) { return item.provider })
}

function windowRecord(value) {
    if (!Normalizer.isCliRecord(value) || typeof value.usedPercent !== "number"
            || !isFinite(value.usedPercent) || value.usedPercent < 0 || value.usedPercent > 100) {
        return null
    }
    var reset = SubscriptionDates.date(value.resetsAt, false, "reset")
    return {
        usedPercent: value.usedPercent,
        resetsAt: reset ? new Date(reset.timestampMs).toISOString() : ""
    }
}

// The identifier-shaped window ID keeps a hidden extra row hidden after a
// restart. It is the CLI key, not prose; the title is never persisted.
function extraRecord(id, window) {
    var windowID = Normalizer.extraWindowID(id)
    return windowID.length > 0 ? { id: windowID, window: window } : { window: window }
}

function savedWindows(rows) {
    var windows = ({})
    var extras = []
    rows.forEach(function(row) {
        if (row.hasPercent !== true) return
        var window = windowRecord(row)
        if (!window) return
        if (lanes.indexOf(row.lane) >= 0) {
            windows[row.lane] = window
        } else if (row.lane === "extra" && extras.length < Normalizer.maximumExtraRateWindows) {
            extras.push(extraRecord(row.windowId, window))
        }
    })
    if (extras.length > 0) windows.extraRateWindows = extras
    return windows
}

function savedSnapshot(item, nowMs, accounts) {
    if (!recent(item.lastGoodAtMs, nowMs) || !hasQuota(item)) return null
    if (accountOverridden(accounts, item.provider)) return null
    var windows = savedWindows(item.rows)
    if (Object.keys(windows).length === 0) return null
    var confidence = Normalizer.usageConfidence(item.dataConfidence)
    var saved = { provider: item.provider, measuredAt: item.lastGoodAtMs, windows: windows }
    if (confidence.length > 0) saved.dataConfidence = confidence
    return saved
}

function encode(items, context, nowMs, accounts) {
    if (!validContext(context)) {
        return ""
    }
    // The validated context and envelope are ASCII. Count each serialized
    // snapshot once and stop at the first one that would break the prefix.
    var prefix = '{"version":1,"context":' + JSON.stringify(context) + ',"snapshots":['
    var suffix = "]}"
    var remaining = maximumBytes - prefix.length - suffix.length
    var snapshots = []
    for (var i = 0; i < items.length && snapshots.length < maximumEntries; i++) {
        var saved = savedSnapshot(items[i], nowMs, accounts)
        if (!saved) continue
        var serialized = JSON.stringify(saved)
        remaining -= cacheByteLength(serialized) + (snapshots.length > 0 ? 1 : 0)
        if (remaining < 0) break
        snapshots.push(serialized)
    }
    return snapshots.length > 0 ? prefix + snapshots.join(",") + suffix : ""
}

function cacheEntryValid(item, nowMs) {
    return Normalizer.isCliRecord(item) && typeof item.provider === "string"
        && Normalizer.normalizedProviderID(item.provider) === item.provider && item.provider.length > 0
        && recent(item.measuredAt, nowMs) && Normalizer.isCliRecord(item.windows)
}

function restoredUsage(item) {
    var usage = { updatedAt: new Date(item.measuredAt).toISOString() }
    var confidence = Normalizer.usageConfidenceField(item)
    if (confidence.length > 0) usage.dataConfidence = confidence
    var count = 0
    for (var j = 0; j < lanes.length; j++) {
        var lane = lanes[j]
        var window = Guards.hasOwnKey(item.windows, lane) ? windowRecord(item.windows[lane]) : null
        if (window) {
            usage[lane] = window
            count++
        }
    }
    var extras = restoredExtras(item.windows.extraRateWindows)
    if (extras.length > 0) {
        usage.extraRateWindows = extras
        count += extras.length
    }
    return count > 0 ? usage : null
}

function restoredExtras(value) {
    var extras = Array.isArray(value) ? value : []
    var result = []
    for (var k = 0; k < Math.min(extras.length, Normalizer.maximumExtraRateWindows); k++) {
        var window = Normalizer.isCliRecord(extras[k]) ? windowRecord(extras[k].window) : null
        if (window) result.push(extraRecord(extras[k].id, window))
    }
    return result
}

function savedEntries(raw, context) {
    if (!withinByteLimit(raw)) {
        return []
    }
    var cache
    try {
        cache = JSON.parse(raw)
    } catch (error) {
        return []
    }
    if (!Normalizer.isCliRecord(cache)) return []
    if (cache.version !== 1 || cache.context !== context) return []
    if (!Array.isArray(cache.snapshots) || cache.snapshots.length > maximumEntries) return []
    return cache.snapshots
}

// Rebuild only quota fields. Persisted prose and arbitrary view models are untrusted.
function decode(raw, context, nowMs, excluded) {
    if (excluded === null || !validContext(context)) return []
    var entries = savedEntries(raw, context)
    var result = []
    var seen = Guards.copyObject(excluded)
    for (var i = 0; i < entries.length; i++) {
        var item = entries[i]
        if (!cacheEntryValid(item, nowMs) || Guards.hasOwnKey(seen, item.provider)) continue
        var usage = restoredUsage(item)
        if (usage) {
            seen[item.provider] = true
            result.push({ provider: item.provider, usage: usage })
        }
    }
    return result
}

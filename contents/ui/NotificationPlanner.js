.pragma library
.import "ProviderNormalizer.mjs" as Normalizer
.import "Guards.js" as Guards
.import "NotificationMemo.js" as NotificationMemo
.import "SubscriptionDates.mjs" as SubscriptionDates

// Pure transition kernel for provider notifications. Callers supply normalized
// observations and keep ownership of localization, timers, refresh lifecycle,
// and notification effects. The memo is opaque outside this module: callers
// only retain `nextMemo` and feed it into the next transition.

// One normalized pass can carry 256 providers with 27 usage windows and three
// threshold keys per window. This keeps a complete pass while bounding stale
// account scopes accumulated across a long plasmashell session.
var maximumMemoEntries = 32768

function copyMemo(memo) {
    return Guards.copyObject(memo || ({}))
}

function observationPending(refreshPending, errorPresent, statusKnown, usageRowCount) {
    return refreshPending === true
        || (errorPresent === true
            && statusKnown !== true
            && Number(usageRowCount) === 0)
}

function statusValue(observation) {
    if (!observation || observation.statusActive !== true) {
        return ""
    }
    return NotificationMemo.statusMemoValue(
        observation.statusSeverity,
        observation.statusIncidentKey)
}

function scopePrimedKey(observation) {
    return "scope:" + String(observation.scopeID || "")
}

function rowIdentityValue(row) {
    if (!row) {
        return ""
    }
    var windowID = row.lane === "extra" ? Normalizer.extraWindowID(row.windowId) : ""
    return JSON.stringify([windowID, windowID.length > 0 ? "" : String(row.label || "")])
}

// Named extra windows use their CLI ID; legacy rows fall back to their label.
// Numbering duplicate identities instead of keying on the absolute index keeps
// baseline state stable when the CLI inserts or reorders unrelated windows.
function keyedRows(observation) {
    var rows = Array.isArray(observation.rows) ? observation.rows : []
    var scope = String(observation.scopeID || "") + ":"
    var occurrences = Object.create(null)
    var result = []
    for (var i = 0; i < rows.length; i++) {
        var row = rows[i]
        var lane = row && row.lane ? String(row.lane) : ""
        var identity = lane + ":" + rowIdentityValue(row)
        var occurrence = occurrences[identity] || 0
        occurrences[identity] = occurrence + 1
        var suffix = scope + identity + ":" + occurrence
        result.push({
            row: row,
            quotaKey: "quota:" + suffix,
            paceKey: "pace:" + suffix,
            resetKey: "reset:" + suffix
        })
    }
    return result
}

function currentMemoKeys(plans) {
    var result = ({})
    for (var i = 0; i < plans.length; i++) {
        var plan = plans[i]
        var item = plan.observation
        result[NotificationMemo.statusMemoKey(item.providerID)] = true
        result[NotificationMemo.statusPrimedMemoKey(item.providerID)] = true
        result[plan.scopeKey] = true
        // Pending and stale rows still protect their baselines during eviction.
        var windows = plan.windows || keyedRows(item)
        for (var j = 0; j < windows.length; j++) {
            result[windows[j].quotaKey] = true
            result[windows[j].paceKey] = true
            result[windows[j].resetKey] = true
        }
    }
    return result
}

// Select newest keys first, protecting the current observations before using
// the remaining budget for stale account scopes. Copy values in source order.
function retainRecentKeys(keys, keptKeys, eligibleKeys) {
    var keptCount = Object.keys(keptKeys).length
    for (var i = keys.length - 1; i >= 0 && keptCount < maximumMemoEntries; i--) {
        var key = keys[i]
        if (eligibleKeys && !Guards.hasOwnKey(eligibleKeys, key)) {
            continue
        }
        if (!Guards.hasOwnKey(keptKeys, key)) {
            keptKeys[key] = true
            keptCount++
        }
    }
}

function memoSubset(source, keys, keptKeys) {
    var result = ({})
    for (var i = 0; i < keys.length; i++) {
        if (!keptKeys || Guards.hasOwnKey(keptKeys, keys[i])) {
            result[keys[i]] = source[keys[i]]
        }
    }
    return result
}

function boundedMemo(memo, plans) {
    var keys = Object.keys(memo).filter(function(key) {
        return memo[key] !== undefined && !Guards.isUnsafeObjectKey(key)
    })
    var keptKeys = null
    if (keys.length > maximumMemoEntries) {
        keptKeys = ({})
        retainRecentKeys(keys, keptKeys, currentMemoKeys(plans))
        retainRecentKeys(keys, keptKeys, null)
    }
    return memoSubset(memo, keys, keptKeys)
}

// Qt 6.10 can lose other baselines when many keys are deleted and reinserted.
// Keep their slots until boundedMemo copies only the values still in use.
function clearEntry(memo, key) {
    if (Guards.hasOwnKey(memo, key)) {
        memo[key] = undefined
    }
}

// Missing rows are not evidence of recovery. Retain their bounded memo until
// they return; clear only the keys that this observation can rebuild.
function clearObservedRowState(nextMemo, windows) {
    for (var i = 0; i < windows.length; i++) {
        clearEntry(nextMemo, windows[i].quotaKey)
        clearEntry(nextMemo, windows[i].resetKey)
        clearEntry(nextMemo, windows[i].paceKey)
    }
}

function enabled(options, key) {
    return !options || options[key] !== false
}

function numericOption(options, key, fallback) {
    var value = Number(options && options[key])
    return isFinite(value) ? value : fallback
}

function plannerSettings(options) {
    var mode = options && options.mode ? String(options.mode) : "observe"
    return {
        mode: mode,
        priming: mode === "prime",
        statusEnabled: enabled(options, "statusEnabled"),
        quotaEnabled: enabled(options, "quotaEnabled"),
        paceEnabled: enabled(options, "paceEnabled"),
        resetEnabled: enabled(options, "resetEnabled"),
        resetArmThreshold: numericOption(options, "resetArmThreshold", 80),
        resetFloor: numericOption(options, "resetFloor", 5)
    }
}

function resetUsagePercent(row) {
    var used = Number(row && row.usedPercent)
    return row && row.hasPercent === true && isFinite(used) ? used : null
}

function primeRow(nextMemo, window, settings) {
    var level = quotaLevel(window.row, "")
    if (settings.quotaEnabled && level.length > 0) {
        nextMemo[window.quotaKey] = level
    }
    if (settings.resetEnabled && resetDecision(window.row, false, settings).armed) {
        nextMemo[window.resetKey] = "1"
    }
}

function primeScope(nextMemo, plan, settings, previousMemo) {
    for (var i = 0; i < plan.windows.length; i++) {
        var row = plan.windows[i].row
        if (!row || !Normalizer.authoritativeQuota(row)) continue
        // An empty window supplies no baseline. Measured zero or a known
        // forecast does, even below warning levels.
        if (resetUsagePercent(row) === null && row.paceKnown !== true) continue
        nextMemo[plan.scopeKey] = "1"
        primeRow(nextMemo, plan.windows[i], settings)
    }
    // Reset dates can arrive before the first measurement. Track them across
    // startup readings, but discard all warning intents while priming.
    if (settings.paceEnabled) processPace(previousMemo, nextMemo, plan.windows)
}

function quotaLevel(row, previousLevel) {
    if (!Normalizer.authoritativeQuota(row)) {
        // Unverified usage cannot establish recovery from a notified quota.
        return previousLevel
    }
    var level = String(row && row.quotaLevel || "")
    if (level.length > 0) {
        return level
    }
    // An unreadable percentage is not a recovered one. Keep the previous
    // level so the next refresh cannot re-announce an unchanged condition.
    return row && row.hasPercent !== true ? previousLevel : ""
}

function processQuota(previousMemo, nextMemo, windows) {
    var intents = []
    for (var i = 0; i < windows.length; i++) {
        var key = windows[i].quotaKey
        var previousLevel = String(previousMemo && previousMemo[key] || "")
        var level = quotaLevel(windows[i].row, previousLevel)
        if (level.length > 0
                && NotificationMemo.severityRank(level) > NotificationMemo.severityRank(previousLevel)) {
            intents.push({kind: "quota", rowIndex: i, severity: level})
        }
        if (level.length > 0) {
            nextMemo[key] = level
        }
    }
    return intents
}

function paceActive(row, wasActive) {
    if (!Normalizer.authoritativeQuota(row)) {
        return wasActive
    }
    if (!row) {
        return false
    }
    if (row.paceActive === true) {
        return true
    }
    // Carry only an unavailable forecast. A known recovery clears the
    // baseline even when the usage percentage is unknown.
    return row.paceKnown !== true && wasActive
}

function processPace(previousMemo, nextMemo, windows) {
    var intents = []
    for (var i = 0; i < windows.length; i++) {
        var key = windows[i].paceKey
        var decision = paceDecision(windows[i].row, previousMemo && previousMemo[key])
        if (!decision) {
            continue
        }
        if (decision.notify) {
            intents.push({kind: "pace", rowIndex: i})
        }
        nextMemo[key] = decision.state
    }
    return intents
}

function paceDecision(row, previous) {
    var reset = paceReset(row)
    var wasActive = previous?.active === true && !paceWindowChanged(previous, reset)
    var active = paceActive(row, wasActive)
    // Recovery clears the warning. Keep the window identity so an undated
    // warning can still be distinguished from one after the next reset.
    var knownReset = reset || (previous ? previous.reset : "")
    if (!active && !knownReset) return null
    return {state: {active: active, reset: knownReset}, notify: active && !wasActive}
}

function paceWindowChanged(previous, reset) {
    return !!previous && previous.reset.length > 0
        && reset.length > 0 && previous.reset !== reset
}

function paceReset(row) {
    if (!Normalizer.authoritativeQuota(row)) return ""
    var reset = SubscriptionDates.date(row && row.resetsAt, false, "reset")
    return reset ? String(reset.timestampMs) : ""
}

function resetDecision(row, wasArmed, settings) {
    if (!Normalizer.authoritativeQuota(row)) {
        return {armed: false, notify: false}
    }
    var used = resetUsagePercent(row)
    if (used === null) {
        // An unreadable percentage is not a disarmed one. Keep the arm so
        // one degraded pass cannot swallow the promised reset notice.
        return {armed: wasArmed, notify: false}
    }
    if (wasArmed && used <= settings.resetFloor) {
        return {armed: false, notify: true}
    }
    return {
        armed: used >= settings.resetArmThreshold || (wasArmed && used > settings.resetFloor),
        notify: false
    }
}

function processReset(previousMemo, nextMemo, windows, settings) {
    var intents = []
    for (var i = 0; i < windows.length; i++) {
        var key = windows[i].resetKey
        var wasArmed = !!previousMemo && previousMemo[key] === "1"
        var decision = resetDecision(windows[i].row, wasArmed, settings)
        if (decision.notify) {
            intents.push({kind: "reset", rowIndex: i})
        } else if (decision.armed) {
            nextMemo[key] = "1"
        }
    }
    return intents
}

function statusAvailable(observation) {
    return observation.statusKnown !== false && observation.statusSeverity !== "unknown"
}

function processStatus(previousMemo, nextMemo, observation, settings) {
    if (!settings.statusEnabled || !statusAvailable(observation)) {
        if (settings.priming) {
            // Missing status cannot replace a baseline carried across a
            // settings change.
            NotificationMemo.carryStatusMemo(previousMemo, observation.providerID, nextMemo)
        }
        return []
    }
    var decision = NotificationMemo.statusDecision(previousMemo, observation.providerID,
        statusValue(observation), observation.statusSeverity)
    // Priming records the same decision silently, including a known
    // incident ID temporarily omitted by the status response.
    NotificationMemo.applyStatusDecision(nextMemo, observation.providerID, decision)
    if (settings.priming || !decision.notify) {
        return []
    }
    return [{kind: "status", severity: String(observation.statusSeverity || "")}]
}

function usageUnavailable(observation) {
    if (observation.usageStale === true) {
        return true
    }
    return observation.errorPresent === true
        && Array.isArray(observation.rows) && observation.rows.length === 0
}

function observationPlan(observation) {
    return {
        observation: observation,
        scopeKey: scopePrimedKey(observation),
        windows: observation.pending === true || usageUnavailable(observation)
            ? null : keyedRows(observation)
    }
}

function processUsage(previousMemo, nextMemo, plan, settings) {
    if (settings.priming) {
        primeScope(nextMemo, plan, settings)
        return []
    }
    clearObservedRowState(nextMemo, plan.windows)
    if (!previousMemo || previousMemo[plan.scopeKey] !== "1") {
        primeScope(nextMemo, plan, settings, previousMemo)
        return []
    }
    var intents = []
    if (settings.quotaEnabled) {
        intents = intents.concat(processQuota(previousMemo, nextMemo, plan.windows))
    }
    if (settings.paceEnabled) {
        intents = intents.concat(processPace(previousMemo, nextMemo, plan.windows))
    }
    if (settings.resetEnabled) {
        intents = intents.concat(processReset(previousMemo, nextMemo, plan.windows, settings))
    }
    return intents
}

function processObservation(previousMemo, nextMemo, plan, settings) {
    var observation = plan.observation
    if (observation.pending === true) {
        if (settings.priming) {
            NotificationMemo.carryStatusMemo(previousMemo, observation.providerID, nextMemo)
        }
        return []
    }
    var intents = processStatus(previousMemo, nextMemo, observation, settings)
    // Status remains useful with stale quotas or a usage error. Neither can
    // rebuild threshold baselines; an unprimed scope must stay unprimed.
    if (!plan.windows) {
        return intents
    }
    return intents.concat(processUsage(previousMemo, nextMemo, plan, settings))
}

function transition(observations, previousMemo, options) {
    var settings = plannerSettings(options)
    var items = Array.isArray(observations) ? observations : []
    if (settings.mode === "reset") {
        return {
            nextMemo: boundedMemo(
                NotificationMemo.preservedMemoAfterReset(previousMemo), []),
            intents: []
        }
    }
    var nextMemo = settings.priming ? ({}) : copyMemo(previousMemo)
    var intents = []
    var plans = []
    for (var i = 0; i < items.length; i++) {
        if (!items[i]) {
            continue
        }
        var plan = observationPlan(items[i])
        plans.push(plan)
        var planned = processObservation(previousMemo, nextMemo, plan, settings)
        for (var j = 0; j < planned.length; j++) {
            planned[j].observationIndex = i
            intents.push(planned[j])
        }
    }
    return { nextMemo: boundedMemo(nextMemo, plans), intents: intents }
}

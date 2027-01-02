.pragma library
.import "CostTrust.mjs" as CostTrust
.import "SubscriptionDates.mjs" as SubscriptionDates

// Splits a provider's local daily cost history by its live quota window, so a
// weekly limit can be read against what that week actually cost. No CLI
// contract backs this: the window comes from the usage row's `resetsAt` and
// `windowMinutes`, and the amounts from the daily history the widget already
// holds.
//
// The history is day-granular while a window resets at an arbitrary instant.
// A whole day is attributed to the window containing its local midnight, and
// a boundary that falls inside a day is reported as estimated rather than
// presented as exact. A window reaching back before the scanned history is
// dropped instead of being shown as a complete week with missing days.

var maximumWindows = 4
var minimumWindowMinutes = 24 * 60
var maximumWindowMinutes = 366 * 24 * 60
// At 2^46 dollars the gap between adjacent doubles grows to 1/64 dollar.
var centPrecisionLimit = Math.pow(2, 46) * 100

function dayRange(label) {
    var match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(typeof label === "string" ? label : "")
    if (!match) {
        return null
    }
    var year = Number(match[1])
    var month = Number(match[2]) - 1
    var day = Number(match[3])
    var utcMs = Date.UTC(year, month, day)
    var utc = new Date(utcMs)
    // Reject dates the calendar itself does not have, such as 2026-02-30.
    if (utc.getUTCFullYear() !== year || utc.getUTCMonth() !== month || utc.getUTCDate() !== day) {
        return null
    }
    var start = new Date(year, month, day)
    var hasMidnight = start.getFullYear() === year && start.getMonth() === month
        && start.getDate() === day && isLocalMidnight(start.getTime())
    return {
        utcMs: utcMs,
        startMs: hasMidnight ? start.getTime() : new Date(year, month, day, 12).getTime(),
        hasMidnight: hasMidnight
    }
}

function isLocalMidnight(timestampMs) {
    var date = new Date(timestampMs)
    return date.getHours() === 0 && date.getMinutes() === 0
        && date.getSeconds() === 0 && date.getMilliseconds() === 0
}

// `expectedDays` counts every scanned local date in the window, so a date the
// history is missing counts as unknown rather than silently as nothing.
function metricTotal(days, field, expectedDays) {
    var sum = 0
    var cents = field === "cost" ? 0 : NaN
    var known = 0
    var incomplete = false
    for (var i = 0; i < days.length; i++) {
        incomplete = incomplete || days[i].scanIncomplete === true
            || CostTrust.acceptedIncompleteRequests(days[i]) > 0
        var value = days[i][field]
        if (Number.isFinite(value)) {
            sum += value
            // Partial costs round down for display. Keep integer cents only when
            // each price round-trips, so 0.01 + 0.06 still yields 0.07.
            if (Number.isFinite(cents)) {
                var units = Number(value.toFixed(2).replace(".", ""))
                cents = units / 100 === value ? cents + units : NaN
            }
            known += 1
        }
    }
    // Two finite values can still overflow. That total is unknown.
    if (!known || !Number.isFinite(sum))
        return {value: null, partial: false}
    // NaN and sums too large to distinguish adjacent cents use the original total.
    if (Math.abs(cents) < centPrecisionLimit)
        sum = cents / 100
    return {
        value: sum,
        // Missing days or excluded requests make a measured sum a lower bound.
        partial: known < expectedDays || incomplete
    }
}

// Local midnights in [startMs, endMs) through today. A stale cost snapshot
// must leave its unscanned trailing dates unknown, including in past windows.
function expectedDayCount(cursor, endMs, scanStartMs, todayStartMs) {
    var count = 0
    while (cursor.getTime() < endMs && cursor.getTime() <= todayStartMs) {
        if (!isLocalMidnight(cursor.getTime())) {
            return null
        }
        if (cursor.getTime() >= scanStartMs) {
            count += 1
        }
        var next = new Date(cursor.getFullYear(), cursor.getMonth(), cursor.getDate() + 1)
        // Qt can resolve a nonexistent midnight back into the preceding day.
        // Refuse this window instead of looping forever or claiming full coverage.
        if (!(next.getTime() > cursor.getTime())) {
            return null
        }
        cursor = next
    }
    return count
}

// The row limit may hide a duplicate that the sorted dates cannot reveal.
function uniqueDayRange(row) {
    return row && row.ambiguousDate !== true ? dayRange(row.label) : null
}

// `daily`: normalized rows `{label: "YYYY-MM-DD", cost, tokens}` covering the
// scanned history. Returns windows newest first, each with exact instants,
// the attributed amounts, and which boundaries are day-estimated. Returns an
// empty list whenever the inputs cannot support an honest split.
function windows(daily, resetsAtMs, windowMinutes, nowMs, limit) {
    if (!Array.isArray(daily) || daily.length === 0
            || typeof resetsAtMs !== "number" || !isFinite(resetsAtMs)
            || typeof nowMs !== "number" || !isFinite(nowMs)
            || typeof windowMinutes !== "number" || !isFinite(windowMinutes)
            || Math.floor(windowMinutes) !== windowMinutes
            || windowMinutes < minimumWindowMinutes || windowMinutes > maximumWindowMinutes) {
        return []
    }
    var windowMs = windowMinutes * 60 * 1000
    if (!SubscriptionDates.currentReset(resetsAtMs, windowMs, nowMs)) {
        return []
    }

    var days = []
    for (var i = 0; i < daily.length; i++) {
        var range = uniqueDayRange(daily[i])
        if (!range) {
            return []
        }
        days.push({utcMs: range.utcMs, startMs: range.startMs, hasMidnight: range.hasMidnight,
            cost: daily[i].cost, tokens: daily[i].tokens,
            incompleteRequests: daily[i].incompleteRequests})
    }
    days.sort(function(left, right) { return left.utcMs - right.utcMs })
    // A date reported twice cannot be attributed honestly: summing both would
    // double count it and picking one would guess.
    for (var d = 1; d < days.length; d++) {
        if (days[d].utcMs === days[d - 1].utcMs) {
            return []
        }
    }
    var scanStartMs = days[0].startMs
    var now = new Date(nowMs)
    var todayUtcMs = Date.UTC(now.getFullYear(), now.getMonth(), now.getDate())
    var todayNoon = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 12)
    var todayMidnight = new Date(now.getFullYear(), now.getMonth(), now.getDate())
    var todayStartMs = todayMidnight.getFullYear() === now.getFullYear()
        && todayMidnight.getMonth() === now.getMonth()
        && todayMidnight.getDate() === now.getDate()
        && isLocalMidnight(todayMidnight.getTime())
        ? todayMidnight.getTime()
        : todayNoon.getTime()
    // The history ends on the day it was scanned. A scan from before today,
    // such as one taken before midnight, saw only part of that day, so its
    // amounts are a lower bound even though the date is present.
    if (days[days.length - 1].utcMs < todayUtcMs) {
        days[days.length - 1].scanIncomplete = true
    }

    var count = typeof limit === "number" && limit >= 1 ? Math.min(Math.floor(limit), maximumWindows) : maximumWindows
    var result = []
    for (var index = 0; index < count; index++) {
        var endMs = resetsAtMs - index * windowMs
        var startMs = endMs - windowMs
        // The first local midnight attributed to this window must have been
        // scanned; otherwise this and every older window is truncated.
        var firstMidnight = new Date(startMs)
        if (!isLocalMidnight(startMs)) {
            firstMidnight = new Date(firstMidnight.getFullYear(), firstMidnight.getMonth(), firstMidnight.getDate() + 1)
        }
        if (firstMidnight.getTime() < scanStartMs) {
            break
        }
        var attributed = days.filter(function(day) {
            return day.hasMidnight && day.startMs >= startMs && day.startMs < endMs && day.utcMs <= todayUtcMs
        })
        // Right after a mid-day reset the current window holds no local
        // midnight yet: today belongs to the previous window. Skip it rather
        // than stop, or every earlier week would disappear with it.
        if (attributed.length === 0) {
            continue
        }
        var expected = expectedDayCount(firstMidnight, endMs, scanStartMs, todayStartMs)
        if (expected === null) {
            break
        }
        var cost = metricTotal(attributed, "cost", expected)
        var tokens = metricTotal(attributed, "tokens", expected)
        result.push({
            startMs: startMs,
            endMs: endMs,
            current: index === 0,
            startEstimated: !isLocalMidnight(startMs),
            endEstimated: !isLocalMidnight(endMs),
            dayCount: attributed.length,
            cost: cost.value,
            costPartial: cost.partial,
            tokens: tokens.value,
            tokensPartial: tokens.partial
        })
    }
    return result
}

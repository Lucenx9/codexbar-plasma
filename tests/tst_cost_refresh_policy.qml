import QtQuick
import QtTest
import "../contents/ui/CostRefreshPolicy.js" as CostRefreshPolicy

TestCase {
    name: "CostRefreshPolicy"

    readonly property double hourMs: 60 * 60 * 1000

    function test_missingCommandClearsEvenForAForcedRefresh() {
        compare(CostRefreshPolicy.refreshAction(false, true, true, CostRefreshPolicy.scanAttempt(0), hourMs), "clear")
    }

    function test_firstAutomaticRefreshStartsImmediately() {
        compare(CostRefreshPolicy.refreshAction(true, false, false, null, 0), "start")
    }

    function test_automaticRefreshWaitsForTheHourlyBoundary() {
        compare(CostRefreshPolicy.refreshAction(true, false, false, CostRefreshPolicy.scanAttempt(0), hourMs - 1), "keep")
        compare(CostRefreshPolicy.refreshAction(true, false, false, CostRefreshPolicy.scanAttempt(0), hourMs), "start")
    }

    // The controller's repeating timer starts before the first scan records
    // its attempt. Polling at the full interval lands just short of the
    // cooldown and skips a whole hour; the check cadence must stay finer.
    function test_automaticChecksStartWithinOneCheckOfTheInterval() {
        var checkMs = CostRefreshPolicy.automaticRefreshCheckIntervalMs
        verify(checkMs > 0)
        var attemptMs = 5
        var startedMs = -1
        for (var tickMs = checkMs; tickMs <= 3 * hourMs && startedMs < 0; tickMs += checkMs) {
            if (CostRefreshPolicy.refreshAction(true, false, false, CostRefreshPolicy.scanAttempt(attemptMs), tickMs) === "start")
                startedMs = tickMs
        }
        verify(startedMs > 0)
        verify(startedMs - attemptMs <= hourMs + 60 * 1000, String(startedMs))
    }

    function test_automaticRefreshNeverReplacesAnActiveScan() {
        compare(CostRefreshPolicy.refreshAction(true, true, false, CostRefreshPolicy.scanAttempt(0), hourMs), "keep")
    }

    function test_forcedRefreshMayReplaceAnActiveScan() {
        compare(CostRefreshPolicy.refreshAction(true, true, true, CostRefreshPolicy.scanAttempt(0), 1), "start")
    }

    function test_clockRollbackReestablishesTheHourlyBaseline() {
        compare(CostRefreshPolicy.refreshAction(true, false, false, CostRefreshPolicy.scanAttempt(hourMs), 0), "start")
    }

    function test_invalidClockKeepsTheCurrentState() {
        compare(CostRefreshPolicy.refreshAction(true, false, false, CostRefreshPolicy.scanAttempt(0), NaN), "keep")
    }

    function test_bucketDayGroupsOneLocalDay() {
        var now = new Date()
        var evening = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 23, 55, 0, 0).getTime()
        var night = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 23, 59, 0, 0).getTime()
        var morning = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 0, 5, 0, 0).getTime()
        var nextMorning = evening + 10 * 60 * 1000
        compare(CostRefreshPolicy.bucketDayForMs(evening), CostRefreshPolicy.bucketDayForMs(night))
        verify(CostRefreshPolicy.bucketDayForMs(evening).length > 0)
        verify(CostRefreshPolicy.bucketDayForMs(morning).length > 0)
        verify(CostRefreshPolicy.bucketDayForMs(evening) !== CostRefreshPolicy.bucketDayForMs(nextMorning))
        compare(CostRefreshPolicy.bucketDayForMs(-1), "")
        compare(CostRefreshPolicy.bucketDayForMs(NaN), "")
    }

    function test_newBucketDayNeedsTwoValidDays() {
        var now = new Date()
        var evening = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 23, 55, 0, 0).getTime()
        var nextMorning = evening + 10 * 60 * 1000
        var attempt = CostRefreshPolicy.scanAttempt(evening)
        verify(CostRefreshPolicy.isNewBucketDay(attempt, nextMorning))
        verify(!CostRefreshPolicy.isNewBucketDay(attempt, evening + 2 * 60 * 1000))
        verify(!CostRefreshPolicy.isNewBucketDay(null, nextMorning))
        verify(!CostRefreshPolicy.isNewBucketDay(attempt, NaN))
    }

    function test_dayChangeRefreshesEvenWithinTheHour() {
        var now = new Date()
        var evening = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 23, 55, 0, 0).getTime()
        var nextMorning = evening + 10 * 60 * 1000
        compare(CostRefreshPolicy.refreshAction(true, false, false, CostRefreshPolicy.scanAttempt(evening), nextMorning), "start")
    }

    function test_timeZoneChangeMovesTheLocalDayWithinTheHour() {
        var now = new Date(2026, 11, 4, 0, 31).getTime()
        var attempt = now - 60 * 1000
        // The previous time zone could have been on either side of the date line.
        compare(CostRefreshPolicy.refreshAction(true, false, false, { atMs: attempt, day: "2026-12-03" }, now), "start")
        compare(CostRefreshPolicy.refreshAction(true, false, false, { atMs: attempt, day: "2026-12-05" }, now), "start")
        compare(CostRefreshPolicy.refreshAction(true, false, false, CostRefreshPolicy.scanAttempt(attempt), now), "keep")
    }

    function test_dayChangeNeverReplacesAnActiveScan() {
        var now = new Date()
        var evening = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 23, 55, 0, 0).getTime()
        var nextMorning = evening + 10 * 60 * 1000
        compare(CostRefreshPolicy.refreshAction(true, true, false, CostRefreshPolicy.scanAttempt(evening), nextMorning), "keep")
        compare(CostRefreshPolicy.refreshAction(false, true, true, CostRefreshPolicy.scanAttempt(evening), nextMorning), "clear")
    }
}

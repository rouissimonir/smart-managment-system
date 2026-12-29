import XCTest
@testable import Wasl

final class SchedulerTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    func testIndependentSuccessAdvancesStageAndUsesCurrentInterval() {
        let day = "2026-12-01"
        let attempt = makeAttempt(day: day, outcome: .independent, hint: 0)
        let items = Scheduler.replay(attempts: [attempt], calendar: calendar)
        XCTAssertEqual(items[attempt.boundaryKey]?.stage, 1)
        XCTAssertEqual(items[attempt.boundaryKey]?.dueDay, "2026-12-02")
    }

    func testAssistanceResetsToTomorrow() {
        let first = makeAttempt(day: "2026-12-01", outcome: .independent, hint: 0, time: 1)
        let second = makeAttempt(day: "2026-12-02", outcome: .assisted, hint: 2, time: 2)
        let items = Scheduler.replay(attempts: [first, second], calendar: calendar)
        XCTAssertEqual(items[first.boundaryKey]?.stage, 0)
        XCTAssertEqual(items[first.boundaryKey]?.dueDay, "2026-12-03")
    }

    func testSameDayPositiveChangeHappensOnce() {
        let first = makeAttempt(day: "2026-12-01", outcome: .independent, hint: 0, time: 1)
        let second = makeAttempt(day: "2026-12-01", outcome: .independent, hint: 0, time: 2)
        let items = Scheduler.replay(attempts: [first, second], calendar: calendar)
        XCTAssertEqual(items[first.boundaryKey]?.stage, 1)
    }

    func testIgnoredAndUncertainDoNotChangeSchedule() {
        let assisted = makeAttempt(day: "2026-12-01", outcome: .assisted, hint: 1, time: 1)
        var ignored = makeAttempt(day: "2026-12-02", outcome: .independent, hint: 0, time: 2)
        ignored.ignored = true
        let uncertain = makeAttempt(day: "2026-12-02", outcome: .uncertain, hint: 0, time: 3)
        let items = Scheduler.replay(attempts: [assisted, ignored, uncertain], calendar: calendar)
        XCTAssertEqual(items[assisted.boundaryKey]?.dueDay, "2026-12-02")
        XCTAssertEqual(items[assisted.boundaryKey]?.stage, 0)
    }

    func testUndoReplaysRemainingAttempts() {
        let first = makeAttempt(day: "2026-12-01", outcome: .assisted, hint: 2, time: 1)
        var second = makeAttempt(day: "2026-12-02", outcome: .independent, hint: 0, time: 2)
        second.ignored = true
        let items = Scheduler.replay(attempts: [first, second], calendar: calendar)
        XCTAssertEqual(items[first.boundaryKey]?.stage, 0)
        XCTAssertEqual(items[first.boundaryKey]?.dueDay, "2026-12-02")
    }

    func testEditionKeysStaySeparate() {
        let hafs = makeAttempt(day: "2026-12-01", outcome: .assisted, hint: 1, key: "hafs-tanzil-uthmani-1.1|1.1|67|4|5")
        let other = makeAttempt(day: "2026-12-01", outcome: .independent, hint: 0, key: "other|1|67|4|5")
        let items = Scheduler.replay(attempts: [hafs, other], calendar: calendar)
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[hafs.boundaryKey]?.stage, 0)
        XCTAssertEqual(items[other.boundaryKey]?.stage, 1)
    }

    func testDaylightSavingUsesLocalCalendarDays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let start = LocalDay(value: "2026-03-07")
        XCTAssertEqual(start.adding(days: 1, calendar: calendar).value, "2026-03-08")
        XCTAssertEqual(start.adding(days: 2, calendar: calendar).value, "2026-03-09")
    }

    func testLaterIndependentRecallCountsFirstRetestOnly() {
        let assisted = makeAttempt(day: "2026-12-01", outcome: .assisted, hint: 2, time: 1)
        let later = makeAttempt(day: "2026-12-02", outcome: .independent, hint: 0, time: 2)
        let again = makeAttempt(day: "2026-12-03", outcome: .assisted, hint: 1, time: 3)
        let metric = ProductMetric.laterIndependentRecall(attempts: [assisted, later, again])
        XCTAssertEqual(metric.independentFirstTries, 1)
        XCTAssertEqual(metric.retestedAssisted, 1)
        XCTAssertEqual(metric.pending, 0)
    }

    private func makeAttempt(
        day: String,
        outcome: AttemptOutcome,
        hint: Int,
        time: TimeInterval = 0,
        key: String = "hafs-tanzil-uthmani-1.1|1.1|67|4|5"
    ) -> AttemptRecord {
        AttemptRecord(
            id: UUID(),
            sessionID: UUID(),
            boundaryKey: key,
            time: Date(timeIntervalSince1970: time),
            localDay: day,
            outcome: outcome,
            hintLevel: hint,
            evidenceSource: .manual,
            ignored: false
        )
    }
}

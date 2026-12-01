import Foundation
import XCTest
@testable import BreakTimerCore

final class DailyLearningLedgerTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(
            year: year, month: month, day: day, hour: hour, minute: minute
        ))!
    }

    func testAddsSeparateLearningIntervalsOnTheSameDay() {
        var ledger = DailyLearningLedger()
        ledger.record(from: date(2026, 11, 16, 9), to: date(2026, 11, 16, 10), calendar: calendar)
        ledger.record(from: date(2026, 11, 16, 10, 15), to: date(2026, 11, 16, 10, 45), calendar: calendar)

        XCTAssertEqual(ledger.total(on: date(2026, 11, 16), calendar: calendar), 5_400)
        XCTAssertEqual(ledger.total(on: date(2026, 11, 17), calendar: calendar), 0)
        XCTAssertEqual(ledger.totals["2026-11-16"], 5_400)
    }

    func testSplitsAtLocalMidnight() {
        var ledger = DailyLearningLedger()
        ledger.record(from: date(2026, 11, 16, 23, 45), to: date(2026, 11, 17, 0, 30), calendar: calendar)

        XCTAssertEqual(ledger.total(on: date(2026, 11, 16), calendar: calendar), 900)
        XCTAssertEqual(ledger.total(on: date(2026, 11, 17), calendar: calendar), 1_800)
    }

    func testMidnightEndDoesNotCreateAnEmptyNextDay() {
        var ledger = DailyLearningLedger()
        ledger.record(from: date(2026, 11, 16, 23), to: date(2026, 11, 17), calendar: calendar)

        XCTAssertEqual(ledger.totals.count, 1)
        XCTAssertEqual(ledger.total(on: date(2026, 11, 16), calendar: calendar), 3_600)
    }

    func testSpringDSTDayRecordsTwentyThreeHours() {
        var ledger = DailyLearningLedger()
        ledger.record(from: date(2026, 3, 29), to: date(2026, 3, 30), calendar: calendar)

        XCTAssertEqual(ledger.total(on: date(2026, 3, 29), calendar: calendar), 23 * 3_600)
    }

    func testAutumnDSTDayRecordsTwentyFiveHours() {
        var ledger = DailyLearningLedger()
        ledger.record(from: date(2026, 10, 25), to: date(2026, 10, 26), calendar: calendar)

        XCTAssertEqual(ledger.total(on: date(2026, 10, 25), calendar: calendar), 25 * 3_600)
    }

    func testSplitsMultipleDaysWithDST() {
        var ledger = DailyLearningLedger()
        ledger.record(from: date(2026, 3, 28, 23), to: date(2026, 3, 30, 1), calendar: calendar)

        XCTAssertEqual(ledger.total(on: date(2026, 3, 28), calendar: calendar), 3_600)
        XCTAssertEqual(ledger.total(on: date(2026, 3, 29), calendar: calendar), 23 * 3_600)
        XCTAssertEqual(ledger.total(on: date(2026, 3, 30), calendar: calendar), 3_600)
    }

    func testIgnoresZeroAndNegativeIntervals() {
        var ledger = DailyLearningLedger()
        let start = date(2026, 11, 16, 10)
        ledger.record(from: start, to: start, calendar: calendar)
        ledger.record(from: start, to: start.addingTimeInterval(-60), calendar: calendar)

        XCTAssertTrue(ledger.totals.isEmpty)
    }

    func testPersistsAccumulatedTotalsThroughCodable() throws {
        var ledger = DailyLearningLedger()
        ledger.record(from: date(2026, 11, 16, 9), to: date(2026, 11, 16, 10), calendar: calendar)

        let restored = try JSONDecoder().decode(
            DailyLearningLedger.self, from: JSONEncoder().encode(ledger)
        )

        XCTAssertEqual(restored, ledger)
        XCTAssertEqual(restored.total(on: date(2026, 11, 16), calendar: calendar), 3_600)
    }
}

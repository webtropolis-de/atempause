import Foundation
import XCTest
@testable import BreakTimerCore

final class BreakScheduleTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0, year: Int = 2026, month: Int = 11) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    func testWeekdayScheduleAndExactBoundaries() {
        let settings = BreakSettings(scheduleEnabled: true)
        XCTAssertFalse(settings.isActive(at: date(16, 8, 59), calendar: calendar))
        XCTAssertTrue(settings.isActive(at: date(16, 9), calendar: calendar))
        XCTAssertFalse(settings.isActive(at: date(16, 18), calendar: calendar))
        XCTAssertFalse(settings.isActive(at: date(21, 12), calendar: calendar))
        XCTAssertEqual(settings.nextActiveDate(after: date(20, 19), calendar: calendar), date(23, 9))
        XCTAssertEqual(settings.nextBoundary(after: date(16, 10), calendar: calendar), date(16, 18))
    }

    func testOvernightWindowBelongsToItsStartingWeekday() {
        let settings = BreakSettings(
            scheduleEnabled: true,
            scheduleStartMinutes: 22 * 60,
            scheduleEndMinutes: 2 * 60,
            weekdays: [6]
        )
        XCTAssertTrue(settings.isActive(at: date(20, 23), calendar: calendar))
        XCTAssertTrue(settings.isActive(at: date(21, 1), calendar: calendar))
        XCTAssertFalse(settings.isActive(at: date(21, 2), calendar: calendar))
        XCTAssertFalse(settings.isActive(at: date(21, 23), calendar: calendar))
        XCTAssertEqual(settings.nextBoundary(after: date(20, 23), calendar: calendar), date(21, 2))
    }

    func testEmptyWeekdaysNeverWake() {
        let settings = BreakSettings(scheduleEnabled: true, weekdays: [])
        let session = BreakSession(settings: settings, now: date(16, 10), calendar: calendar)
        XCTAssertEqual(session.phase, .outsideSchedule)
        XCTAssertNil(session.nextWakeDate(after: date(16, 10), calendar: calendar))
    }

    func testEqualTimesCreateFullCalendarDayWindow() {
        let settings = BreakSettings(
            scheduleEnabled: true,
            scheduleStartMinutes: 9 * 60,
            scheduleEndMinutes: 9 * 60,
            weekdays: [2]
        )
        XCTAssertFalse(settings.isActive(at: date(16, 8), calendar: calendar))
        XCTAssertTrue(settings.isActive(at: date(16, 9), calendar: calendar))
        XCTAssertTrue(settings.isActive(at: date(17, 8), calendar: calendar))
        XCTAssertFalse(settings.isActive(at: date(17, 9), calendar: calendar))
    }

    func testScheduleCloseDropsUnconfirmedReminderButPreservesActiveBreak() {
        let settings = BreakSettings(workMinutes: 30, breakMinutes: 3, scheduleEnabled: true)
        var session = BreakSession(settings: settings, now: date(16, 17, 59), calendar: calendar)
        XCTAssertEqual(session.nextWakeDate(after: date(16, 17, 59), calendar: calendar), date(16, 18))
        session.refresh(at: date(16, 18), calendar: calendar)
        XCTAssertEqual(session.phase, .outsideSchedule)
        XCTAssertEqual(session.nextWakeDate(after: date(16, 18), calendar: calendar), date(17, 9))

        session.refresh(at: date(17, 9), calendar: calendar)
        XCTAssertEqual(session.phase, .working)
        XCTAssertEqual(session.remaining(at: date(17, 9)), 1800)

        var activeBreak = BreakSession(settings: settings, now: date(16, 17, 59), calendar: calendar)
        XCTAssertTrue(activeBreak.startBreak(at: date(16, 17, 59), calendar: calendar))
        activeBreak.refresh(at: date(16, 18, 2), calendar: calendar)
        XCTAssertEqual(activeBreak.phase, .readyToReturn)
        XCTAssertTrue(activeBreak.checkIn(at: date(16, 18, 3), calendar: calendar))
        XCTAssertEqual(activeBreak.phase, .outsideSchedule)
        XCTAssertEqual(activeBreak.completedBreaks, 1)
    }

    func testDaylightSavingUsesLocalClockAcrossShortDay() {
        let settings = BreakSettings(
            scheduleEnabled: true,
            scheduleStartMinutes: 22 * 60,
            scheduleEndMinutes: 4 * 60,
            weekdays: [7]
        )
        let saturday = date(28, 23, year: 2026, month: 3)
        let sundayEnd = date(29, 4, year: 2026, month: 3)
        XCTAssertTrue(settings.isActive(at: date(29, 3, 30, year: 2026, month: 3), calendar: calendar))
        XCTAssertFalse(settings.isActive(at: sundayEnd, calendar: calendar))
        XCTAssertEqual(settings.nextBoundary(after: saturday, calendar: calendar), sundayEnd)
    }

    func testSettingsNormalizationProtectsCorruptValues() {
        let settings = BreakSettings(
            workMinutes: -50,
            breakMinutes: 600,
            snoozeMinutes: 0,
            scheduleStartMinutes: -10,
            scheduleEndMinutes: 3000,
            weekdays: [0, 2, 99]
        )
        XCTAssertEqual(settings.workMinutes, 5)
        XCTAssertEqual(settings.breakMinutes, 120)
        XCTAssertEqual(settings.snoozeMinutes, 1)
        XCTAssertEqual(settings.scheduleStartMinutes, 0)
        XCTAssertEqual(settings.scheduleEndMinutes, 1439)
        XCTAssertEqual(settings.weekdays, [2])
    }
}

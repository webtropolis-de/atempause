import Foundation
import XCTest
@testable import BreakTimerCore

final class SessionReminderTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    func testWarningOccursOnceBeforeActualBreak() {
        let session = BreakSession(now: start)
        var reminders = SessionReminders()
        reminders.reset(at: start)
        let warningAt = start.addingTimeInterval(59 * 60)
        let breakAt = start.addingTimeInterval(60 * 60)
        XCTAssertEqual(reminders.nextWakeDate(session: session, after: start), warningAt)
        XCTAssertNil(reminders.evaluate(session: session, at: warningAt.addingTimeInterval(-1)))
        XCTAssertEqual(reminders.evaluate(session: session, at: warningAt), .prewarning(breakAt: breakAt, kind: .regular))
        XCTAssertNil(reminders.evaluate(session: session, at: warningAt.addingTimeInterval(20)))
        XCTAssertNil(reminders.nextWakeDate(session: session, after: warningAt))
    }

    func testWarningUsesNewDeadlineAfterSnooze() {
        var session = BreakSession(now: start)
        var reminders = SessionReminders()
        reminders.reset(at: start)
        let due = start.addingTimeInterval(60 * 60)
        _ = reminders.evaluate(session: session, at: due.addingTimeInterval(-60))
        session.snooze(at: due)
        let postponed = due.addingTimeInterval(5 * 60)
        XCTAssertEqual(reminders.nextWakeDate(session: session, after: due), postponed.addingTimeInterval(-60))
        XCTAssertEqual(reminders.evaluate(session: session, at: postponed.addingTimeInterval(-60)),
                       .prewarning(breakAt: postponed, kind: .regular))
    }

    func testResetPreservesWarningDeduplicationAndNewDeadlineStillWarns() {
        var session = BreakSession(now: start)
        var reminders = SessionReminders()
        reminders.reset(at: start)
        let due = start.addingTimeInterval(60 * 60)
        XCTAssertEqual(reminders.evaluate(session: session, at: due.addingTimeInterval(-60)),
                       .prewarning(breakAt: due, kind: .regular))

        let resetAt = due.addingTimeInterval(-30)
        reminders.reset(at: resetAt)
        XCTAssertNil(reminders.evaluate(session: session, at: resetAt))
        XCTAssertNil(reminders.nextWakeDate(session: session, after: resetAt))

        session.snooze(at: due)
        let postponed = due.addingTimeInterval(5 * 60)
        reminders.reset(at: due)
        XCTAssertEqual(reminders.evaluate(session: session, at: postponed.addingTimeInterval(-60)),
                       .prewarning(breakAt: postponed, kind: .regular))
    }

    func testWarningNamesEarlierLunchAndExactDeadlineTie() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 12)))
        for work in [30, 90] {
            let settings = BreakSettings(workMinutes: work, lunchEnabled: true)
            let session = BreakSession(settings: settings, now: start, calendar: calendar)
            var reminders = SessionReminders()
            reminders.reset(at: start)
            let lunch = start.addingTimeInterval(30 * 60)
            XCTAssertEqual(reminders.nextWakeDate(session: session, after: start, calendar: calendar), lunch.addingTimeInterval(-60))
            XCTAssertEqual(reminders.evaluate(session: session, at: lunch.addingTimeInterval(-60), calendar: calendar),
                           .prewarning(breakAt: lunch, kind: .lunch))
        }
    }

    func testNoLateWarningAtOrAfterDeadline() {
        var session = BreakSession(now: start)
        var reminders = SessionReminders()
        reminders.reset(at: start)
        let due = start.addingTimeInterval(60 * 60)
        XCTAssertNil(reminders.evaluate(session: session, at: due))
        XCTAssertNil(reminders.nextWakeDate(session: session, after: due))
        session.refresh(at: due)
        XCTAssertNil(reminders.evaluate(session: session, at: due.addingTimeInterval(10)))
        XCTAssertNil(reminders.nextWakeDate(session: session, after: due.addingTimeInterval(10)))
    }

    func testEyeBreaksAreOptIn() {
        let session = BreakSession(settings: BreakSettings(prewarningEnabled: false), now: start)
        var reminders = SessionReminders()
        reminders.reset(at: start)
        XCTAssertNil(reminders.evaluate(session: session, at: start.addingTimeInterval(20 * 60)))
        XCTAssertNil(reminders.nextWakeDate(session: session, after: start))
    }

    func testEyeCadenceDoesNotReplayMissedReminders() {
        let session = BreakSession(settings: BreakSettings(workMinutes: 180, prewarningEnabled: false, eyeBreaksEnabled: true), now: start)
        var reminders = SessionReminders()
        reminders.reset(at: start)
        let first = start.addingTimeInterval(20 * 60)
        XCTAssertEqual(reminders.nextWakeDate(session: session, after: start), first)
        XCTAssertEqual(reminders.evaluate(session: session, at: first), .eyeBreak(seconds: 20))
        XCTAssertNil(reminders.evaluate(session: session, at: first.addingTimeInterval(1)))
        let late = start.addingTimeInterval(70 * 60)
        XCTAssertEqual(reminders.evaluate(session: session, at: late), .eyeBreak(seconds: 20))
        XCTAssertEqual(reminders.nextWakeDate(session: session, after: late), start.addingTimeInterval(90 * 60))
    }

    func testWarningWinsOverEyeBreakAndSuppressesFurtherEyeInWarningWindow() {
        let session = BreakSession(settings: BreakSettings(eyeBreaksEnabled: true, eyeBreakIntervalMinutes: 59), now: start)
        var reminders = SessionReminders()
        reminders.reset(at: start)
        let warning = start.addingTimeInterval(59 * 60)
        XCTAssertEqual(reminders.evaluate(session: session, at: warning),
                       .prewarning(breakAt: start.addingTimeInterval(60 * 60), kind: .regular))
        XCTAssertNil(reminders.evaluate(session: session, at: warning.addingTimeInterval(10)))
        XCTAssertNil(reminders.nextWakeDate(session: session, after: warning))
    }

    func testEyeReminderDoesNotOutlastUpcomingBreak() {
        let session = BreakSession(settings: BreakSettings(prewarningEnabled: false, eyeBreaksEnabled: true, eyeBreakIntervalMinutes: 60), now: start)
        var reminders = SessionReminders()
        reminders.reset(at: start)
        XCTAssertNil(reminders.nextWakeDate(session: session, after: start))
        XCTAssertNil(reminders.evaluate(session: session, at: start.addingTimeInterval(60 * 60)))
    }

    func testExamSleepAndConfirmedPauseDoNotProduceAdvisories() {
        let configurations = [
            BreakSettings(eyeBreaksEnabled: true, examMode: true),
            BreakSettings(eyeBreaksEnabled: true)
        ]
        for configuration in configurations {
            var session = BreakSession(settings: configuration, now: start)
            if !configuration.examMode { session.systemWillSleep(at: start) }
            var reminders = SessionReminders()
            reminders.reset(at: start)
            XCTAssertNil(reminders.evaluate(session: session, at: start.addingTimeInterval(59 * 60)))
            XCTAssertNil(reminders.nextWakeDate(session: session, after: start))
        }
        var resting = BreakSession(settings: BreakSettings(eyeBreaksEnabled: true), now: start)
        resting.startBreak(at: start)
        var reminders = SessionReminders()
        reminders.reset(at: start)
        XCTAssertNil(reminders.evaluate(session: resting, at: start.addingTimeInterval(59 * 60)))
        XCTAssertNil(reminders.nextWakeDate(session: resting, after: start))
    }

    func testResetStartsNewEyeIntervalAndNeverChangesSession() {
        let session = BreakSession(settings: BreakSettings(prewarningEnabled: false, eyeBreaksEnabled: true), now: start)
        let original = session
        var reminders = SessionReminders()
        reminders.reset(at: start)
        _ = reminders.evaluate(session: session, at: start.addingTimeInterval(20 * 60))
        let resumed = start.addingTimeInterval(25 * 60)
        reminders.reset(at: resumed)
        XCTAssertEqual(reminders.nextWakeDate(session: session, after: resumed), start.addingTimeInterval(45 * 60))
        XCTAssertEqual(session, original)
    }
}

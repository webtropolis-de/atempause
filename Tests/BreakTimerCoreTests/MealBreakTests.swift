import Foundation
import XCTest
@testable import BreakTimerCore

final class MealBreakTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }

    private func date(_ day: Int = 16, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    private var settings: BreakSettings {
        BreakSettings(workMinutes: 90, breakMinutes: 15, lunchEnabled: true)
    }

    func testLunchBecomesDueAndNeedsBothConfirmations() {
        var session = BreakSession(settings: settings, now: date(16, 12), calendar: calendar)
        XCTAssertEqual(session.nextWakeDate(after: date(16, 12), calendar: calendar), date(16, 12, 30))
        session.refresh(at: date(16, 12, 30), calendar: calendar)
        XCTAssertEqual(session.phase, .breakDue)
        XCTAssertEqual(session.breakKind, .lunch)
        XCTAssertTrue(session.isLearning)
        XCTAssertTrue(session.startBreak(at: date(16, 12, 35), calendar: calendar))
        XCTAssertEqual(session.deadline, date(16, 13, 5))
        XCTAssertEqual(session.breakKind, .lunch)
        XCTAssertFalse(session.isLearning)
        session.refresh(at: date(16, 13, 5), calendar: calendar)
        XCTAssertEqual(session.phase, .readyToReturn)
        XCTAssertTrue(session.checkIn(at: date(16, 13, 5), calendar: calendar))
        XCTAssertEqual(session.phase, .working)
        XCTAssertEqual(session.breakKind, .regular)
    }

    func testLunchSnoozeDoesNotImmediatelyTriggerAgainAndKeepsItsDuration() {
        var session = BreakSession(settings: settings, now: date(16, 12), calendar: calendar)
        session.refresh(at: date(16, 12, 58), calendar: calendar)
        XCTAssertTrue(session.snooze(at: date(16, 12, 58), calendar: calendar))
        XCTAssertEqual(session.phase, .working)
        XCTAssertEqual(session.nextWakeDate(after: date(16, 12, 58), calendar: calendar), date(16, 13, 3))
        session.refresh(at: date(16, 12, 59), calendar: calendar)
        XCTAssertEqual(session.phase, .working)
        session.refresh(at: date(16, 13, 3), calendar: calendar)
        XCTAssertEqual(session.phase, .breakDue)
        XCTAssertEqual(session.breakKind, .lunch)
        session.startBreak(at: date(16, 13, 3), calendar: calendar)
        XCTAssertEqual(session.deadline, date(16, 13, 33))
    }

    func testSleepingPastSnoozedLunchRestoresRemainingWorkWithoutCatchUp() {
        var session = BreakSession(settings: settings, now: date(16, 12), calendar: calendar)
        XCTAssertTrue(session.snooze(at: date(16, 12, 58), calendar: calendar))
        session.systemWillSleep(at: date(16, 12, 59))
        session.systemDidWake(at: date(16, 14), calendar: calendar)
        XCTAssertEqual(session.phase, .working)
        XCTAssertEqual(session.breakKind, .regular)
        XCTAssertEqual(session.remaining(at: date(16, 14)), 31 * 60)
        XCTAssertEqual(session.nextWakeDate(after: date(16, 14), calendar: calendar), date(16, 14, 31))
        session.refresh(at: date(16, 14, 4), calendar: calendar)
        XCTAssertEqual(session.phase, .working)
    }

    func testProgressUsesSameEarlierLunchDeadlineAsCountdown() {
        var session = BreakSession(settings: settings, now: date(16, 12), calendar: calendar)
        XCTAssertEqual(session.nextBreakDate(after: date(16, 12, 15), calendar: calendar), date(16, 12, 30))
        XCTAssertEqual(session.progressToNextBreak(at: date(16, 12, 15), calendar: calendar), 0.5, accuracy: 0.0001)
        XCTAssertEqual(session.progressToNextBreak(at: date(16, 11, 55), calendar: calendar), 0, accuracy: 0.0001)
        XCTAssertEqual(session.progressToNextBreak(at: date(16, 12, 30), calendar: calendar), 1, accuracy: 0.0001)
        session.systemWillSleep(at: date(16, 12, 15))
        XCTAssertEqual(session.progressToNextBreak(at: date(16, 14), calendar: calendar), session.progress(at: date(16, 14)), accuracy: 0.0001)
    }

    func testConfirmedRegularBreakCoveringLunchIsNotExtendedOrRepeated() {
        var session = BreakSession(settings: settings, now: date(16, 12), calendar: calendar)
        session.startBreak(at: date(16, 12, 25), calendar: calendar)
        let deadline = session.deadline
        session.refresh(at: date(16, 12, 30), calendar: calendar)
        XCTAssertEqual(session.phase, .resting)
        XCTAssertEqual(session.breakKind, .regular)
        XCTAssertEqual(session.deadline, deadline)
        session.checkIn(at: date(16, 12, 40), calendar: calendar)
        session.refresh(at: date(16, 12, 41), calendar: calendar)
        XCTAssertEqual(session.phase, .working)
        XCTAssertEqual(session.deadline, date(16, 14, 10))
    }

    func testReadyToReturnCoveringLunchDoesNotRequireAnotherBreak() {
        var session = BreakSession(settings: settings, now: date(16, 11), calendar: calendar)
        session.startBreak(at: date(16, 12), calendar: calendar)
        session.refresh(at: date(16, 12, 15), calendar: calendar)
        XCTAssertEqual(session.phase, .readyToReturn)
        session.checkIn(at: date(16, 12, 45), calendar: calendar)
        session.refresh(at: date(16, 12, 46), calendar: calendar)
        XCTAssertEqual(session.phase, .working)
    }

    func testSleepPastLunchDoesNotCatchUpMissedReminder() {
        var session = BreakSession(settings: settings, now: date(16, 12), calendar: calendar)
        session.systemWillSleep(at: date(16, 12, 10))
        session.systemDidWake(at: date(16, 14), calendar: calendar)
        XCTAssertEqual(session.phase, .working)
        XCTAssertEqual(session.breakKind, .regular)
        XCTAssertEqual(session.remaining(at: date(16, 14)), 80 * 60)
    }

    func testSleepingWithUnconfirmedLunchRestoresRemainingRegularWork() {
        var session = BreakSession(settings: settings, now: date(16, 12), calendar: calendar)
        session.refresh(at: date(16, 12, 30), calendar: calendar)
        session.systemWillSleep(at: date(16, 12, 30))
        session.systemDidWake(at: date(16, 14), calendar: calendar)
        XCTAssertEqual(session.phase, .working)
        XCTAssertEqual(session.breakKind, .regular)
        XCTAssertEqual(session.remaining(at: date(16, 14)), 60 * 60)
    }

    func testSuspensionAndSchedulePreventLunchAlerts() {
        var session = BreakSession(settings: settings, now: date(16, 12), calendar: calendar)
        session.suspend(at: date(16, 12, 10), calendar: calendar)
        XCTAssertNil(session.nextWakeDate(after: date(16, 12, 10), calendar: calendar))
        session.refresh(at: date(16, 12, 30), calendar: calendar)
        XCTAssertEqual(session.phase, .suspended)
        session.resume(at: date(16, 12, 35), calendar: calendar)
        XCTAssertEqual(session.phase, .breakDue)
        XCTAssertEqual(session.breakKind, .lunch)

        var scheduled = settings
        scheduled.scheduleEnabled = true
        scheduled.scheduleEndMinutes = 12 * 60
        var outside = BreakSession(settings: scheduled, now: date(16, 12, 30), calendar: calendar)
        outside.refresh(at: date(16, 12, 35), calendar: calendar)
        XCTAssertEqual(outside.phase, .outsideSchedule)
        XCTAssertEqual(outside.breakKind, .regular)
    }

    func testManualLunchWorksWithReminderDisabledAndUsesLunchDuration() {
        let configuration = BreakSettings(workMinutes: 90, breakMinutes: 15, lunchDurationMinutes: 45)
        var session = BreakSession(settings: configuration, now: date(16, 11), calendar: calendar)
        XCTAssertTrue(session.startLunchBreak(at: date(16, 11, 30), calendar: calendar))
        XCTAssertEqual(session.breakKind, .lunch)
        XCTAssertEqual(session.phase, .resting)
        XCTAssertEqual(session.deadline, date(16, 12, 15))
    }

    func testManualLunchBeforePlannedTimeDoesNotAppearAsNextBreakAgain() {
        var session = BreakSession(settings: settings, now: date(16, 10), calendar: calendar)
        XCTAssertTrue(session.startLunchBreak(at: date(16, 11), calendar: calendar))
        XCTAssertTrue(session.checkIn(at: date(16, 11, 30), calendar: calendar))
        XCTAssertEqual(session.phase, .working)
        XCTAssertEqual(session.nextBreakDate(after: date(16, 11, 30), calendar: calendar), date(16, 13))
        XCTAssertEqual(session.nextWakeDate(after: date(16, 11, 30), calendar: calendar), date(16, 13))
        session.refresh(at: date(16, 12, 30), calendar: calendar)
        XCTAssertEqual(session.phase, .working)
        XCTAssertEqual(session.remaining(at: date(16, 12, 30)), 30 * 60)
    }

    func testDisablingUnconfirmedLunchRestoresOriginalWorkDeadline() {
        var session = BreakSession(settings: settings, now: date(16, 12), calendar: calendar)
        session.refresh(at: date(16, 12, 30), calendar: calendar)
        var changed = settings
        changed.lunchEnabled = false
        session.updateSettings(changed, at: date(16, 12, 35), calendar: calendar)
        XCTAssertEqual(session.phase, .working)
        XCTAssertEqual(session.breakKind, .regular)
        XCTAssertEqual(session.deadline, date(16, 13, 30))
    }

    func testSuspendingDueLunchPreservesWorkTimeWhenPlanIsDisabled() {
        var session = BreakSession(settings: settings, now: date(16, 12), calendar: calendar)
        session.suspend(at: date(16, 12, 30), calendar: calendar)
        var changed = settings
        changed.lunchEnabled = false
        session.updateSettings(changed, at: date(16, 13), calendar: calendar)
        XCTAssertEqual(session.phase, .suspended)
        session.resume(at: date(16, 14), calendar: calendar)
        XCTAssertEqual(session.phase, .working)
        XCTAssertEqual(session.remaining(at: date(16, 14)), 60 * 60)
    }

    func testLunchWindowCanCrossMidnightAndRepeatNextDay() {
        let configuration = BreakSettings(workMinutes: 180, lunchEnabled: true, lunchStartMinutes: 23 * 60 + 30, lunchDurationMinutes: 60)
        let overnight = configuration.lunchInterval(containing: date(17, 0, 10), calendar: calendar)
        XCTAssertEqual(overnight?.start, date(16, 23, 30))
        XCTAssertEqual(overnight?.end, date(17, 0, 30))
        XCTAssertEqual(configuration.nextLunchDate(after: date(17, 0, 10), calendar: calendar), date(17, 23, 30))
    }
}

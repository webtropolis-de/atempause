import Foundation
import XCTest
@testable import BreakTimerCore

final class BreakSessionTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private let legacySettings = BreakSettings(workMinutes: 30, breakMinutes: 3)

    func testLearningIncludesDueReminderButExcludesSleepAndBreak() {
        var session = BreakSession(settings: legacySettings, now: start)
        XCTAssertTrue(session.isLearning)
        let due = start.addingTimeInterval(1800)
        session.refresh(at: due)
        XCTAssertTrue(session.isLearning)
        session.systemWillSleep(at: due)
        XCTAssertFalse(session.isLearning)
        session.systemDidWake(at: due.addingTimeInterval(600))
        XCTAssertTrue(session.isLearning)
        session.startBreak(at: due.addingTimeInterval(600))
        XCTAssertFalse(session.isLearning)
        session.refresh(at: due.addingTimeInterval(780))
        XCTAssertFalse(session.isLearning)
        session.checkIn(at: due.addingTimeInterval(900))
        XCTAssertTrue(session.isLearning)
        session.suspend(at: due.addingTimeInterval(1000))
        XCTAssertFalse(session.isLearning)
    }

    func testBreakRequiresStartAndReturnConfirmation() {
        var session = BreakSession(settings: legacySettings, now: start)
        let due = start.addingTimeInterval(30 * 60)
        session.refresh(at: due)
        XCTAssertEqual(session.phase, .breakDue)
        session.refresh(at: due.addingTimeInterval(600))
        XCTAssertEqual(session.phase, .breakDue)
        XCTAssertFalse(session.checkIn(at: due))
        XCTAssertTrue(session.startBreak(at: due))
        XCTAssertEqual(session.phase, .resting)
        XCTAssertFalse(session.checkIn(at: due.addingTimeInterval(179)))
        let end = due.addingTimeInterval(180)
        session.refresh(at: end)
        XCTAssertEqual(session.phase, .readyToReturn)
        session.refresh(at: end.addingTimeInterval(900))
        XCTAssertEqual(session.phase, .readyToReturn)
        XCTAssertTrue(session.checkIn(at: end.addingTimeInterval(900)))
        XCTAssertEqual(session.phase, .working)
        XCTAssertEqual(session.completedBreaks, 1)
        XCTAssertFalse(session.checkIn(at: end.addingTimeInterval(900)))
        XCTAssertEqual(session.completedBreaks, 1)
    }

    func testSnoozeOnlyWhileDueAndUsesConfiguredDuration() {
        var session = BreakSession(settings: legacySettings, now: start)
        XCTAssertFalse(session.snooze(at: start))
        let due = start.addingTimeInterval(1800)
        XCTAssertTrue(session.snooze(at: due))
        XCTAssertEqual(session.deadline, due.addingTimeInterval(300))
        session.refresh(at: due.addingTimeInterval(300))
        XCTAssertEqual(session.phase, .breakDue)
    }

    func testEarlyBreakIsAllowedButCannotBeSuspended() {
        var session = BreakSession(settings: legacySettings, now: start)
        XCTAssertTrue(session.startBreak(at: start.addingTimeInterval(30)))
        let end = session.deadline
        session.suspend(at: start.addingTimeInterval(60))
        XCTAssertEqual(session.phase, .resting)
        XCTAssertEqual(session.deadline, end)
    }

    func testManualSuspensionPreservesWorkTime() {
        var session = BreakSession(settings: legacySettings, now: start)
        session.suspend(at: start.addingTimeInterval(600))
        XCTAssertEqual(session.phase, .suspended)
        XCTAssertNil(session.nextWakeDate(after: start))
        XCTAssertEqual(session.remaining(at: start.addingTimeInterval(9000)), 1200)
        XCTAssertEqual(session.progress(at: start.addingTimeInterval(9000)), 1.0 / 3, accuracy: 0.0001)
        session.resume(at: start.addingTimeInterval(9000))
        XCTAssertEqual(session.phase, .working)
        XCTAssertEqual(session.remaining(at: start.addingTimeInterval(9000)), 1200)
        XCTAssertEqual(session.progress(at: start.addingTimeInterval(9000)), 1.0 / 3, accuracy: 0.0001)
    }

    func testSleepFreezesWorkButLetsBreakFinish() {
        var session = BreakSession(settings: legacySettings, now: start)
        session.systemWillSleep(at: start.addingTimeInterval(600))
        XCTAssertNil(session.nextWakeDate(after: start))
        session.refresh(at: start.addingTimeInterval(9000))
        XCTAssertEqual(session.phase, .working)
        session.systemDidWake(at: start.addingTimeInterval(9000))
        XCTAssertEqual(session.phase, .working)
        XCTAssertEqual(session.remaining(at: start.addingTimeInterval(9000)), 1200)
        XCTAssertTrue(session.startBreak(at: start.addingTimeInterval(9000)))
        session.systemWillSleep(at: start.addingTimeInterval(9060))
        session.systemDidWake(at: start.addingTimeInterval(9900))
        XCTAssertEqual(session.phase, .readyToReturn)
    }

    func testSettingsOnlyRestartWorkWhenWorkIntervalChanges() {
        var session = BreakSession(settings: legacySettings, now: start)
        var settings = session.settings
        let originalDeadline = session.deadline
        settings.soundEnabled = false
        settings.breakMinutes = 5
        session.updateSettings(settings, at: start.addingTimeInterval(600))
        XCTAssertEqual(session.deadline, originalDeadline)
        settings.workMinutes = 45
        session.updateSettings(settings, at: start.addingTimeInterval(600))
        XCTAssertEqual(session.deadline, start.addingTimeInterval(600 + 2700))
        XCTAssertTrue(session.startBreak(at: start.addingTimeInterval(900)))
        let breakDeadline = session.deadline
        settings.breakMinutes = 1
        session.updateSettings(settings, at: start.addingTimeInterval(930))
        XCTAssertEqual(session.deadline, breakDeadline)
    }

    func testRemainingAndProgressAreClamped() {
        let session = BreakSession(settings: legacySettings, now: start)
        XCTAssertEqual(session.progress(at: start.addingTimeInterval(-60)), 0)
        XCTAssertEqual(session.progress(at: start.addingTimeInterval(900)), 0.5)
        XCTAssertEqual(session.progress(at: start.addingTimeInterval(3600)), 1)
        XCTAssertEqual(session.remaining(at: start.addingTimeInterval(3600)), 0)
    }

    func testEditingWorkIntervalAtDeadlineDoesNotEraseDueReminder() {
        for delay in [0.0, 0.5] {
            var session = BreakSession(settings: legacySettings, now: start)
            var settings = session.settings
            settings.workMinutes = 45
            // Simulates Save arriving before a delayed timer callback at the same deadline.
            let now = start.addingTimeInterval(1800 + delay)
            session.updateSettings(settings, at: now)
            XCTAssertEqual(session.phase, .breakDue)
            XCTAssertNil(session.deadline)
            XCTAssertEqual(session.settings.workMinutes, 45)
        }
    }

    func testSelectedSessionRestartsWorkWithoutChangingOtherPreferences() {
        var session = BreakSession(settings: legacySettings, now: start)
        var selected = SessionPreset.lesson.applying(to: session.settings)
        selected.soundEnabled = false
        XCTAssertTrue(session.startSession(settings: selected, at: start.addingTimeInterval(600)))
        XCTAssertEqual(session.phase, .working)
        XCTAssertEqual(session.remaining(at: start.addingTimeInterval(600)), 90 * 60)
        XCTAssertEqual(session.settings.breakMinutes, 30)
        XCTAssertFalse(session.settings.soundEnabled)
        session.suspend(at: start.addingTimeInterval(700))
        XCTAssertTrue(session.startSession(settings: SessionPreset.standard.applying(to: selected), at: start.addingTimeInterval(900)))
        XCTAssertEqual(session.remaining(at: start.addingTimeInterval(900)), 60 * 60)
    }

    func testSessionSelectionCannotBypassDueOrActiveBreak() {
        var session = BreakSession(settings: legacySettings, now: start)
        let selected = SessionPreset.lesson.applying(to: session.settings)
        XCTAssertFalse(session.startSession(settings: selected, at: start.addingTimeInterval(1800)))
        XCTAssertEqual(session.phase, .breakDue)
        session.startBreak(at: start.addingTimeInterval(1800))
        XCTAssertFalse(session.startSession(settings: selected, at: start.addingTimeInterval(1801)))
        session.refresh(at: start.addingTimeInterval(1980))
        XCTAssertFalse(session.startSession(settings: selected, at: start.addingTimeInterval(1980)))
        session.updateSettings(selected, at: start.addingTimeInterval(1980))
        XCTAssertTrue(session.checkIn(at: start.addingTimeInterval(1980)))
        XCTAssertEqual(session.remaining(at: start.addingTimeInterval(1980)), 90 * 60)
    }

    func testEndingSessionFromEveryPhaseStopsAllAutomaticWakeups() {
        for originalPhase in [BreakPhase.working, .breakDue, .resting, .readyToReturn, .suspended, .outsideSchedule] {
            var configuration = legacySettings
            configuration.examMode = true
            if originalPhase == .outsideSchedule {
                configuration.scheduleEnabled = true
                configuration.weekdays = []
            }
            var session = BreakSession(settings: configuration, now: start)
            let end: Date
            switch originalPhase {
            case .working, .outsideSchedule:
                end = start.addingTimeInterval(60)
            case .breakDue:
                end = start.addingTimeInterval(1800)
                session.refresh(at: end)
            case .resting:
                session.startBreak(at: start)
                end = start.addingTimeInterval(60)
            case .readyToReturn:
                session.startBreak(at: start)
                end = start.addingTimeInterval(180)
                session.refresh(at: end)
            case .suspended:
                end = start.addingTimeInterval(60)
                session.suspend(at: end)
            }
            XCTAssertEqual(session.phase, originalPhase)

            session.endSession(at: end)
            XCTAssertEqual(session.phase, .suspended)
            XCTAssertFalse(session.isLearning)
            XCTAssertFalse(session.settings.examMode)
            XCTAssertEqual(session.breakKind, .regular)
            XCTAssertNil(session.deadline)
            XCTAssertNil(session.nextWakeDate(after: end))
            XCTAssertEqual(session.remaining(at: end), configuration.workDuration)
            XCTAssertEqual(session.progress(at: end), 0)
            XCTAssertEqual(session.completedBreaks, 0)

            let tomorrow = end.addingTimeInterval(24 * 3600)
            session.refresh(at: tomorrow)
            XCTAssertEqual(session.phase, .suspended)
            XCTAssertNil(session.nextWakeDate(after: tomorrow))
            XCTAssertFalse(session.startBreak(at: tomorrow))
            XCTAssertFalse(session.checkIn(at: tomorrow))
            XCTAssertEqual(session.completedBreaks, 0)

            XCTAssertTrue(session.startSession(settings: legacySettings, at: tomorrow))
            XCTAssertEqual(session.phase, .working)
            XCTAssertEqual(session.remaining(at: tomorrow), legacySettings.workDuration)
        }
    }

    func testEndingWhileSleepingDoesNotWakeOrRestoreTheOldSession() {
        var session = BreakSession(settings: legacySettings, now: start)
        session.systemWillSleep(at: start.addingTimeInterval(600))
        session.endSession(at: start.addingTimeInterval(900))
        XCTAssertTrue(session.isSystemSleeping)
        XCTAssertEqual(session.phase, .suspended)
        XCTAssertNil(session.nextWakeDate(after: start.addingTimeInterval(900)))

        let wake = start.addingTimeInterval(3600)
        session.systemDidWake(at: wake)
        XCTAssertFalse(session.isSystemSleeping)
        XCTAssertEqual(session.phase, .suspended)
        XCTAssertEqual(session.remaining(at: wake), legacySettings.workDuration)
        XCTAssertEqual(session.progress(at: wake), 0)
        XCTAssertNil(session.nextWakeDate(after: wake))
        XCTAssertTrue(session.startSession(settings: legacySettings, at: wake))
        XCTAssertEqual(session.deadline, wake.addingTimeInterval(legacySettings.workDuration))
    }

    func testEndingSessionClearsUnconfirmedLunchAndPreservesHandledLunch() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        func date(_ hour: Int, _ minute: Int = 0) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: hour, minute: minute))!
        }
        let configuration = BreakSettings(workMinutes: 60, breakMinutes: 10, lunchEnabled: true)
        var session = BreakSession(settings: configuration, now: date(12), calendar: calendar)
        session.refresh(at: date(12, 30), calendar: calendar)
        XCTAssertEqual(session.breakKind, .lunch)
        session.endSession(at: date(12, 31), calendar: calendar)
        XCTAssertEqual(session.breakKind, .regular)
        XCTAssertNil(session.nextWakeDate(after: date(12, 31), calendar: calendar))
        session.refresh(at: date(14), calendar: calendar)
        XCTAssertEqual(session.phase, .suspended)
        XCTAssertTrue(session.startSession(settings: configuration, at: date(14), calendar: calendar))
        XCTAssertEqual(session.deadline, date(15))
        XCTAssertEqual(session.breakKind, .regular)

        var earlyLunch = BreakSession(settings: configuration, now: date(11), calendar: calendar)
        earlyLunch.startLunchBreak(at: date(11), calendar: calendar)
        earlyLunch.endSession(at: date(11, 15), calendar: calendar)
        XCTAssertEqual(earlyLunch.completedBreaks, 0)
        XCTAssertTrue(earlyLunch.startSession(settings: configuration, at: date(12), calendar: calendar))
        XCTAssertEqual(earlyLunch.nextBreakDate(after: date(12), calendar: calendar), date(13))
        earlyLunch.refresh(at: date(12, 30), calendar: calendar)
        XCTAssertEqual(earlyLunch.phase, .working)
        XCTAssertEqual(earlyLunch.breakKind, .regular)
    }
}

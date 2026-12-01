import Foundation
import XCTest
import BreakTimerCore
@testable import BreakTimer

final class BreakControllerTests: XCTestCase {
    func testFullSessionTimeIsIndependentOfEarlierPlannedLunch() async {
        await MainActor.run {
            let calendar = Calendar.current
            let start = calendar.date(from: DateComponents(
                year: 2026, month: 11, day: 17, hour: 11, minute: 40, second: 33
            ))!
            let fixture = ControllerFixture(start: start)
            defer { fixture.controller.stop() }
            fixture.startSession(BreakSettings(workMinutes: 60, breakMinutes: 10, lunchEnabled: true))

            XCTAssertEqual(fixture.controller.phase, .working)
            XCTAssertEqual(fixture.controller.session.remaining(at: start), 3_600)
            XCTAssertEqual(fixture.controller.session.progress(at: start), 0)
            XCTAssertEqual(fixture.controller.session.deadline, start.addingTimeInterval(3_600))
            let nextBreak = fixture.controller.session.nextBreakDate(after: start, calendar: calendar)
            XCTAssertEqual(nextBreak?.timeIntervalSince(start), 49 * 60 + 27)
            XCTAssertEqual(fixture.controller.session.nextBreakKind(after: start, calendar: calendar), .lunch)
            XCTAssertEqual(fixture.learningSeconds, 0)
        }
    }

    func testEndingSessionPreservesLearningAndStaysStoppedUntilExplicitNewStart() async {
        await MainActor.run {
            let start = Calendar.current.date(from: DateComponents(
                year: 2026, month: 11, day: 17, hour: 11, minute: 40, second: 33
            ))!
            let fixture = ControllerFixture(start: start)
            defer { fixture.controller.stop() }
            var settings = BreakSettings(
                workMinutes: 60, lunchEnabled: true, idleDetectionEnabled: false, eyeBreaksEnabled: true
            )
            settings.scheduleEnabled = true
            fixture.startSession(settings)
            var hardReminders = 0
            var advisories = 0
            var closedReminders = 0
            var closedAdvisories = 0
            fixture.controller.onAttention = { hardReminders += 1 }
            fixture.controller.onAdvisory = { _ in advisories += 1 }
            fixture.controller.onDismissReminder = { closedReminders += 1 }
            fixture.controller.onDismissAdvisory = { closedAdvisories += 1 }

            fixture.advance(to: 120)
            fixture.controller.endSession()

            XCTAssertTrue(fixture.controller.isSessionEnded)
            XCTAssertFalse(fixture.controller.isIdleSuspended)
            XCTAssertEqual(fixture.controller.phase, .suspended)
            XCTAssertNil(fixture.controller.session.deadline)
            XCTAssertNil(fixture.controller.session.nextWakeDate(after: fixture.clock.date))
            XCTAssertEqual(fixture.controller.session.remaining(at: fixture.clock.date), 3_600)
            XCTAssertEqual(fixture.controller.session.progress(at: fixture.clock.date), 0)
            XCTAssertEqual(fixture.learningSeconds, 120)
            XCTAssertGreaterThan(closedReminders, 0)
            XCTAssertGreaterThan(closedAdvisories, 0)

            for elapsed in [2_940, 2_967, 3_600, 22 * 3_600, 24 * 3_600 + 2_967] {
                fixture.advance(to: TimeInterval(elapsed))
                fixture.controller.refresh()
                fixture.controller.checkIn()
                fixture.controller.snooze()
                XCTAssertTrue(fixture.controller.isSessionEnded)
                XCTAssertEqual(fixture.controller.phase, .suspended)
                XCTAssertEqual(fixture.learningSeconds, 120)
            }
            var changed = fixture.controller.settings
            changed.prewarningMinutes = 2
            fixture.controller.apply(changed)
            XCTAssertTrue(fixture.controller.isSessionEnded)
            XCTAssertEqual(fixture.controller.phase, .suspended)
            XCTAssertEqual(hardReminders, 0)
            XCTAssertEqual(advisories, 0)
            XCTAssertEqual(fixture.learningSeconds, 120)

            fixture.advance(to: 27 * 3_600)
            fixture.startSession(changed)
            XCTAssertFalse(fixture.controller.isSessionEnded)
            XCTAssertEqual(fixture.controller.phase, .working)
            XCTAssertEqual(fixture.controller.session.remaining(at: fixture.clock.date), 3_600)
            XCTAssertEqual(fixture.learningSeconds, 120)
        }
    }

    func testEndingDueOrConfirmedPauseCancelsFutureCheckInsAndReminders() async {
        await MainActor.run {
            for endingPhase in [BreakPhase.breakDue, .resting, .readyToReturn] {
                let fixture = ControllerFixture()
                defer { fixture.controller.stop() }
                fixture.startSession(BreakSettings(breakMinutes: 1))
                if endingPhase == .breakDue {
                    fixture.advance(to: 3_600)
                    fixture.controller.refresh()
                } else {
                    fixture.advance(to: 60)
                    fixture.controller.startBreak()
                    if endingPhase == .readyToReturn {
                        fixture.advance(to: 120)
                        fixture.controller.refresh()
                    }
                }
                XCTAssertEqual(fixture.controller.phase, endingPhase)
                let recordedSeconds = fixture.learningSeconds
                let completedBreaks = fixture.controller.session.completedBreaks
                var hardReminders = 0
                var advisories = 0
                fixture.controller.onAttention = { hardReminders += 1 }
                fixture.controller.onAdvisory = { _ in advisories += 1 }

                fixture.controller.endSession()
                fixture.advance(to: 2 * 24 * 3_600)
                fixture.controller.refresh()
                fixture.controller.checkIn(settings: BreakSettings(workMinutes: 90))
                fixture.controller.snooze()
                fixture.controller.startBreak()

                XCTAssertTrue(fixture.controller.isSessionEnded)
                XCTAssertEqual(fixture.controller.phase, .suspended)
                XCTAssertEqual(fixture.controller.settings.workMinutes, 60)
                XCTAssertEqual(fixture.controller.session.completedBreaks, completedBreaks)
                XCTAssertEqual(fixture.learningSeconds, recordedSeconds)
                XCTAssertEqual(hardReminders, 0)
                XCTAssertEqual(advisories, 0)
            }
        }
    }

    func testEndingAlreadyPausedSessionClosesWindowsAndNativeStartBeginsFullInterval() async {
        await MainActor.run {
            let fixture = ControllerFixture()
            defer { fixture.controller.stop() }
            fixture.startSession()
            fixture.advance(to: 30)
            fixture.controller.pauseLearning()
            XCTAssertFalse(fixture.controller.isSessionEnded)
            var closedReminders = 0
            var closedAdvisories = 0
            fixture.controller.onDismissReminder = { closedReminders += 1 }
            fixture.controller.onDismissAdvisory = { closedAdvisories += 1 }

            fixture.controller.endSession()
            XCTAssertEqual(fixture.controller.phase, .suspended)
            XCTAssertTrue(fixture.controller.isSessionEnded)
            XCTAssertGreaterThan(closedReminders, 0)
            XCTAssertGreaterThan(closedAdvisories, 0)
            XCTAssertEqual(fixture.controller.session.progress(at: fixture.clock.date), 0)
            XCTAssertEqual(fixture.learningSeconds, 30)

            fixture.advance(to: 300)
            fixture.controller.endSession()
            XCTAssertGreaterThan(closedReminders, 1)
            XCTAssertEqual(fixture.learningSeconds, 30)
            fixture.controller.startLearning()
            XCTAssertFalse(fixture.controller.isSessionEnded)
            XCTAssertEqual(fixture.controller.phase, .working)
            XCTAssertEqual(fixture.controller.session.remaining(at: fixture.clock.date), 3_600)
            XCTAssertEqual(fixture.learningSeconds, 30)
        }
    }

    func testIdleSuspendsAtThresholdWithAccurateTotalsAndRemainingWork() async {
        await MainActor.run {
            let fixture = ControllerFixture()
            defer { fixture.controller.stop() }
            fixture.startSession(BreakSettings(idleDetectionEnabled: true))

            fixture.advance(to: 310, idleSeconds: 310)
            fixture.controller.refresh()

            XCTAssertEqual(fixture.controller.phase, .suspended)
            XCTAssertTrue(fixture.controller.isIdleSuspended)
            XCTAssertEqual(fixture.controller.session.remaining(at: fixture.clock.date), 55 * 60)
            XCTAssertEqual(fixture.learningSeconds, 300)
        }
    }

    func testInputAndTicksDoNotResumeUntilExplicitConfirmation() async {
        await MainActor.run {
            let fixture = ControllerFixture()
            defer { fixture.controller.stop() }
            fixture.startSession(BreakSettings(idleDetectionEnabled: true))
            fixture.advance(to: 310, idleSeconds: 310)
            fixture.controller.refresh()

            fixture.advance(to: 600, idleSeconds: 0)
            fixture.controller.refresh()
            XCTAssertEqual(fixture.controller.phase, .suspended)
            XCTAssertTrue(fixture.controller.isIdleSuspended)
            XCTAssertEqual(fixture.learningSeconds, 300)

            fixture.controller.startLearning()
            XCTAssertEqual(fixture.controller.phase, .working)
            XCTAssertFalse(fixture.controller.isIdleSuspended)
            XCTAssertEqual(fixture.controller.session.remaining(at: fixture.clock.date), 55 * 60)
            XCTAssertEqual(fixture.controller.session.deadline, fixture.start.addingTimeInterval(600 + 55 * 60))

            fixture.advance(to: 660, idleSeconds: 0)
            fixture.controller.refresh()
            XCTAssertEqual(fixture.learningSeconds, 360)
        }
    }

    func testOldIdleBeforeSessionStartUsesNewMonitoringBaseline() async {
        await MainActor.run {
            let fixture = ControllerFixture()
            defer { fixture.controller.stop() }
            fixture.clock.idleSeconds = 7_200
            fixture.startSession(BreakSettings(idleDetectionEnabled: true))

            fixture.advance(to: 120, idleSeconds: 7_320)
            fixture.controller.refresh()
            XCTAssertEqual(fixture.controller.phase, .working)
            XCTAssertFalse(fixture.controller.isIdleSuspended)
            XCTAssertEqual(fixture.learningSeconds, 120)

            fixture.advance(to: 310, idleSeconds: 7_510)
            fixture.controller.refresh()
            XCTAssertEqual(fixture.controller.phase, .suspended)
            XCTAssertTrue(fixture.controller.isIdleSuspended)
            XCTAssertEqual(fixture.learningSeconds, 300)
        }
    }

    func testConfirmedBreakIsNotReplacedByIdleSuspension() async {
        await MainActor.run {
            let fixture = ControllerFixture()
            defer { fixture.controller.stop() }
            fixture.startSession(BreakSettings(idleDetectionEnabled: true))
            fixture.advance(to: 60)
            fixture.controller.startBreak()
            let breakDeadline = fixture.controller.session.deadline

            fixture.advance(to: 400, idleSeconds: 340)
            fixture.controller.refresh()
            XCTAssertEqual(fixture.controller.phase, .resting)
            XCTAssertFalse(fixture.controller.isIdleSuspended)
            XCTAssertEqual(fixture.controller.session.deadline, breakDeadline)
            XCTAssertEqual(fixture.learningSeconds, 60)

            fixture.advance(to: 660, idleSeconds: 600)
            fixture.controller.refresh()
            XCTAssertEqual(fixture.controller.phase, .readyToReturn)
            XCTAssertFalse(fixture.controller.isIdleSuspended)
            XCTAssertEqual(fixture.learningSeconds, 60)
        }
    }

    func testPrewarningOccursOnceWithoutStartingOrEndingLearning() async {
        await MainActor.run {
            let fixture = ControllerFixture()
            defer { fixture.controller.stop() }
            var advisories: [SessionAdvisory] = []
            var hardReminders = 0
            fixture.controller.onAdvisory = { advisories.append($0) }
            fixture.controller.onAttention = { hardReminders += 1 }
            fixture.startSession()
            let deadline = fixture.start.addingTimeInterval(60 * 60)

            fixture.advance(to: 59 * 60)
            fixture.controller.refresh()
            XCTAssertEqual(advisories, [.prewarning(breakAt: deadline, kind: .regular)])
            XCTAssertEqual(hardReminders, 0)
            XCTAssertEqual(fixture.controller.phase, .working)
            XCTAssertEqual(fixture.controller.session.deadline, deadline)
            XCTAssertEqual(fixture.learningSeconds, 59 * 60)

            fixture.advance(to: 59 * 60 + 30)
            fixture.controller.refresh()
            XCTAssertEqual(advisories.count, 1)
            XCTAssertEqual(fixture.learningSeconds, 59 * 60 + 30)

            fixture.advance(to: 60 * 60)
            fixture.controller.refresh()
            XCTAssertEqual(fixture.controller.phase, .breakDue)
            XCTAssertEqual(hardReminders, 1)
            XCTAssertEqual(advisories.count, 1)
        }
    }

    func testEyeRemindersAreDisabledByDefault() async {
        await MainActor.run {
            let fixture = ControllerFixture()
            defer { fixture.controller.stop() }
            var advisories: [SessionAdvisory] = []
            fixture.controller.onAdvisory = { advisories.append($0) }
            fixture.startSession(BreakSettings(workMinutes: 90, prewarningEnabled: false))

            fixture.advance(to: 20 * 60)
            fixture.controller.refresh()
            XCTAssertTrue(advisories.isEmpty)
            XCTAssertEqual(fixture.controller.phase, .working)
            XCTAssertEqual(fixture.learningSeconds, 20 * 60)
        }
    }

    func testReadingWithoutInputKeepsDefaultSessionAndLearningTimeRunning() async {
        await MainActor.run {
            let fixture = ControllerFixture()
            defer { fixture.controller.stop() }
            fixture.startSession(BreakSettings(workMinutes: 90))
            let deadline = fixture.controller.session.deadline

            fixture.advance(to: 30 * 60, idleSeconds: 30 * 60)
            fixture.controller.refresh()

            XCTAssertFalse(fixture.controller.settings.idleDetectionEnabled)
            XCTAssertEqual(fixture.controller.phase, .working)
            XCTAssertFalse(fixture.controller.isIdleSuspended)
            XCTAssertEqual(fixture.controller.session.deadline, deadline)
            XCTAssertEqual(fixture.controller.session.remaining(at: fixture.clock.date), 60 * 60)
            XCTAssertEqual(fixture.learningSeconds, 30 * 60)
        }
    }

    func testEnabledEyeReminderDoesNotChangePhaseDeadlineOrLearningTotals() async {
        await MainActor.run {
            let fixture = ControllerFixture()
            defer { fixture.controller.stop() }
            var advisories: [SessionAdvisory] = []
            fixture.controller.onAdvisory = { advisories.append($0) }
            fixture.startSession(BreakSettings(workMinutes: 90, prewarningEnabled: false, eyeBreaksEnabled: true))
            let deadline = fixture.controller.session.deadline

            fixture.advance(to: 20 * 60)
            fixture.controller.refresh()
            XCTAssertEqual(advisories, [.eyeBreak(seconds: 20)])
            XCTAssertEqual(fixture.controller.phase, .working)
            XCTAssertEqual(fixture.controller.session.deadline, deadline)
            XCTAssertEqual(fixture.learningSeconds, 20 * 60)

            fixture.controller.refresh()
            XCTAssertEqual(advisories.count, 1)
        }
    }

    func testExamModeSuppressesIdleAdvisoriesAndLunchUntilTheMainDeadline() async {
        await MainActor.run {
            let start = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 12))!
            let fixture = ControllerFixture(start: start)
            defer { fixture.controller.stop() }
            var advisories: [SessionAdvisory] = []
            fixture.controller.onAdvisory = { advisories.append($0) }
            fixture.startSession(BreakSettings(
                workMinutes: 90,
                breakMinutes: 15,
                lunchEnabled: true,
                lunchStartMinutes: 12 * 60 + 30,
                prewarningEnabled: true,
                idleDetectionEnabled: true,
                eyeBreaksEnabled: true,
                examMode: true
            ))
            let deadline = start.addingTimeInterval(90 * 60)

            for elapsed in [20 * 60, 30 * 60, 89 * 60] {
                fixture.advance(to: TimeInterval(elapsed), idleSeconds: TimeInterval(elapsed))
                fixture.controller.refresh()
                XCTAssertEqual(fixture.controller.phase, .working)
                XCTAssertFalse(fixture.controller.isIdleSuspended)
                XCTAssertEqual(fixture.controller.session.deadline, deadline)
                XCTAssertTrue(advisories.isEmpty)
            }

            fixture.advance(to: 90 * 60, idleSeconds: 90 * 60)
            fixture.controller.refresh()
            XCTAssertEqual(fixture.controller.phase, .breakDue)
            XCTAssertEqual(fixture.controller.session.breakKind, .regular)
            XCTAssertFalse(fixture.controller.isIdleSuspended)
            XCTAssertTrue(advisories.isEmpty)
            XCTAssertEqual(fixture.learningSeconds, 90 * 60)
        }
    }

    func testNativeMenuCheckInEndsExamModeAndRestoresEyeAndIdleDetection() async {
        await MainActor.run {
            let fixture = ControllerFixture()
            defer { fixture.controller.stop() }
            var advisories: [SessionAdvisory] = []
            fixture.controller.onAdvisory = { advisories.append($0) }
            fixture.startSession(BreakSettings(idleDetectionEnabled: true, eyeBreaksEnabled: true, examMode: true))

            fixture.advance(to: 60 * 60, idleSeconds: 60 * 60)
            fixture.controller.refresh()
            fixture.controller.startBreak()
            fixture.advance(to: 70 * 60, idleSeconds: 70 * 60)
            fixture.controller.refresh()
            XCTAssertEqual(fixture.controller.phase, .readyToReturn)
            XCTAssertTrue(advisories.isEmpty)

            fixture.clock.idleSeconds = 0
            fixture.controller.checkIn()
            XCTAssertEqual(fixture.controller.phase, .working)
            XCTAssertFalse(fixture.controller.settings.examMode)

            fixture.advance(to: 90 * 60)
            fixture.controller.refresh()
            XCTAssertEqual(advisories, [.eyeBreak(seconds: 20)])

            fixture.advance(to: 95 * 60, idleSeconds: 5 * 60)
            fixture.controller.refresh()
            XCTAssertEqual(fixture.controller.phase, .suspended)
            XCTAssertTrue(fixture.controller.isIdleSuspended)
            XCTAssertEqual(fixture.learningSeconds, 85 * 60)
        }
    }

    func testChangingSoundAfterPrewarningDoesNotRepeatTheSameWarning() async {
        await MainActor.run {
            let fixture = ControllerFixture()
            defer { fixture.controller.stop() }
            var advisories: [SessionAdvisory] = []
            fixture.controller.onAdvisory = { advisories.append($0) }
            fixture.startSession()
            let deadline = fixture.controller.session.deadline

            fixture.advance(to: 59 * 60)
            fixture.controller.refresh()
            XCTAssertEqual(advisories.count, 1)

            fixture.advance(to: 59 * 60 + 30)
            var settings = fixture.controller.settings
            settings.soundEnabled.toggle()
            fixture.controller.apply(settings)
            fixture.controller.refresh()

            XCTAssertEqual(fixture.controller.phase, .working)
            XCTAssertEqual(fixture.controller.session.deadline, deadline)
            XCTAssertEqual(advisories.count, 1)
            XCTAssertEqual(fixture.learningSeconds, 59 * 60 + 30)
        }
    }

    func testStopDoesNotBookTimePastAnUnprocessedIdleThreshold() async {
        await MainActor.run {
            let fixture = ControllerFixture()
            fixture.startSession(BreakSettings(idleDetectionEnabled: true))
            fixture.advance(to: 310, idleSeconds: 310)

            fixture.controller.stop()
            XCTAssertEqual(fixture.learningSeconds, 300)
        }
    }

    func testApplyingSettingsDoesNotBookTheIdlePollingDelay() async {
        await MainActor.run {
            let fixture = ControllerFixture()
            defer { fixture.controller.stop() }
            fixture.startSession(BreakSettings(idleDetectionEnabled: true))
            fixture.advance(to: 310, idleSeconds: 310)
            var settings = fixture.controller.settings
            settings.idleDetectionEnabled = false
            fixture.controller.apply(settings)

            XCTAssertEqual(fixture.controller.phase, .suspended)
            XCTAssertTrue(fixture.controller.isIdleSuspended)
            XCTAssertEqual(fixture.learningSeconds, 300)
        }
    }
}

@MainActor
private final class ControllerFixture {
    let start: Date
    let clock: TestClock
    let controller: BreakController

    init(start: Date = Date(timeIntervalSince1970: 1_800_000_000)) {
        self.start = start
        let clock = TestClock(date: start)
        self.clock = clock
        let defaults = UserDefaults(suiteName: "de.eric.atempause.controller-tests.\(UUID().uuidString)")!
        controller = BreakController(
            defaults: defaults,
            schedulingEnabled: false,
            now: { clock.date },
            idleSeconds: { clock.idleSeconds }
        )
    }

    var learningSeconds: TimeInterval {
        controller.learningSeconds(on: start, at: clock.date)
    }

    func startSession(_ settings: BreakSettings = BreakSettings()) {
        var settings = settings
        settings.soundEnabled = false
        controller.startSession(settings)
    }

    func advance(to seconds: TimeInterval, idleSeconds: TimeInterval? = 0) {
        clock.date = start.addingTimeInterval(seconds)
        clock.idleSeconds = idleSeconds
    }
}

@MainActor
private final class TestClock {
    var date: Date
    var idleSeconds: TimeInterval? = 0

    init(date: Date) { self.date = date }
}

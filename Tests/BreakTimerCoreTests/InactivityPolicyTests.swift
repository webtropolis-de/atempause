import Foundation
import XCTest
@testable import BreakTimerCore

final class InactivityPolicyTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    func testSuspendsAtThresholdAndKeepsToleranceTime() {
        XCTAssertNil(InactivityPolicy.suspensionDate(
            at: start.addingTimeInterval(299), idleSeconds: 299,
            monitoringStartedAt: start, threshold: 300
        ))
        XCTAssertEqual(InactivityPolicy.suspensionDate(
            at: start.addingTimeInterval(300), idleSeconds: 300,
            monitoringStartedAt: start, threshold: 300
        ), start.addingTimeInterval(300))
    }

    func testNewInputRestartsTheInactivityWindow() {
        let now = start.addingTimeInterval(600)
        XCTAssertNil(InactivityPolicy.suspensionDate(
            at: now, idleSeconds: 100, monitoringStartedAt: start, threshold: 300
        ))
        XCTAssertEqual(InactivityPolicy.suspensionDate(
            at: now, idleSeconds: 350, monitoringStartedAt: start, threshold: 300
        ), start.addingTimeInterval(550))
    }

    func testIdleBeforeMonitoringDoesNotPauseANewSessionImmediately() {
        XCTAssertNil(InactivityPolicy.suspensionDate(
            at: start.addingTimeInterval(120), idleSeconds: 7_200,
            monitoringStartedAt: start, threshold: 300
        ))
        XCTAssertEqual(InactivityPolicy.suspensionDate(
            at: start.addingTimeInterval(315), idleSeconds: 7_395,
            monitoringStartedAt: start, threshold: 300
        ), start.addingTimeInterval(300))
    }

    func testDelayedCheckReturnsTheActualThresholdRatherThanPollingTime() {
        XCTAssertEqual(InactivityPolicy.suspensionDate(
            at: start.addingTimeInterval(327), idleSeconds: 327,
            monitoringStartedAt: start, threshold: 300
        ), start.addingTimeInterval(300))
    }

    func testAlreadyCommittedTimeIsNeverRemoved() {
        let anchor = start.addingTimeInterval(310)
        XCTAssertEqual(InactivityPolicy.suspensionDate(
            at: start.addingTimeInterval(327), idleSeconds: 327,
            monitoringStartedAt: start, threshold: 300, earliestUncommittedAt: anchor
        ), anchor)
    }

    func testRejectsInvalidInputAndFutureTrackingDates() {
        let now = start.addingTimeInterval(600)
        for idle in [-1.0, .nan, .infinity] {
            XCTAssertNil(InactivityPolicy.suspensionDate(
                at: now, idleSeconds: idle, monitoringStartedAt: start, threshold: 300
            ))
        }
        for threshold in [0.0, -1, .nan, .infinity] {
            XCTAssertNil(InactivityPolicy.suspensionDate(
                at: now, idleSeconds: 600, monitoringStartedAt: start, threshold: threshold
            ))
        }
        for date in [Date(timeIntervalSinceReferenceDate: .nan), Date(timeIntervalSinceReferenceDate: .infinity)] {
            XCTAssertNil(InactivityPolicy.suspensionDate(
                at: date, idleSeconds: 600, monitoringStartedAt: start, threshold: 300
            ))
            XCTAssertNil(InactivityPolicy.suspensionDate(
                at: now, idleSeconds: 600, monitoringStartedAt: date, threshold: 300
            ))
            XCTAssertNil(InactivityPolicy.suspensionDate(
                at: now, idleSeconds: 600, monitoringStartedAt: start, threshold: 300,
                earliestUncommittedAt: date
            ))
        }
        XCTAssertNil(InactivityPolicy.suspensionDate(
            at: now, idleSeconds: 600, monitoringStartedAt: now.addingTimeInterval(1), threshold: 300
        ))
        XCTAssertNil(InactivityPolicy.suspensionDate(
            at: now, idleSeconds: 600, monitoringStartedAt: start, threshold: 300,
            earliestUncommittedAt: now.addingTimeInterval(1)
        ))
    }

    func testNextCheckUsesFifteenSecondsOrTheEarlierThreshold() {
        XCTAssertEqual(InactivityPolicy.nextCheckDate(
            at: start.addingTimeInterval(200), idleSeconds: 200,
            monitoringStartedAt: start, threshold: 300
        ), start.addingTimeInterval(215))
        XCTAssertEqual(InactivityPolicy.nextCheckDate(
            at: start.addingTimeInterval(297), idleSeconds: 297,
            monitoringStartedAt: start, threshold: 300
        ), start.addingTimeInterval(300))
        XCTAssertEqual(InactivityPolicy.nextCheckDate(
            at: start.addingTimeInterval(310), idleSeconds: 310,
            monitoringStartedAt: start, threshold: 300
        ), start.addingTimeInterval(310))
        XCTAssertNil(InactivityPolicy.nextCheckDate(
            at: start, idleSeconds: .nan, monitoringStartedAt: start, threshold: 300
        ))
    }

    func testCutoffAcrossMidnightBooksOnlyTimeBeforeSuspension() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        let evening = calendar.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 23, minute: 57))!
        let now = evening.addingTimeInterval(420)
        let cutoff = InactivityPolicy.suspensionDate(
            at: now, idleSeconds: 420, monitoringStartedAt: evening, threshold: 300
        )!
        var ledger = DailyLearningLedger()
        ledger.record(from: evening, to: cutoff, calendar: calendar)
        XCTAssertEqual(ledger.total(on: evening, calendar: calendar), 180)
        XCTAssertEqual(ledger.total(on: now, calendar: calendar), 120)
    }

    func testSuspensionFreezesWorkAndRequiresExplicitResume() {
        let now = start.addingTimeInterval(327)
        let cutoff = InactivityPolicy.suspensionDate(
            at: now, idleSeconds: 327, monitoringStartedAt: start, threshold: 300
        )!
        var session = BreakSession(settings: BreakSettings(workMinutes: 60), now: start)
        var ledger = DailyLearningLedger()
        ledger.record(from: start, to: cutoff)
        session.suspend(at: cutoff)
        session.refresh(at: start.addingTimeInterval(1_800))
        XCTAssertEqual(session.phase, .suspended)
        XCTAssertFalse(session.isLearning)
        XCTAssertEqual(session.remaining(at: now), 55 * 60)
        XCTAssertEqual(ledger.total(on: start), 300)

        session.resume(at: start.addingTimeInterval(1_800))
        XCTAssertEqual(session.phase, .working)
        XCTAssertEqual(session.deadline, start.addingTimeInterval(1_800 + 55 * 60))
    }
}

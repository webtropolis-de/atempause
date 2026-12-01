import Foundation
import XCTest
@testable import BreakTimerCore

final class SessionPresetTests: XCTestCase {
    func testPresetsAndCustomMatching() {
        XCTAssertEqual(SessionPreset.all.map(\.workMinutes), [30, 60, 90, 90])
        XCTAssertEqual(SessionPreset.all.map(\.breakMinutes), [5, 10, 15, 30])
        XCTAssertEqual(SessionPreset.matching(BreakSettings()), .standard)
        XCTAssertNil(SessionPreset.matching(BreakSettings(workMinutes: 75, breakMinutes: 20)))
        let selected = SessionPreset.lesson.applying(to: BreakSettings(soundEnabled: false, lunchEnabled: true))
        XCTAssertFalse(selected.soundEnabled)
        XCTAssertTrue(selected.lunchEnabled)
        XCTAssertEqual(SessionPreset.matching(selected), .lesson)
    }

    func testOldSettingsDecodeWithoutLosingSavedIntervals() throws {
        let oldJSON = #"{"workMinutes":30,"breakMinutes":3,"snoozeMinutes":7,"soundEnabled":false,"scheduleEnabled":true,"scheduleStartMinutes":480,"scheduleEndMinutes":1020,"weekdays":[2,3,4]}"#
        let settings = try JSONDecoder().decode(BreakSettings.self, from: Data(oldJSON.utf8))
        XCTAssertEqual(settings.workMinutes, 30)
        XCTAssertEqual(settings.breakMinutes, 3)
        XCTAssertEqual(settings.snoozeMinutes, 7)
        XCTAssertFalse(settings.soundEnabled)
        XCTAssertTrue(settings.scheduleEnabled)
        XCTAssertEqual(settings.weekdays, [2, 3, 4])
        XCTAssertFalse(settings.lunchEnabled)
        XCTAssertEqual(settings.lunchStartMinutes, 12 * 60 + 30)
        XCTAssertEqual(settings.lunchDurationMinutes, 30)
        XCTAssertTrue(settings.prewarningEnabled)
        XCTAssertEqual(settings.prewarningMinutes, 1)
        XCTAssertFalse(settings.idleDetectionEnabled)
        XCTAssertEqual(settings.idleMinutes, 5)
        XCTAssertFalse(settings.eyeBreaksEnabled)
        XCTAssertEqual(settings.eyeBreakIntervalMinutes, 20)
        XCTAssertEqual(settings.eyeBreakDurationSeconds, 20)
        XCTAssertFalse(settings.examMode)
    }

    func testSettingsRoundTripAndExtendedRanges() throws {
        let source = BreakSettings(workMinutes: 180, breakMinutes: 120, lunchEnabled: true, lunchStartMinutes: 780, lunchDurationMinutes: 45)
        let data = try JSONEncoder().encode(source)
        XCTAssertEqual(try JSONDecoder().decode(BreakSettings.self, from: data), source)
        XCTAssertEqual(BreakSettings(workMinutes: 999, breakMinutes: 999).workMinutes, 180)
        XCTAssertEqual(BreakSettings(workMinutes: 999, breakMinutes: 999).breakMinutes, 120)
        XCTAssertEqual(BreakSettings(lunchStartMinutes: -5, lunchDurationMinutes: 999).lunchStartMinutes, 0)
        XCTAssertEqual(BreakSettings(lunchStartMinutes: -5, lunchDurationMinutes: 999).lunchDurationMinutes, 120)
    }

    func testIdleDetectionRequiresOptInAndPreservesAnExplicitChoice() throws {
        XCTAssertFalse(BreakSettings().idleDetectionEnabled)
        XCTAssertFalse(try JSONDecoder().decode(BreakSettings.self, from: Data("{}".utf8)).idleDetectionEnabled)

        let enabled = BreakSettings(idleDetectionEnabled: true)
        let encoded = try JSONEncoder().encode(enabled)
        XCTAssertTrue(try JSONDecoder().decode(BreakSettings.self, from: encoded).idleDetectionEnabled)
        let savedChoice = Data(#"{"idleDetectionEnabled":true}"#.utf8)
        XCTAssertTrue(try JSONDecoder().decode(BreakSettings.self, from: savedChoice).idleDetectionEnabled)
    }

    func testReminderPreferencesPersistButExamModeDoesNot() throws {
        let source = BreakSettings(prewarningEnabled: false, prewarningMinutes: 3,
                                   idleDetectionEnabled: false, idleMinutes: 12,
                                   eyeBreaksEnabled: true, eyeBreakIntervalMinutes: 25,
                                   eyeBreakDurationSeconds: 30, examMode: true)
        let data = try JSONEncoder().encode(source)
        var persisted = source
        persisted.examMode = false
        XCTAssertEqual(try JSONDecoder().decode(BreakSettings.self, from: data), persisted)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertNil(object["examMode"])
        XCTAssertFalse(try JSONDecoder().decode(BreakSettings.self, from: Data(#"{"examMode":true}"#.utf8)).examMode)
    }

    func testReminderRangesAreNormalized() {
        let lower = BreakSettings(prewarningMinutes: -1, idleMinutes: 0,
                                  eyeBreakIntervalMinutes: 0, eyeBreakDurationSeconds: 0)
        XCTAssertEqual(lower.prewarningMinutes, 1)
        XCTAssertEqual(lower.idleMinutes, 1)
        XCTAssertEqual(lower.eyeBreakIntervalMinutes, 5)
        XCTAssertEqual(lower.eyeBreakDurationSeconds, 10)
        let upper = BreakSettings(prewarningMinutes: 999, idleMinutes: 999,
                                  eyeBreakIntervalMinutes: 999, eyeBreakDurationSeconds: 999)
        XCTAssertEqual(upper.prewarningMinutes, 5)
        XCTAssertEqual(upper.idleMinutes, 30)
        XCTAssertEqual(upper.eyeBreakIntervalMinutes, 60)
        XCTAssertEqual(upper.eyeBreakDurationSeconds, 60)
    }
}

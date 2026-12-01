import Foundation

/// Local preferences. Weekdays use Calendar's numbering: Sunday = 1, Monday = 2.
public struct BreakSettings: Codable, Equatable, Sendable {
    public var workMinutes: Int
    public var breakMinutes: Int
    public var snoozeMinutes: Int
    public var soundEnabled: Bool
    public var scheduleEnabled: Bool
    public var scheduleStartMinutes: Int
    public var scheduleEndMinutes: Int
    public var weekdays: Set<Int>
    public var lunchEnabled: Bool
    public var lunchStartMinutes: Int
    public var lunchDurationMinutes: Int
    public var prewarningEnabled: Bool
    public var prewarningMinutes: Int
    public var idleDetectionEnabled: Bool
    public var idleMinutes: Int
    public var eyeBreaksEnabled: Bool
    public var eyeBreakIntervalMinutes: Int
    public var eyeBreakDurationSeconds: Int
    /// Applies only to the current session and is never persisted.
    public var examMode: Bool

    public init(
        workMinutes: Int = 60,
        breakMinutes: Int = 10,
        snoozeMinutes: Int = 5,
        soundEnabled: Bool = true,
        scheduleEnabled: Bool = false,
        scheduleStartMinutes: Int = 9 * 60,
        scheduleEndMinutes: Int = 18 * 60,
        weekdays: Set<Int> = Set(2...6),
        lunchEnabled: Bool = false,
        lunchStartMinutes: Int = 12 * 60 + 30,
        lunchDurationMinutes: Int = 30,
        prewarningEnabled: Bool = true,
        prewarningMinutes: Int = 1,
        idleDetectionEnabled: Bool = false,
        idleMinutes: Int = 5,
        eyeBreaksEnabled: Bool = false,
        eyeBreakIntervalMinutes: Int = 20,
        eyeBreakDurationSeconds: Int = 20,
        examMode: Bool = false
    ) {
        self.workMinutes = workMinutes
        self.breakMinutes = breakMinutes
        self.snoozeMinutes = snoozeMinutes
        self.soundEnabled = soundEnabled
        self.scheduleEnabled = scheduleEnabled
        self.scheduleStartMinutes = scheduleStartMinutes
        self.scheduleEndMinutes = scheduleEndMinutes
        self.weekdays = weekdays
        self.lunchEnabled = lunchEnabled
        self.lunchStartMinutes = lunchStartMinutes
        self.lunchDurationMinutes = lunchDurationMinutes
        self.prewarningEnabled = prewarningEnabled
        self.prewarningMinutes = prewarningMinutes
        self.idleDetectionEnabled = idleDetectionEnabled
        self.idleMinutes = idleMinutes
        self.eyeBreaksEnabled = eyeBreaksEnabled
        self.eyeBreakIntervalMinutes = eyeBreakIntervalMinutes
        self.eyeBreakDurationSeconds = eyeBreakDurationSeconds
        self.examMode = examMode
        self = normalized()
    }

    private enum CodingKeys: String, CodingKey {
        case workMinutes, breakMinutes, snoozeMinutes, soundEnabled
        case scheduleEnabled, scheduleStartMinutes, scheduleEndMinutes, weekdays
        case lunchEnabled, lunchStartMinutes, lunchDurationMinutes
        case prewarningEnabled, prewarningMinutes, idleDetectionEnabled, idleMinutes
        case eyeBreaksEnabled, eyeBreakIntervalMinutes, eyeBreakDurationSeconds
    }

    /// New optional preferences must not discard settings saved by older versions.
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            workMinutes: try values.decodeIfPresent(Int.self, forKey: .workMinutes) ?? 60,
            breakMinutes: try values.decodeIfPresent(Int.self, forKey: .breakMinutes) ?? 10,
            snoozeMinutes: try values.decodeIfPresent(Int.self, forKey: .snoozeMinutes) ?? 5,
            soundEnabled: try values.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? true,
            scheduleEnabled: try values.decodeIfPresent(Bool.self, forKey: .scheduleEnabled) ?? false,
            scheduleStartMinutes: try values.decodeIfPresent(Int.self, forKey: .scheduleStartMinutes) ?? 9 * 60,
            scheduleEndMinutes: try values.decodeIfPresent(Int.self, forKey: .scheduleEndMinutes) ?? 18 * 60,
            weekdays: try values.decodeIfPresent(Set<Int>.self, forKey: .weekdays) ?? Set(2...6),
            lunchEnabled: try values.decodeIfPresent(Bool.self, forKey: .lunchEnabled) ?? false,
            lunchStartMinutes: try values.decodeIfPresent(Int.self, forKey: .lunchStartMinutes) ?? 12 * 60 + 30,
            lunchDurationMinutes: try values.decodeIfPresent(Int.self, forKey: .lunchDurationMinutes) ?? 30,
            prewarningEnabled: try values.decodeIfPresent(Bool.self, forKey: .prewarningEnabled) ?? true,
            prewarningMinutes: try values.decodeIfPresent(Int.self, forKey: .prewarningMinutes) ?? 1,
            idleDetectionEnabled: try values.decodeIfPresent(Bool.self, forKey: .idleDetectionEnabled) ?? false,
            idleMinutes: try values.decodeIfPresent(Int.self, forKey: .idleMinutes) ?? 5,
            eyeBreaksEnabled: try values.decodeIfPresent(Bool.self, forKey: .eyeBreaksEnabled) ?? false,
            eyeBreakIntervalMinutes: try values.decodeIfPresent(Int.self, forKey: .eyeBreakIntervalMinutes) ?? 20,
            eyeBreakDurationSeconds: try values.decodeIfPresent(Int.self, forKey: .eyeBreakDurationSeconds) ?? 20
        )
    }

    public var workDuration: TimeInterval { TimeInterval(workMinutes * 60) }
    public var breakDuration: TimeInterval { TimeInterval(breakMinutes * 60) }
    public var snoozeDuration: TimeInterval { TimeInterval(snoozeMinutes * 60) }
    public var lunchDuration: TimeInterval { TimeInterval(lunchDurationMinutes * 60) }
    public var prewarningDuration: TimeInterval { TimeInterval(prewarningMinutes * 60) }
    public var idleDuration: TimeInterval { TimeInterval(idleMinutes * 60) }
    public var eyeBreakInterval: TimeInterval { TimeInterval(eyeBreakIntervalMinutes * 60) }
    public var eyeBreakDuration: TimeInterval { TimeInterval(eyeBreakDurationSeconds) }

    /// Normalize externally edited values before applying them to a running session.
    public func normalized() -> BreakSettings {
        var copy = self
        copy.workMinutes = min(180, max(5, workMinutes))
        copy.breakMinutes = min(120, max(1, breakMinutes))
        copy.snoozeMinutes = min(15, max(1, snoozeMinutes))
        copy.scheduleStartMinutes = min(1439, max(0, scheduleStartMinutes))
        copy.scheduleEndMinutes = min(1439, max(0, scheduleEndMinutes))
        copy.weekdays = weekdays.intersection(Set(1...7))
        copy.lunchStartMinutes = min(1439, max(0, lunchStartMinutes))
        copy.lunchDurationMinutes = min(120, max(1, lunchDurationMinutes))
        copy.prewarningMinutes = min(5, max(1, prewarningMinutes))
        copy.idleMinutes = min(30, max(1, idleMinutes))
        copy.eyeBreakIntervalMinutes = min(60, max(5, eyeBreakIntervalMinutes))
        copy.eyeBreakDurationSeconds = min(60, max(10, eyeBreakDurationSeconds))
        return copy
    }

    /// The reminder is eligible only inside its daily window, including midnight.
    public func lunchInterval(containing date: Date, calendar: Calendar = .current) -> DateInterval? {
        guard lunchEnabled else { return nil }
        let day = calendar.startOfDay(for: date)
        for offset in [-1, 0] {
            guard let candidate = calendar.date(byAdding: .day, value: offset, to: day),
                  let start = lunchStart(on: candidate, calendar: calendar)
            else { continue }
            let end = start.addingTimeInterval(lunchDuration)
            if date >= start && date < end { return DateInterval(start: start, end: end) }
        }
        return nil
    }

    /// Daily wall-clock reminder, independent of the active learning schedule.
    /// The session wakes for it only while learning is active.
    public func nextLunchDate(after date: Date, calendar: Calendar = .current) -> Date? {
        guard lunchEnabled else { return nil }
        let day = calendar.startOfDay(for: date)
        for offset in 0...2 {
            guard let candidate = calendar.date(byAdding: .day, value: offset, to: day),
                  let start = lunchStart(on: candidate, calendar: calendar)
            else { continue }
            if start > date { return start }
        }
        return nil
    }

    func lunchStart(on day: Date, calendar: Calendar) -> Date? {
        wallClockDate(minutes: lunchStartMinutes, on: day, calendar: calendar)
    }

    public func isActive(at date: Date, calendar: Calendar = .current) -> Bool {
        guard scheduleEnabled else { return true }
        let day = calendar.startOfDay(for: date)
        // An overnight window belongs to the day on which it starts.
        for offset in [-1, 0] {
            guard let candidate = calendar.date(byAdding: .day, value: offset, to: day),
                  let interval = activeInterval(startingOn: candidate, calendar: calendar)
            else { continue }
            if date >= interval.start && date < interval.end { return true }
        }
        return false
    }

    /// The next scheduled opening strictly after date. Nil if no weekdays are selected.
    public func nextActiveDate(after date: Date, calendar: Calendar = .current) -> Date? {
        guard scheduleEnabled else { return nil }
        return nearbyIntervals(after: date, calendar: calendar)
            .map(\.start)
            .filter { $0 > date }
            .min()
    }

    /// Includes both opening and closing boundaries; useful for a single scheduled wake-up.
    public func nextBoundary(after date: Date, calendar: Calendar = .current) -> Date? {
        guard scheduleEnabled else { return nil }
        return nearbyIntervals(after: date, calendar: calendar)
            .flatMap { [$0.start, $0.end] }
            .filter { $0 > date }
            .min()
    }

    private func nearbyIntervals(after date: Date, calendar: Calendar) -> [DateInterval] {
        let day = calendar.startOfDay(for: date)
        return (-1...8).compactMap { offset in
            guard let candidate = calendar.date(byAdding: .day, value: offset, to: day) else { return nil }
            return activeInterval(startingOn: candidate, calendar: calendar)
        }
    }

    private func activeInterval(startingOn day: Date, calendar: Calendar) -> DateInterval? {
        guard weekdays.contains(calendar.component(.weekday, from: day)),
              let start = wallClockDate(minutes: scheduleStartMinutes, on: day, calendar: calendar)
        else { return nil }

        // Equal clock times mean a 24-hour window, with calendar arithmetic preserving DST.
        let endDay: Date
        if scheduleEndMinutes <= scheduleStartMinutes {
            guard let followingDay = calendar.date(byAdding: .day, value: 1, to: day) else { return nil }
            endDay = followingDay
        } else {
            endDay = day
        }
        guard let end = wallClockDate(minutes: scheduleEndMinutes, on: endDay, calendar: calendar), end > start
        else { return nil }
        return DateInterval(start: start, end: end)
    }

    private func wallClockDate(minutes: Int, on day: Date, calendar: Calendar) -> Date? {
        calendar.date(
            bySettingHour: minutes / 60,
            minute: minutes % 60,
            second: 0,
            of: day,
            matchingPolicy: .nextTime,
            repeatedTimePolicy: .first,
            direction: .forward
        )
    }
}

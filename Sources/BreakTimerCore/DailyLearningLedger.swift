import Foundation

/// Stores confirmed learning durations by local calendar day.
/// The caller supplies only intervals that should count and must avoid overlaps.
public struct DailyLearningLedger: Codable, Equatable, Sendable {
    public private(set) var totals: [String: TimeInterval]

    public init() {
        totals = [:]
    }

    /// Records the half-open interval `[start, end)`, splitting it at local midnight.
    /// Calendar day boundaries preserve the actual elapsed duration on DST changes.
    public mutating func record(
        from start: Date,
        to end: Date,
        calendar: Calendar = .current
    ) {
        guard start.timeIntervalSinceReferenceDate.isFinite,
              end.timeIntervalSinceReferenceDate.isFinite,
              end > start else { return }

        var cursor = start
        while cursor < end {
            guard let day = calendar.dateInterval(of: .day, for: cursor),
                  day.end > cursor else { return }

            let segmentEnd = min(end, day.end)
            let key = Self.dayKey(for: cursor, calendar: calendar)
            totals[key, default: 0] += segmentEnd.timeIntervalSince(cursor)
            cursor = segmentEnd
        }
    }

    public func total(on date: Date, calendar: Calendar = .current) -> TimeInterval {
        totals[Self.dayKey(for: date, calendar: calendar), default: 0]
    }

    private static func dayKey(for date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            components.year ?? 0,
            components.month ?? 0,
            components.day ?? 0
        )
    }
}

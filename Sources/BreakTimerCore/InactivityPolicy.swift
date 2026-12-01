import Foundation

/// Calculates inactivity cutoffs without reading input events or changing statistics.
public enum InactivityPolicy {
    /// The tolerance before this date still counts as learning. A later checkpoint
    /// moves the cutoff forward so already committed time is never removed.
    public static func suspensionDate(
        at date: Date,
        idleSeconds: TimeInterval,
        monitoringStartedAt: Date,
        threshold: TimeInterval,
        earliestUncommittedAt: Date? = nil
    ) -> Date? {
        guard let deadline = inactivityDeadline(
            at: date,
            idleSeconds: idleSeconds,
            monitoringStartedAt: monitoringStartedAt,
            threshold: threshold
        ), date >= deadline else { return nil }

        if let earliestUncommittedAt {
            guard isFinite(earliestUncommittedAt), earliestUncommittedAt <= date else { return nil }
            return max(deadline, earliestUncommittedAt)
        }
        return deadline
    }

    /// Recheck at most every 15 seconds, or sooner when the known threshold arrives.
    /// An already reached threshold returns date so the caller can handle it now.
    public static func nextCheckDate(
        at date: Date,
        idleSeconds: TimeInterval,
        monitoringStartedAt: Date,
        threshold: TimeInterval
    ) -> Date? {
        guard let deadline = inactivityDeadline(
            at: date,
            idleSeconds: idleSeconds,
            monitoringStartedAt: monitoringStartedAt,
            threshold: threshold
        ) else { return nil }
        return min(date.addingTimeInterval(15), max(date, deadline))
    }

    private static func inactivityDeadline(
        at date: Date,
        idleSeconds: TimeInterval,
        monitoringStartedAt: Date,
        threshold: TimeInterval
    ) -> Date? {
        guard isFinite(date), isFinite(monitoringStartedAt), monitoringStartedAt <= date,
              idleSeconds.isFinite, idleSeconds >= 0,
              threshold.isFinite, threshold > 0 else { return nil }

        let lastInputAt = date.addingTimeInterval(-idleSeconds)
        guard isFinite(lastInputAt) else { return nil }
        let deadline = max(lastInputAt, monitoringStartedAt).addingTimeInterval(threshold)
        return isFinite(deadline) ? deadline : nil
    }

    private static func isFinite(_ date: Date) -> Bool {
        date.timeIntervalSinceReferenceDate.isFinite
    }
}

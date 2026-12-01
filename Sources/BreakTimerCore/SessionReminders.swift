import Foundation

public enum SessionAdvisory: Equatable, Sendable {
    case prewarning(breakAt: Date, kind: BreakKind)
    case eyeBreak(seconds: Int)
}

/// Plans quiet reminders without changing the work session or learning totals.
/// Reset on explicit session start/resume and evaluate before asking for a wake date.
public struct SessionReminders: Equatable, Sendable {
    private var eyeAnchor: Date?
    private var lastWarning: WarningKey?

    private struct WarningKey: Equatable, Sendable {
        let date: Date
        let kind: BreakKind
    }

    public init() {}

    /// Restart the eye interval without repeating a warning for the same deadline.
    /// A changed break date or kind identifies a new warning automatically.
    public mutating func reset(at date: Date) {
        eyeAnchor = date
    }

    public mutating func evaluate(
        session: BreakSession,
        at date: Date,
        calendar: Calendar = .current
    ) -> SessionAdvisory? {
        guard canRemind(session, at: date, calendar: calendar),
              let breakAt = session.nextBreakDate(after: date, calendar: calendar), breakAt > date
        else { return nil }
        if eyeAnchor == nil { eyeAnchor = date }
        let settings = session.settings
        let warning = warningKey(session, at: date, calendar: calendar, breakAt: breakAt)
        let warningStart = breakAt.addingTimeInterval(-settings.prewarningDuration)

        if settings.prewarningEnabled, date >= warningStart, warning != lastWarning {
            lastWarning = warning
            return .prewarning(breakAt: breakAt, kind: warning.kind)
        }

        guard settings.eyeBreaksEnabled,
              !isWarningWindow(settings: settings, at: date, breakAt: breakAt),
              date.addingTimeInterval(settings.eyeBreakDuration) <= breakAt,
              let eyeAnchor, date >= eyeAnchor.addingTimeInterval(settings.eyeBreakInterval)
        else { return nil }
        // Start the next interval here instead of replaying reminders missed during a delay.
        self.eyeAnchor = date
        return .eyeBreak(seconds: settings.eyeBreakDurationSeconds)
    }

    public func nextWakeDate(
        session: BreakSession,
        after date: Date,
        calendar: Calendar = .current
    ) -> Date? {
        guard canRemind(session, at: date, calendar: calendar),
              let breakAt = session.nextBreakDate(after: date, calendar: calendar), breakAt > date
        else { return nil }
        let settings = session.settings
        var candidates: [Date] = []
        let warning = warningKey(session, at: date, calendar: calendar, breakAt: breakAt)
        let warningStart = breakAt.addingTimeInterval(-settings.prewarningDuration)

        if settings.prewarningEnabled, warning != lastWarning, warningStart > date {
            candidates.append(warningStart)
        }
        if settings.eyeBreaksEnabled {
            let eyeAt = (eyeAnchor ?? date).addingTimeInterval(settings.eyeBreakInterval)
            if eyeAt > date,
               !isWarningWindow(settings: settings, at: eyeAt, breakAt: breakAt),
               eyeAt.addingTimeInterval(settings.eyeBreakDuration) <= breakAt {
                candidates.append(eyeAt)
            }
        }
        return candidates.min()
    }

    private func canRemind(_ session: BreakSession, at date: Date, calendar: Calendar) -> Bool {
        session.phase == .working && !session.isSystemSleeping && !session.settings.examMode
            && session.settings.isActive(at: date, calendar: calendar)
    }

    private func warningKey(_ session: BreakSession, at date: Date, calendar: Calendar, breakAt: Date) -> WarningKey {
        WarningKey(date: breakAt, kind: session.nextBreakKind(after: date, calendar: calendar))
    }

    private func isWarningWindow(settings: BreakSettings, at date: Date, breakAt: Date) -> Bool {
        settings.prewarningEnabled && date >= breakAt.addingTimeInterval(-settings.prewarningDuration)
    }
}

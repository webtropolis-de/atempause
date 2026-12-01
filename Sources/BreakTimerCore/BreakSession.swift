import Foundation

public enum BreakPhase: String, Equatable, Sendable {
    case working
    case breakDue
    case resting
    case readyToReturn
    case suspended
    case outsideSchedule
}

public enum BreakKind: String, Equatable, Sendable {
    case regular
    case lunch
}

/// A deterministic state machine with no timers, I/O, or dependencies on app lifecycle.
/// The host schedules one wake-up at nextWakeDate and forwards explicit user actions.
public struct BreakSession: Equatable, Sendable {
    public private(set) var settings: BreakSettings
    public private(set) var phase: BreakPhase
    public private(set) var deadline: Date?
    public private(set) var completedBreaks = 0
    public private(set) var isSystemSleeping = false
    public private(set) var breakKind: BreakKind = .regular

    private var phaseDuration: TimeInterval = 0
    private var suspendedRemaining: TimeInterval = 0
    private var sleepRemaining: TimeInterval?
    private var pendingLunchStart: Date?
    private var lastHandledLunchStart: Date?
    private var pauseStartedAt: Date?
    private var workBeforeLunch: SavedWork?
    private var savedWorkSleepRemaining: TimeInterval?
    private var savedWorkSuspendedRemaining: TimeInterval?

    private struct SavedWork: Equatable, Sendable {
        var phase: BreakPhase
        var deadline: Date?
        var duration: TimeInterval
    }

    /// A reminder does not check the user out. Learning ends at explicit break start.
    public var isLearning: Bool {
        !isSystemSleeping && (phase == .working || phase == .breakDue)
    }

    public init(settings: BreakSettings = BreakSettings(), now: Date = Date(), calendar: Calendar = .current) {
        self.settings = settings.normalized()
        phase = .outsideSchedule
        if self.settings.isActive(at: now, calendar: calendar) {
            beginWorking(duration: self.settings.workDuration, at: now)
        }
    }

    public func remaining(at date: Date = Date()) -> TimeInterval {
        if phase == .suspended { return suspendedRemaining }
        if phase == .working, let sleepRemaining { return sleepRemaining }
        return max(0, deadline?.timeIntervalSince(date) ?? 0)
    }

    /// Elapsed fraction of the current work/break interval, clamped to 0...1.
    public func progress(at date: Date = Date()) -> Double {
        if phase == .breakDue || phase == .readyToReturn { return 1 }
        guard phaseDuration > 0, phase != .outsideSchedule else { return 0 }
        return min(1, max(0, 1 - remaining(at: date) / phaseDuration))
    }

    /// Matches the working countdown when a planned lunch comes before work ends.
    public func progressToNextBreak(at date: Date = Date(), calendar: Calendar = .current) -> Double {
        guard phase == .working, !isSystemSleeping,
              let deadline, let end = nextBreakDate(after: date, calendar: calendar)
        else { return progress(at: date) }
        let start = deadline.addingTimeInterval(-phaseDuration)
        let duration = end.timeIntervalSince(start)
        guard duration > 0 else { return 1 }
        return min(1, max(0, date.timeIntervalSince(start) / duration))
    }

    public func nextWakeDate(after date: Date = Date(), calendar: Calendar = .current) -> Date? {
        guard !isSystemSleeping else { return nil }
        switch phase {
        case .working:
            return [deadline, settings.nextBoundary(after: date, calendar: calendar), nextLunchWake(after: date, calendar: calendar)]
                .compactMap { $0 }.min()
        case .breakDue:
            return [settings.nextBoundary(after: date, calendar: calendar), nextLunchWake(after: date, calendar: calendar)]
                .compactMap { $0 }.min()
        case .resting:
            return deadline
        case .outsideSchedule:
            return settings.nextActiveDate(after: date, calendar: calendar)
        case .readyToReturn, .suspended:
            return nil
        }
    }

    /// The next actual break, excluding scheduler-only learning-window edges.
    public func nextBreakDate(after date: Date = Date(), calendar: Calendar = .current) -> Date? {
        switch phase {
        case .working:
            let lunch = nextLunchWake(after: date, calendar: calendar)
                .flatMap { settings.isActive(at: $0, calendar: calendar) ? $0 : nil }
            return [deadline, lunch].compactMap { $0 }.min()
        case .resting: return deadline
        case .breakDue, .readyToReturn: return date
        case .suspended, .outsideSchedule: return nil
        }
    }

    public func nextBreakKind(after date: Date = Date(), calendar: Calendar = .current) -> BreakKind {
        guard phase == .working else { return breakKind }
        if let lunch = nextLunchWake(after: date, calendar: calendar),
           settings.isActive(at: lunch, calendar: calendar),
           deadline.map({ lunch <= $0 }) ?? true {
            return .lunch
        }
        return breakKind
    }

    public mutating func refresh(at date: Date = Date(), calendar: Calendar = .current) {
        guard !isSystemSleeping else { return }
        if (!settings.lunchEnabled || settings.examMode), pendingLunchStart != nil { cancelPendingLunch(at: date) }
        let active = settings.isActive(at: date, calendar: calendar)
        switch phase {
        case .working:
            if !active {
                moveOutsideSchedule()
            } else if let deadline, deadline <= date {
                phase = .breakDue
                self.deadline = nil
            }
        case .breakDue:
            if !active { moveOutsideSchedule() }
        case .resting:
            markCoveredLunch(at: date, calendar: calendar)
            if let deadline, deadline <= date {
                phase = .readyToReturn
                self.deadline = nil
            }
        case .outsideSchedule:
            if active { beginWorking(duration: settings.workDuration, at: date) }
        case .readyToReturn:
            markCoveredLunch(at: date, calendar: calendar)
        case .suspended:
            break
        }
        if phase == .working || phase == .breakDue {
            requestScheduledLunch(at: date, calendar: calendar)
        }
    }

    /// Starting a selected session is explicit and cannot dismiss a due/active break.
    @discardableResult
    public mutating func startSession(settings: BreakSettings, at date: Date = Date(), calendar: Calendar = .current) -> Bool {
        refresh(at: date, calendar: calendar)
        guard !isSystemSleeping,
              phase == .working || phase == .suspended || phase == .outsideSchedule
        else { return false }
        self.settings = settings.normalized()
        if self.settings.isActive(at: date, calendar: calendar) {
            beginWorking(duration: self.settings.workDuration, at: date)
            refresh(at: date, calendar: calendar)
        } else {
            moveOutsideSchedule()
        }
        return true
    }

    /// An actual break starts only after this explicit user action.
    @discardableResult
    public mutating func startBreak(at date: Date = Date(), calendar: Calendar = .current) -> Bool {
        refresh(at: date, calendar: calendar)
        guard !isSystemSleeping, phase == .working || phase == .breakDue else { return false }
        beginBreak(kind: breakKind, at: date, calendar: calendar)
        return true
    }

    /// A manual lunch does not require the daily reminder to be enabled.
    @discardableResult
    public mutating func startLunchBreak(at date: Date = Date(), calendar: Calendar = .current) -> Bool {
        refresh(at: date, calendar: calendar)
        guard !isSystemSleeping, phase == .working || phase == .breakDue else { return false }
        beginBreak(kind: .lunch, at: date, calendar: calendar)
        return true
    }

    /// A finished countdown never resumes work itself; only check-in does.
    @discardableResult
    public mutating func checkIn(at date: Date = Date(), calendar: Calendar = .current) -> Bool {
        refresh(at: date, calendar: calendar)
        guard !isSystemSleeping, phase == .readyToReturn else { return false }
        completedBreaks += 1
        if settings.isActive(at: date, calendar: calendar) {
            beginWorking(duration: settings.workDuration, at: date)
        } else {
            moveOutsideSchedule()
        }
        return true
    }

    @discardableResult
    public mutating func snooze(at date: Date = Date(), calendar: Calendar = .current) -> Bool {
        refresh(at: date, calendar: calendar)
        guard !isSystemSleeping, phase == .breakDue else { return false }
        let retainingLunch = pendingLunchStart != nil
        beginWorking(duration: settings.snoozeDuration, at: date, retainingLunch: retainingLunch)
        return true
    }

    /// Manual suspension applies only to reminders, never to a break already confirmed.
    public mutating func suspend(at date: Date = Date(), calendar: Calendar = .current) {
        refresh(at: date, calendar: calendar)
        guard !isSystemSleeping,
              phase == .working || phase == .breakDue || phase == .outsideSchedule
        else { return }
        suspendedRemaining = phase == .outsideSchedule ? settings.workDuration : remaining(at: date)
        savedWorkSuspendedRemaining = workBeforeLunch?.deadline.map { max(0, $0.timeIntervalSince(date)) }
        phase = .suspended
        deadline = nil
    }

    /// Ends the learning day from any phase. No timer or scheduled window can
    /// restart it; the next explicit start begins with a full work interval.
    public mutating func endSession(at date: Date = Date(), calendar: Calendar = .current) {
        if phase == .resting || phase == .readyToReturn {
            markCoveredLunch(at: date, calendar: calendar)
        }
        clearPendingLunch()
        sleepRemaining = nil
        savedWorkSleepRemaining = nil
        savedWorkSuspendedRemaining = nil
        pauseStartedAt = nil
        settings.examMode = false
        phase = .suspended
        deadline = nil
        phaseDuration = settings.workDuration
        suspendedRemaining = settings.workDuration
    }

    public mutating func resume(at date: Date = Date(), calendar: Calendar = .current) {
        guard !isSystemSleeping, phase == .suspended else { return }
        restoreSavedWorkDeadline(remaining: savedWorkSuspendedRemaining, at: date)
        savedWorkSuspendedRemaining = nil
        discardExpiredLunch(at: date)
        if !settings.isActive(at: date, calendar: calendar) {
            moveOutsideSchedule()
        } else if suspendedRemaining <= 0 {
            phase = .breakDue
            deadline = nil
        } else {
            let originalDuration = phaseDuration
            beginWorking(duration: suspendedRemaining, at: date, retainingLunch: pendingLunchStart != nil)
            if originalDuration > 0 { phaseDuration = originalDuration }
        }
        refresh(at: date, calendar: calendar)
    }

    /// Changing the work interval restarts work with that full interval. Sound, snooze,
    /// and break-duration edits preserve work progress. A due reminder remains due,
    /// and an active break is never shortened.
    public mutating func updateSettings(_ settings: BreakSettings, at date: Date = Date(), calendar: Calendar = .current) {
        // Resolve the old deadline first, even if its scheduled timer fires after this edit.
        refresh(at: date, calendar: calendar)
        let updated = settings.normalized()
        let workChanged = updated.workMinutes != self.settings.workMinutes
        let lunchChanged = updated.lunchEnabled != self.settings.lunchEnabled
            || updated.lunchStartMinutes != self.settings.lunchStartMinutes
            || updated.lunchDurationMinutes != self.settings.lunchDurationMinutes
        self.settings = updated
        if lunchChanged, pendingLunchStart != nil { cancelPendingLunch(at: date) }
        if workChanged, phase == .working, pendingLunchStart == nil {
            if isSystemSleeping {
                sleepRemaining = updated.workDuration
                phaseDuration = updated.workDuration
            } else if updated.isActive(at: date, calendar: calendar) {
                beginWorking(duration: updated.workDuration, at: date)
            }
        } else if workChanged, phase == .suspended, pendingLunchStart == nil {
            suspendedRemaining = updated.workDuration
            phaseDuration = updated.workDuration
        }
        refresh(at: date, calendar: calendar)
    }

    /// Sleep (and screen locking, if forwarded by the host) freezes remaining work time.
    /// The confirmed break countdown intentionally continues in wall-clock time.
    public mutating func systemWillSleep(at date: Date = Date()) {
        guard !isSystemSleeping else { return }
        if phase == .working { sleepRemaining = remaining(at: date) }
        savedWorkSleepRemaining = workBeforeLunch?.deadline.map { max(0, $0.timeIntervalSince(date)) }
        isSystemSleeping = true
    }

    public mutating func systemDidWake(at date: Date = Date(), calendar: Calendar = .current) {
        guard isSystemSleeping else {
            refresh(at: date, calendar: calendar)
            return
        }
        isSystemSleeping = false
        if phase == .working, let sleepRemaining {
            deadline = date.addingTimeInterval(sleepRemaining)
        }
        sleepRemaining = nil
        restoreSavedWorkDeadline(remaining: savedWorkSleepRemaining, at: date)
        savedWorkSleepRemaining = nil
        discardExpiredLunch(at: date)
        refresh(at: date, calendar: calendar)
    }

    private mutating func beginWorking(duration: TimeInterval, at date: Date, retainingLunch: Bool = false) {
        phase = .working
        phaseDuration = duration
        deadline = date.addingTimeInterval(duration)
        suspendedRemaining = 0
        pauseStartedAt = nil
        if !retainingLunch { clearPendingLunch() }
    }

    private mutating func moveOutsideSchedule() {
        phase = .outsideSchedule
        deadline = nil
        phaseDuration = 0
        sleepRemaining = nil
        clearPendingLunch()
        pauseStartedAt = nil
    }

    private mutating func beginBreak(kind: BreakKind, at date: Date, calendar: Calendar) {
        let duration = kind == .lunch ? settings.lunchDuration : settings.breakDuration
        if kind == .lunch {
            lastHandledLunchStart = pendingLunchStart
                ?? settings.lunchInterval(containing: date, calendar: calendar)?.start
                ?? settings.lunchStart(on: calendar.startOfDay(for: date), calendar: calendar)
        }
        clearPendingLunch()
        breakKind = kind
        phase = .resting
        phaseDuration = duration
        deadline = date.addingTimeInterval(duration)
        pauseStartedAt = date
    }

    private mutating func requestScheduledLunch(at date: Date, calendar: Calendar) {
        guard !settings.examMode, pendingLunchStart == nil,
              let interval = settings.lunchInterval(containing: date, calendar: calendar),
              interval.start != lastHandledLunchStart
        else { return }
        workBeforeLunch = SavedWork(phase: phase, deadline: deadline, duration: phaseDuration)
        pendingLunchStart = interval.start
        breakKind = .lunch
        phase = .breakDue
        deadline = nil
    }

    private func nextLunchWake(after date: Date, calendar: Calendar) -> Date? {
        guard !settings.examMode, pendingLunchStart == nil else { return nil }
        if let interval = settings.lunchInterval(containing: date, calendar: calendar),
           interval.start != lastHandledLunchStart { return date }
        guard let next = settings.nextLunchDate(after: date, calendar: calendar) else { return nil }
        return next == lastHandledLunchStart
            ? settings.nextLunchDate(after: next, calendar: calendar)
            : next
    }

    private mutating func markCoveredLunch(at date: Date, calendar: Calendar) {
        guard let pauseStartedAt else { return }
        var covered = settings.lunchInterval(containing: date, calendar: calendar)?.start
        if let next = settings.nextLunchDate(after: pauseStartedAt.addingTimeInterval(-0.001), calendar: calendar), next <= date {
            covered = max(covered ?? .distantPast, next)
        }
        if let covered { lastHandledLunchStart = max(lastHandledLunchStart ?? .distantPast, covered) }
    }

    private mutating func discardExpiredLunch(at date: Date) {
        guard let pendingLunchStart,
              date >= pendingLunchStart.addingTimeInterval(settings.lunchDuration)
        else { return }
        cancelPendingLunch(at: date)
    }

    private mutating func restoreSavedWorkDeadline(remaining: TimeInterval?, at date: Date) {
        guard let remaining, workBeforeLunch?.phase == .working else { return }
        workBeforeLunch?.deadline = date.addingTimeInterval(remaining)
    }

    private mutating func cancelPendingLunch(at date: Date) {
        guard let saved = workBeforeLunch else { clearPendingLunch(); return }
        let wasSuspended = phase == .suspended
        phase = saved.phase
        deadline = saved.deadline
        phaseDuration = saved.duration
        if wasSuspended {
            suspendedRemaining = savedWorkSuspendedRemaining ?? max(0, saved.deadline?.timeIntervalSince(date) ?? 0)
            phase = .suspended
            deadline = nil
        }
        clearPendingLunch()
    }

    private mutating func clearPendingLunch() {
        pendingLunchStart = nil
        workBeforeLunch = nil
        breakKind = .regular
    }
}

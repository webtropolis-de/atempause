import AppKit
import BreakTimerCore
import Observation
import ServiceManagement
import UniformTypeIdentifiers

/// Owns deadlines and local storage. Rendering clocks live only in visible views.
@MainActor @Observable
final class BreakController {
    private(set) var session: BreakSession
    private(set) var ledger: DailyLearningLedger
    private(set) var loginEnabled = false
    private(set) var loginNeedsApproval = false
    private(set) var isIdleSuspended = false
    private(set) var isSessionEnded = true
    var statusMessage: String?

    @ObservationIgnored var onAttention: (() -> Void)?
    @ObservationIgnored var onDismissReminder: (() -> Void)?
    @ObservationIgnored var onPreview: (() -> Void)?
    @ObservationIgnored var onAdvisory: ((SessionAdvisory) -> Void)?
    @ObservationIgnored var onDismissAdvisory: (() -> Void)?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let schedulingEnabled: Bool
    @ObservationIgnored private let nowProvider: () -> Date
    @ObservationIgnored private let idleSecondsProvider: () -> TimeInterval?
    @ObservationIgnored private let canCheckIdle: Bool
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var learningAnchor: Date?
    @ObservationIgnored private var monitoringStartedAt: Date?
    @ObservationIgnored private var lastLearningSave: Date?
    @ObservationIgnored private var reminders = SessionReminders()
    @ObservationIgnored private var unavailableReasons: Set<String> = []
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var distributedObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var systemObservers: [NSObjectProtocol] = []

    var settings: BreakSettings { session.settings }
    var phase: BreakPhase { session.phase }

    func shouldShowWelcome() -> Bool {
        guard !defaults.bool(forKey: "welcomeShown.v1") else { return false }
        defaults.set(true, forKey: "welcomeShown.v1")
        return true
    }

    init(defaults: UserDefaults = .standard, schedulingEnabled: Bool = true,
         now: @escaping () -> Date = Date.init, idleSeconds: (() -> TimeInterval?)? = nil) {
        self.defaults = defaults
        self.schedulingEnabled = schedulingEnabled
        nowProvider = now
        idleSecondsProvider = idleSeconds ?? { SystemIdleMonitor.secondsSinceLastInput() }
        canCheckIdle = schedulingEnabled || idleSeconds != nil
        let settings = defaults.data(forKey: "settings.v1")
            .flatMap { try? JSONDecoder().decode(BreakSettings.self, from: $0) } ?? BreakSettings()
        ledger = defaults.data(forKey: "learning.v1")
            .flatMap { try? JSONDecoder().decode(DailyLearningLedger.self, from: $0) } ?? DailyLearningLedger()
        let now = now()
        session = BreakSession(settings: settings, now: now)
        // Relaunching never silently starts recording a new learning session.
        session.suspend(at: now)
        if schedulingEnabled {
            observeWorkspace()
            refreshLoginStatus()
        }
    }

    func startLearning() {
        change(resetAuxiliaries: true) { $0.resume(at: $1) }
        if phase != .suspended { isSessionEnded = false }
    }
    func startSession(_ settings: BreakSettings) {
        var started = false
        change(resetAuxiliaries: true) { started = $0.startSession(settings: settings, at: $1) }
        if started {
            isSessionEnded = false
            save(settings: session.settings, key: "settings.v1")
        }
    }
    func pauseLearning() {
        change { $0.suspend(at: $1) }
        isIdleSuspended = false
    }
    func endSession() {
        change(resetAuxiliaries: true) { $0.endSession(at: $1) }
        isIdleSuspended = false
        isSessionEnded = true
        // Also close windows when ending an already paused session.
        onDismissReminder?()
        onDismissAdvisory?()
    }
    func startBreak() {
        change { _ = $0.startBreak(at: $1) }
        if phase == .resting { onAttention?() }
    }
    func startLunchBreak() {
        change { _ = $0.startLunchBreak(at: $1) }
        if phase == .resting { onAttention?() }
    }
    func checkIn(settings: BreakSettings? = nil) {
        change(resetAuxiliaries: true) {
            $0.refresh(at: $1)
            guard $0.phase == .readyToReturn else { return }
            var nextSettings = settings ?? $0.settings
            if settings == nil { nextSettings.examMode = false }
            $0.updateSettings(nextSettings, at: $1)
            _ = $0.checkIn(at: $1)
        }
        if settings != nil { save(settings: session.settings, key: "settings.v1") }
    }
    func snooze() { change(resetAuxiliaries: true) { _ = $0.snooze(at: $1) } }

    func apply(_ settings: BreakSettings) {
        change(resetAuxiliaries: true) { $0.updateSettings(settings, at: $1) }
        save(settings: session.settings, key: "settings.v1")
        statusMessage = "Einstellungen gespeichert."
    }

    func showReminder() { onAttention?() }
    func hideReminder() { onDismissReminder?() }
    func previewReminder() { onPreview?() }
    func hideAdvisory() { onDismissAdvisory?() }
    func refresh() { change { $0.refresh(at: $1) } }

    func playSound() {
        NSSound(named: NSSound.Name("Glass"))?.play()
    }

    func learningSeconds(on day: Date, at now: Date = .now) -> TimeInterval {
        guard let anchor = learningAnchor else { return ledger.total(on: day) }
        var liveLedger = ledger
        liveLedger.record(from: anchor, to: recordingEnd(from: anchor, at: now))
        return liveLedger.total(on: day)
    }

    func stop() {
        settleLearning(at: nowProvider())
        learningAnchor = nil
        timer?.invalidate()
        timer = nil
        persistLearning()
        for observer in observers { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
        for observer in distributedObservers { DistributedNotificationCenter.default().removeObserver(observer) }
        for observer in systemObservers { NotificationCenter.default.removeObserver(observer) }
        observers.removeAll()
        distributedObservers.removeAll()
        systemObservers.removeAll()
    }

    func refreshLoginStatus() {
        let status = SMAppService.mainApp.status
        loginEnabled = status == .enabled
        loginNeedsApproval = status == .requiresApproval
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            statusMessage = nil
        } catch {
            statusMessage = "Autostart konnte nicht geändert werden: \(error.localizedDescription)"
        }
        refreshLoginStatus()
    }

    func openLoginSettings() { SMAppService.openSystemSettingsLoginItems() }

    func exportStatistics() {
        let now = nowProvider()
        let previous = phase
        let previousKind = session.breakKind
        settleLearning(at: now)
        session.refresh(at: now)
        finishChange(from: previous, kind: previousKind, at: now)
        persistLearning(at: now)
        let panel = NSSavePanel()
        panel.title = "Lernstatistik exportieren"
        panel.nameFieldStringValue = "Atempause-Lernzeit.csv"
        panel.allowedContentTypes = [.commaSeparatedText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let lines = ledger.totals.keys.sorted().map { key in
            let seconds = ledger.totals[key] ?? 0
            return "\(key);\(Int(seconds));\(String(format: "%.2f", locale: Locale(identifier: "de_DE"), seconds / 3600))"
        }
        do {
            try ("\u{FEFF}Datum;Lernzeit_Sekunden;Lernzeit_Stunden\n" + lines.joined(separator: "\n") + "\n")
                .write(to: url, atomically: true, encoding: .utf8)
        } catch {
            let alert = NSAlert()
            alert.messageText = "Export konnte nicht gespeichert werden"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    private func change(resetAuxiliaries: Bool = false, _ update: (inout BreakSession, Date) -> Void) {
        let now = nowProvider()
        let previous = phase
        let previousKind = session.breakKind
        settleLearning(at: now)
        update(&session, now)
        finishChange(from: previous, kind: previousKind, at: now, resetAuxiliaries: resetAuxiliaries)
    }

    private func finishChange(from previous: BreakPhase, kind previousKind: BreakKind, at now: Date,
                              resetAuxiliaries: Bool = false) {
        let changedPhase = phase != previous || session.breakKind != previousKind
        if resetAuxiliaries || !session.isLearning {
            reminders.reset(at: now)
            monitoringStartedAt = nil
            onDismissAdvisory?()
        }
        if session.isLearning && monitoringStartedAt == nil {
            monitoringStartedAt = now
            reminders.reset(at: now)
        }
        if phase != .suspended { isIdleSuspended = false }
        learningAnchor = session.isLearning && unavailableReasons.isEmpty ? now : nil
        persistLearning(at: now, force: changedPhase || resetAuxiliaries)
        if changedPhase {
            switch phase {
            case .breakDue, .readyToReturn:
                if unavailableReasons.isEmpty {
                    if settings.soundEnabled && schedulingEnabled { playSound() }
                    onAttention?()
                }
            case .working, .suspended, .outsideSchedule:
                onDismissReminder?()
            case .resting: break
            }
        }
        if phase != .working || settings.examMode {
            onDismissAdvisory?()
        } else if unavailableReasons.isEmpty,
                  let advisory = reminders.evaluate(session: session, at: now) {
            onAdvisory?(advisory)
        }
        scheduleNextEvent(at: now)
    }

    /// Input-free reading gets a tolerance interval. Only time after its end is excluded.
    /// Apply this before every commit, including quit, export and system sleep.
    private func settleLearning(at now: Date) {
        if canCheckIdle, settings.idleDetectionEnabled, !settings.examMode,
           session.isLearning, let start = monitoringStartedAt,
           let idleSeconds = idleSecondsProvider(),
           let cutoff = InactivityPolicy.suspensionDate(at: now, idleSeconds: idleSeconds,
               monitoringStartedAt: start, threshold: settings.idleDuration,
               earliestUncommittedAt: learningAnchor) {
            commitLearning(at: cutoff)
            session.suspend(at: cutoff)
            isIdleSuspended = phase == .suspended
            monitoringStartedAt = nil
            reminders.reset(at: now)
            onDismissReminder?()
            onDismissAdvisory?()
        } else {
            commitLearning(at: now)
        }
    }

    /// A due reminder still counts as learning until explicit break start.
    /// Late wakeups must never count time beyond the active schedule edge.
    private func recordingEnd(from start: Date, at now: Date) -> Date {
        var end = now
        if settings.scheduleEnabled, let boundary = settings.nextBoundary(after: start) {
            end = min(end, boundary)
        }
        return max(start, end)
    }

    private func commitLearning(at now: Date) {
        guard let anchor = learningAnchor else { return }
        ledger.record(from: anchor, to: recordingEnd(from: anchor, at: now))
        learningAnchor = nil
    }

    private func persistLearning(at date: Date? = nil, force: Bool = true) {
        let date = date ?? nowProvider()
        guard force || (lastLearningSave.map({ date.timeIntervalSince($0) >= 60 }) ?? true) else { return }
        save(settings: ledger, key: "learning.v1")
        lastLearningSave = date
    }

    private func save<T: Encodable>(settings value: T, key: String) {
        guard schedulingEnabled else { return }
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }

    private func scheduleNextEvent(at now: Date) {
        timer?.invalidate()
        timer = nil
        guard schedulingEnabled, unavailableReasons.isEmpty else { return }
        var next = session.nextWakeDate(after: now)
        // Checkpoint once per minute while working, so a crash loses at most a minute.
        if session.isLearning {
            let checkpoint = (lastLearningSave ?? now).addingTimeInterval(60)
            next = min(next ?? .distantFuture, checkpoint)
            if settings.idleDetectionEnabled && !settings.examMode, let start = monitoringStartedAt {
                let check = idleSecondsProvider().flatMap {
                    InactivityPolicy.nextCheckDate(at: now, idleSeconds: $0,
                        monitoringStartedAt: start, threshold: settings.idleDuration)
                } ?? now.addingTimeInterval(15)
                next = min(next ?? .distantFuture, check)
            }
        }
        if let advisoryDate = reminders.nextWakeDate(session: session, after: now) {
            next = min(next ?? .distantFuture, advisoryDate)
        }
        guard let next else { return }
        let scheduled = Timer(fire: max(next, now.addingTimeInterval(0.1)), interval: 0, repeats: false) {
            [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        scheduled.tolerance = 0.5
        RunLoop.main.add(scheduled, forMode: .common)
        timer = scheduled
    }

    private func becameUnavailable(_ reason: String) {
        guard unavailableReasons.insert(reason).inserted else { return }
        if unavailableReasons.count == 1 {
            let now = nowProvider()
            settleLearning(at: now)
            session.systemWillSleep(at: now)
            monitoringStartedAt = nil
            reminders.reset(at: now)
            persistLearning()
            timer?.invalidate()
            timer = nil
            onDismissReminder?()
            onDismissAdvisory?()
        }
    }

    private func becameAvailable(_ reason: String) {
        guard unavailableReasons.remove(reason) != nil, unavailableReasons.isEmpty else { return }
        let now = nowProvider()
        let previous = phase
        let previousKind = session.breakKind
        session.systemDidWake(at: now)
        finishChange(from: previous, kind: previousKind, at: now)
        if previous == phase && previousKind == session.breakKind && (phase == .breakDue || phase == .readyToReturn) { onAttention?() }
    }

    private func observeWorkspace() {
        for name in [NSNotification.Name.NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            systemObservers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.change { $0.refresh(at: $1) } }
            })
        }
        let center = NSWorkspace.shared.notificationCenter
        let pairs: [(Notification.Name, String, Bool)] = [
            (NSWorkspace.willSleepNotification, "system", false),
            (NSWorkspace.didWakeNotification, "system", true),
            (NSWorkspace.screensDidSleepNotification, "display", false),
            (NSWorkspace.screensDidWakeNotification, "display", true),
            (NSWorkspace.sessionDidResignActiveNotification, "session", false),
            (NSWorkspace.sessionDidBecomeActiveNotification, "session", true)
        ]
        for (name, reason, available) in pairs {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    if available { self?.becameAvailable(reason) }
                    else { self?.becameUnavailable(reason) }
                }
            })
        }
        // Lock notifications complement documented workspace/display sleep events.
        // No input monitoring or Accessibility permission is requested.
        for (name, available) in [("com.apple.screenIsLocked", false), ("com.apple.screenIsUnlocked", true)] {
            distributedObservers.append(DistributedNotificationCenter.default().addObserver(
                forName: Notification.Name(name), object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    if available { self?.becameAvailable("lock") }
                    else { self?.becameUnavailable("lock") }
                }
            })
        }
    }

    /// Isolated sample data for offscreen visual checks, never user statistics.
    static func preview(phase: BreakPhase = .working, lunch: Bool = false, lunchPlan: Bool = false,
                        examMode: Bool = false, eyeBreaks: Bool = false, idle: Bool = false,
                        freshSession: Bool = false) -> BreakController {
        let defaults = UserDefaults(suiteName: "de.eric.atempause.preview")!
        let model = BreakController(defaults: defaults, schedulingEnabled: false)
        let now = Date()
        for (offset, minutes) in [0: 85, -1: 140, -2: 65, -3: 180, -4: 110, -5: 45, -6: 155] {
            let day = Calendar.current.date(byAdding: .day, value: offset, to: now)!
            let start = Calendar.current.startOfDay(for: day).addingTimeInterval(9 * 3600)
            model.ledger.record(from: start, to: start.addingTimeInterval(Double(minutes * 60)))
        }
        var settings = BreakSettings(lunchEnabled: lunchPlan)
        settings.examMode = examMode
        settings.eyeBreaksEnabled = eyeBreaks
        if lunch {
            settings.lunchEnabled = true
            let parts = Calendar.current.dateComponents([.hour, .minute], from: now)
            settings.lunchStartMinutes = (parts.hour ?? 12) * 60 + (parts.minute ?? 0)
        }
        model.session = BreakSession(settings: settings, now: freshSession ? now : now.addingTimeInterval(-1100))
        model.isSessionEnded = phase == .suspended && !idle
        switch phase {
        case .working: break
        case .breakDue:
            model.session = BreakSession(settings: settings, now: now.addingTimeInterval(-settings.workDuration - 1))
            model.session.refresh(at: now)
        case .resting:
            if lunch { model.session.startLunchBreak(at: now.addingTimeInterval(-64)) }
            else { model.session.startBreak(at: now.addingTimeInterval(-64)) }
        case .readyToReturn:
            let duration = lunch ? TimeInterval(settings.lunchDurationMinutes * 60) : settings.breakDuration
            if lunch { model.session.startLunchBreak(at: now.addingTimeInterval(-duration - 1)) }
            else { model.session.startBreak(at: now.addingTimeInterval(-duration - 1)) }
            model.session.refresh(at: now)
        case .suspended:
            model.session = BreakSession(settings: settings, now: idle ? now.addingTimeInterval(-300) : now)
            model.session.suspend(at: now)
            model.isIdleSuspended = idle
        case .outsideSchedule:
            model.session = BreakSession(settings: BreakSettings(scheduleEnabled: true, weekdays: []), now: now)
        }
        return model
    }

    static func previewWithEarlierLunch() -> BreakController {
        let model = preview(freshSession: true)
        let now = Date()
        let lunch = now.addingTimeInterval(50 * 60)
        let components = Calendar.current.dateComponents([.hour, .minute], from: lunch)
        var settings = model.settings
        settings.lunchEnabled = true
        settings.lunchStartMinutes = (components.hour ?? 12) * 60 + (components.minute ?? 30)
        model.session = BreakSession(settings: settings, now: now)
        return model
    }
}

import AppKit
import BreakTimerCore
import SwiftUI

@main
struct AtempauseApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            MenuPanelView(controller: delegate.controller)
        } label: {
            MenuBarStatusLabel(controller: delegate.controller)
        }
        .menuBarExtraStyle(.window)

        Settings { SettingsView(controller: delegate.controller) }

        Window("Lernstatistik", id: "statistics") {
            StatisticsView(controller: delegate.controller)
        }
        .defaultSize(width: 720, height: 720)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) { }
            CommandMenu("Lernzeit") {
                Button("Lernen starten") { delegate.controller.startLearning() }
                    .disabled(delegate.controller.phase != .suspended)
                Button("Lernen anhalten") { delegate.controller.pauseLearning() }
                    .disabled(delegate.controller.phase != .working && delegate.controller.phase != .breakDue)
                Button("Pause starten") { delegate.controller.startBreak() }
                    .disabled(delegate.controller.phase != .working && delegate.controller.phase != .breakDue)
                Button("Ich bin zurück") { delegate.controller.checkIn() }
                    .disabled(delegate.controller.phase != .readyToReturn)
                Divider()
                Button("Session beenden") { delegate.controller.endSession() }
                    .disabled(delegate.controller.isSessionEnded)
            }
        }
    }

}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let controller: BreakController = {
        let arguments = ProcessInfo.processInfo.arguments
        let defaults: UserDefaults
        if arguments.contains("--ui-test") {
            // Interactive checks use their own disposable archive, never the user's data.
            let suite = "de.eric.atempause.ui-test"
            defaults = UserDefaults(suiteName: suite)!
            defaults.removePersistentDomain(forName: suite)
            let settings = BreakSettings(breakMinutes: 1)
            defaults.set(try? JSONEncoder().encode(settings), forKey: "settings.v1")
        } else {
            defaults = .standard
        }
        return BreakController(defaults: defaults, schedulingEnabled: !arguments.contains("--render-preview"))
    }()
    private var panel: NSPanel?
    private var advisoryPanel: NSPanel?
    private var advisoryTimer: Timer?
    private var duplicateLaunch = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "--render-preview"),
           ProcessInfo.processInfo.arguments.indices.contains(index + 1) {
            PreviewRenderer.render(to: ProcessInfo.processInfo.arguments[index + 1])
            NSApp.terminate(nil)
            return
        }
        // A second launch must not create a second timer or compete for local statistics.
        let duplicates = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "de.eric.atempause")
            .filter { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
        if !duplicates.isEmpty { duplicateLaunch = true; NSApp.terminate(nil); return }
        controller.onAttention = { [weak self] in self?.presentReminder() }
        controller.onDismissReminder = { [weak self] in
            self?.panel?.orderOut(nil)
            self?.panel?.contentView = nil
        }
        controller.onPreview = { [weak self] in self?.presentReminder(isPreview: true) }
        controller.onAdvisory = { [weak self] in self?.presentAdvisory($0) }
        controller.onDismissAdvisory = { [weak self] in self?.dismissAdvisory() }
        if controller.shouldShowWelcome() {
            present(WelcomeView(controller: controller), title: "Willkommen bei Atempause", activate: true)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        dismissAdvisory()
        if !duplicateLaunch { controller.stop() }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func windowWillClose(_ notification: Notification) { panel?.contentView = nil }

    private func presentReminder(isPreview: Bool = false) {
        dismissAdvisory()
        present(ReminderView(controller: controller, isPreview: isPreview), title: "Atempause")
    }

    private func presentAdvisory(_ advisory: SessionAdvisory) {
        dismissAdvisory()
        guard controller.phase == .working, !controller.settings.examMode,
              !controller.session.isSystemSleeping else { return }
        let window = ReminderPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                   backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.hidesOnDeactivate = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.animationBehavior = .none
        let hostingView = NSHostingView(rootView: AdvisoryView(advisory: advisory) { [weak self] in
            self?.dismissAdvisory()
        })
        window.contentView = hostingView
        window.setContentSize(hostingView.fittingSize)
        let pointer = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main {
            let visible = screen.visibleFrame
            window.setFrameOrigin(NSPoint(x: visible.maxX - window.frame.width - 16,
                                          y: visible.maxY - window.frame.height - 16))
        }
        advisoryPanel = window
        window.orderFrontRegardless()
        let duration: TimeInterval
        switch advisory {
        case .prewarning: duration = 8
        case let .eyeBreak(seconds): duration = TimeInterval(seconds)
        }
        let timer = Timer(fire: Date().addingTimeInterval(duration), interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.dismissAdvisory() }
        }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        advisoryTimer = timer
    }

    private func dismissAdvisory() {
        advisoryTimer?.invalidate()
        advisoryTimer = nil
        advisoryPanel?.orderOut(nil)
        advisoryPanel?.contentView = nil
        advisoryPanel?.close()
        advisoryPanel = nil
    }

    private func present<Content: View>(_ content: Content, title: String, activate: Bool = false) {
        if panel == nil {
            let window = ReminderPanel(contentRect: .zero,
                                       styleMask: [.titled, .closable, .fullSizeContentView, .nonactivatingPanel],
                                       backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isMovableByWindowBackground = true
            window.level = .floating
            window.hidesOnDeactivate = false
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            window.animationBehavior = .none
            panel = window
        }
        guard let panel else { return }
        let hostingView = NSHostingView(rootView: content.padding(.top, 16))
        panel.contentView = hostingView
        panel.setContentSize(hostingView.fittingSize)
        panel.title = title
        let pointer = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main {
            let visible = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: visible.midX - panel.frame.width / 2, y: visible.midY - panel.frame.height / 2))
        }
        if activate { NSApp.activate() }
        panel.orderFrontRegardless()
        // Automatic reminders remain nonactivating: Return in another app never starts a break.
    }
}

final class ReminderPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

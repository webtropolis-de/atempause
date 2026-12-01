import AppKit
import SwiftUI

enum AppTheme {
    static let accent = Color(nsColor: NSColor(name: "AtempauseAccent") { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.52, green: 0.76, blue: 0.64, alpha: 1)
            : NSColor(srgbRed: 0.18, green: 0.39, blue: 0.30, alpha: 1)
    })
    static let surface = Color(nsColor: .controlBackgroundColor)
    static let background = Color(nsColor: .windowBackgroundColor)
}

enum DurationText {
    static func minutes(_ count: Int) -> String { count == 1 ? "1 Minute" : "\(count) Minuten" }

    static func timeOfDay(_ minutes: Int) -> String { String(format: "%02d:%02d", minutes / 60, minutes % 60) }

    static func hoursAndMinutes(_ seconds: TimeInterval) -> String {
        let minutes = max(0, Int(seconds / 60))
        return minutes < 60 ? "\(minutes) Min." : "\(minutes / 60) Std. \(minutes % 60) Min."
    }

    static func clock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(ceil(seconds)))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

struct BrandMark: View {
    var size: CGFloat = 36

    var body: some View {
        Image(systemName: "leaf")
            .font(.system(size: size * 0.5, weight: .medium))
            .foregroundStyle(AppTheme.accent)
            .frame(width: size, height: size)
            .background(AppTheme.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: size * 0.3))
            .accessibilityHidden(true)
    }
}

/// A clock belongs to the visible view, never to the global app model.
struct VisibleClock<Content: View>: View {
    @State private var visible = false
    let ticking: Bool
    var interval: TimeInterval = 1
    @ViewBuilder var content: (Date) -> Content

    var body: some View {
        Group {
            if visible && ticking {
                TimelineView(.periodic(from: .now, by: interval)) { context in content(context.date) }
            } else {
                content(Date())
            }
        }
        .background(WindowVisibilityProbe { isVisible in
            if visible != isVisible { visible = isVisible }
        }.frame(width: 0, height: 0))
        .onDisappear { visible = false }
    }
}

/// AppKit panels may stay mounted in SwiftUI after being ordered out. Observe
/// actual window visibility so hidden countdowns do not keep waking the CPU.
private struct WindowVisibilityProbe: NSViewRepresentable {
    let onChange: (Bool) -> Void

    func makeNSView(context: Context) -> ProbeView { ProbeView(onChange: onChange) }
    func updateNSView(_ view: ProbeView, context: Context) { view.onChange = onChange }

    final class ProbeView: NSView {
        var onChange: (Bool) -> Void
        private var observer: NSObjectProtocol?

        init(onChange: @escaping (Bool) -> Void) {
            self.onChange = onChange
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let observer { NotificationCenter.default.removeObserver(observer) }
            observer = nil
            if let window {
                observer = NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification,
                                                                  object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.reportVisibility() }
                }
            }
            reportVisibility()
        }

        private func reportVisibility() {
            let visible = window?.occlusionState.contains(.visible) == true
            DispatchQueue.main.async { [weak self] in self?.onChange(visible) }
        }

        deinit {
            if let observer { NotificationCenter.default.removeObserver(observer) }
        }
    }
}

struct LearningSummary: View {
    let seconds: TimeInterval

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "book.closed")
                .font(.title3)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Heute gelernt").font(.callout).foregroundStyle(.secondary)
                Text(DurationText.hoursAndMinutes(seconds))
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                    .monospacedDigit()
            }
            Spacer()
        }
        .padding(15)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}

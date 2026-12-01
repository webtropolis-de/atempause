import BreakTimerCore
import SwiftUI

struct ReminderView: View {
    let controller: BreakController
    var isPreview = false
    @State private var sessionDraft = SessionDraft(settings: BreakSettings())

    private var resting: Bool { !isPreview && controller.phase == .resting }
    private var ready: Bool { !isPreview && controller.phase == .readyToReturn }
    private var lunch: Bool { !isPreview && controller.session.breakKind == .lunch }
    private var breakName: String { lunch ? "Mittagspause" : "Pause" }

    var body: some View {
        VStack(spacing: 23) {
            HStack {
                Label(isPreview ? "Vorschau" : "Atempause", systemImage: "leaf")
                    .font(.callout.weight(.medium)).foregroundStyle(.secondary)
                Spacer()
                if resting { Text("Lernzeit pausiert").font(.callout).foregroundStyle(.secondary) }
            }

            ZStack {
                Circle().stroke(AppTheme.accent.opacity(0.13), lineWidth: 3)
                if resting {
                    VisibleClock(ticking: true) { now in
                        Circle()
                            .trim(from: 0, to: controller.session.progress(at: now))
                            .stroke(AppTheme.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                }
                Image(systemName: ready ? "checkmark" : lunch ? "fork.knife" : "cup.and.saucer")
                    .font(.system(size: 43, weight: .light))
                    .foregroundStyle(AppTheme.accent)
            }
            .frame(width: 116, height: 116)
            .accessibilityHidden(true)

            VStack(spacing: 12) {
                Text(ready ? "\(breakName) beendet" : resting ? "\(breakName) läuft" : "\(breakName) fällig")
                    .font(.system(size: 29, weight: .semibold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(ready ? "Mit „Ich bin zurück“ startet die Lernzeit wieder." : resting ? "Die Lernzeiterfassung ist angehalten." : "Die Lernzeit läuft bis zum Pausenstart weiter.")
                    .font(.body).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if resting {
                VisibleClock(ticking: true) { now in
                    Text(DurationText.clock(controller.session.remaining(at: now)))
                        .font(.system(size: 36, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .accessibilityLabel("Verbleibende Pausenzeit \(DurationText.clock(controller.session.remaining(at: now)))")
                }
            } else if !ready {
                Text("Pausendauer: \(DurationText.minutes(lunch ? controller.settings.lunchDurationMinutes : controller.settings.breakMinutes))")
                    .font(.callout.weight(.medium)).foregroundStyle(.secondary)
            }

            if ready { SessionSelectionView(draft: $sessionDraft) }

            VStack(spacing: 12) {
                if isPreview {
                    Button("Vorschau schließen") { controller.hideReminder() }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                } else if ready {
                    Button("Ich bin zurück", systemImage: "checkmark") {
                        controller.checkIn(settings: sessionDraft.applying(to: controller.settings))
                    }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                } else if resting {
                    Button("Fenster ausblenden", systemImage: "arrow.up.right") { controller.hideReminder() }
                        .buttonStyle(.bordered).controlSize(.large)
                } else {
                    Button("Pause starten", systemImage: "leaf") { controller.startBreak() }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                    Button("Noch \(DurationText.minutes(controller.settings.snoozeMinutes))") { controller.snooze() }
                        .buttonStyle(.plain).font(.callout)
                }
                if !isPreview {
                    Button("Session beenden", systemImage: "stop.fill") { controller.endSession() }
                        .buttonStyle(.plain).font(.callout)
                }
            }
            .frame(minHeight: 68)
        }
        .padding(32)
        .frame(width: 520)
        .background(AppTheme.background)
        .tint(AppTheme.accent)
        .onAppear { sessionDraft = SessionDraft(settings: controller.settings) }
    }
}

struct WelcomeView: View {
    let controller: BreakController
    @State private var sessionDraft = SessionDraft(settings: BreakSettings())

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            BrandMark(size: 52)
            Text("Atempause")
                .font(.system(size: 30, weight: .semibold, design: .rounded))
            Text("Pausenerinnerung und Lernzeiterfassung in der Menüleiste.")
                .font(.body).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            SessionSelectionView(draft: $sessionDraft)
            Text("Pausenstart und Rückkehr werden bestätigt. Die Lernzeit wird anhand des Timers erfasst.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Schließen") { controller.hideReminder() }.buttonStyle(.bordered)
                Spacer()
                Button("Session starten", systemImage: "play.fill") {
                    controller.startSession(sessionDraft.applying(to: controller.settings))
                }
                    .buttonStyle(.borderedProminent).controlSize(.large)
            }
        }
        .padding(32).frame(width: 490)
        .background(AppTheme.background).tint(AppTheme.accent)
        .onAppear { sessionDraft = SessionDraft(settings: controller.settings) }
    }
}

import AppKit
import BreakTimerCore
import SwiftUI

struct MenuPanelView: View {
    let controller: BreakController
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow
    @State private var sessionDraft = SessionDraft(settings: BreakSettings())
    @State private var showSessionEditor = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 10) {
                BrandMark()
                Text("Atempause").font(.headline)
                Spacer()
                Button {
                    NSApp.activate()
                    openSettings()
                } label: { Image(systemName: "gearshape").frame(width: 28, height: 28) }
                .buttonStyle(.plain)
                .help("Einstellungen öffnen (⌘,)")
                .accessibilityLabel("Einstellungen öffnen")
                .keyboardShortcut(",")
            }

            VisibleClock(ticking: controller.session.isLearning || controller.phase == .resting) { now in
                VStack(alignment: .leading, spacing: 16) {
                    status(at: now)
                    LearningSummary(seconds: controller.learningSeconds(on: now, at: now))
                }
            }

            if showsSessionSelection {
                SessionSelectionView(draft: $sessionDraft)
            }

            if !controller.isSessionEnded && controller.settings.examMode {
                Label("Prüfungsmodus", systemImage: "pencil.and.list.clipboard")
                    .font(.caption).foregroundStyle(.secondary)
            } else if !controller.isSessionEnded && controller.settings.lunchEnabled {
                Label("Mittagspause: \(DurationText.timeOfDay(controller.settings.lunchStartMinutes)) · \(DurationText.minutes(controller.settings.lunchDurationMinutes))", systemImage: "calendar.badge.clock")
                    .font(.caption).foregroundStyle(.secondary)
            }

            actions

            Divider()
            HStack {
                Button {
                    NSApp.activate()
                    openWindow(id: "statistics")
                } label: { Label("Statistik", systemImage: "chart.bar.xaxis") }
                .buttonStyle(.plain)
                .help("Lernzeit nach Tag, Woche und Monat ansehen")
                Spacer()
                Button("App beenden") { NSApp.terminate(nil) }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .keyboardShortcut("q")
            }
            .font(.callout)
        }
        .padding(22)
        .frame(width: 370)
        .background(AppTheme.background)
        .tint(AppTheme.accent)
        .onAppear {
            sessionDraft = SessionDraft(settings: controller.settings)
            showSessionEditor = false
        }
        .onChange(of: controller.isSessionEnded) {
            showSessionEditor = false
            sessionDraft = SessionDraft(settings: controller.settings)
        }
    }

    private var canResume: Bool {
        controller.phase == .suspended && !controller.isSessionEnded && controller.session.progress() > 0
    }

    private var showsSessionSelection: Bool {
        controller.phase == .readyToReturn ||
        (controller.phase == .suspended && (!canResume || showSessionEditor)) ||
        (controller.phase == .working && showSessionEditor)
    }

    private var selectedSettings: BreakSettings { sessionDraft.applying(to: controller.settings) }

    @ViewBuilder
    private func status(at now: Date) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(statusTitle)
                .font(controller.phase == .working || controller.phase == .resting ? .subheadline : .headline)
                .foregroundStyle(controller.phase == .working || controller.phase == .resting ? .secondary : .primary)
            if controller.phase == .working || controller.phase == .resting {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(DurationText.clock(controller.session.remaining(at: now)))
                        .font(.system(size: 43, weight: .medium, design: .rounded))
                        .monospacedDigit()
                    Text("Minuten").font(.callout).foregroundStyle(.secondary)
                }
                ProgressView(value: controller.session.progress(at: now))
                    .accessibilityLabel(controller.phase == .working ? "Arbeitsintervall" : "Pausenfortschritt")
                Text(controller.phase == .working ? "Reguläre Pause: \(DurationText.minutes(controller.settings.breakMinutes))." : "Die Lernzeiterfassung ist angehalten.")
                    .font(.callout).foregroundStyle(.secondary)
                if hasEarlierLunch(at: now) {
                    Text("Die geplante Mittagspause wird vor dem Sessionende fällig.")
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text(statusDetail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func hasEarlierLunch(at now: Date) -> Bool {
        guard controller.phase == .working,
              controller.session.nextBreakKind(after: now) == .lunch,
              let next = controller.session.nextBreakDate(after: now),
              let sessionEnd = controller.session.deadline else { return false }
        return next < sessionEnd
    }

    @ViewBuilder private var actions: some View {
        VStack(spacing: 10) {
            switch controller.phase {
            case .working:
                if showSessionEditor {
                    newSessionButton
                    Button("Abbrechen") { showSessionEditor = false }.buttonStyle(.plain).font(.callout)
                } else {
                    Button("Pause starten", systemImage: "cup.and.saucer") { controller.startBreak() }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                    HStack(spacing: 20) {
                        Button("Anhalten") { controller.pauseLearning() }
                        Button("Session wechseln …") { showSessionEditor = true }
                    }
                    .buttonStyle(.plain).font(.callout)
                    lunchButton
                }
            case .breakDue:
                Button("Pause starten", systemImage: "leaf") { controller.startBreak() }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                Button("Noch \(DurationText.minutes(controller.settings.snoozeMinutes))") { controller.snooze() }
                    .buttonStyle(.plain).font(.callout)
                Button("Lernen anhalten") { controller.pauseLearning() }
                    .buttonStyle(.plain).font(.callout)
                if controller.session.breakKind != .lunch { lunchButton }
            case .resting:
                Button("Pausenfenster anzeigen", systemImage: "macwindow") { controller.showReminder() }
                    .buttonStyle(.bordered).controlSize(.large)
            case .readyToReturn:
                Button("Ich bin zurück", systemImage: "checkmark") { controller.checkIn(settings: selectedSettings) }
                    .buttonStyle(.borderedProminent).controlSize(.large)
            case .suspended:
                if canResume && !showSessionEditor {
                    Button("Fortsetzen", systemImage: "play.fill") { controller.startLearning() }
                        .buttonStyle(.borderedProminent).controlSize(.large)
                    Button("Neue Session …") { showSessionEditor = true }.buttonStyle(.plain).font(.callout)
                } else {
                    newSessionButton
                    if canResume {
                        Button("Abbrechen") { showSessionEditor = false }.buttonStyle(.plain).font(.callout)
                    }
                }
            case .outsideSchedule:
                Button("Zeiten anpassen", systemImage: "clock") { NSApp.activate(); openSettings() }
                    .buttonStyle(.bordered).controlSize(.large)
                Button("Bis auf Weiteres anhalten") { controller.pauseLearning() }
                    .buttonStyle(.plain).font(.callout)
            }
            if !controller.isSessionEnded {
                Button("Session beenden", systemImage: "stop.fill") { controller.endSession() }
                    .buttonStyle(.bordered).controlSize(.regular)
                    .help("Lernzeit und alle Erinnerungen bis zum nächsten Start stoppen")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var newSessionButton: some View {
        Button("Session starten", systemImage: "play.fill") {
            controller.startSession(selectedSettings)
            showSessionEditor = false
        }
        .buttonStyle(.borderedProminent).controlSize(.large)
    }

    private var lunchButton: some View {
        Button("Mittagspause starten (\(DurationText.minutes(controller.settings.lunchDurationMinutes)))", systemImage: "fork.knife") {
            controller.startLunchBreak()
        }
        .buttonStyle(.plain).font(.callout)
    }

    private var statusTitle: String {
        switch controller.phase {
        case .working: "Session-Restzeit"
        case .resting: controller.session.breakKind == .lunch ? "Mittagspause läuft" : "Pause läuft"
        case .breakDue: controller.session.breakKind == .lunch ? "Mittagspause fällig" : "Pause fällig"
        case .readyToReturn: controller.session.breakKind == .lunch ? "Mittagspause beendet" : "Pause beendet"
        case .suspended:
            controller.isSessionEnded ? "Keine laufende Session" :
            controller.isIdleSuspended ? "Wegen Inaktivität angehalten" : "Lernzeit angehalten"
        case .outsideSchedule: "Außerhalb der Lernzeiten"
        }
    }

    private var statusDetail: String {
        switch controller.phase {
        case .breakDue: "Die Lernzeit läuft bis zum Pausenstart weiter."
        case .readyToReturn: "Die Lernzeit startet nach deiner Bestätigung."
        case .suspended: canResume ? "Restzeit: \(DurationText.clock(controller.session.remaining()))" : "Es wird keine Lernzeit erfasst."
        case .outsideSchedule:
            if let next = controller.settings.nextActiveDate(after: .now) {
                "Nächster Start: \(next.formatted(.dateTime.weekday(.wide).hour().minute().locale(Locale(identifier: "de_DE"))))."
            } else { "Wähle in den Einstellungen deine aktiven Wochentage." }
        default: ""
        }
    }
}

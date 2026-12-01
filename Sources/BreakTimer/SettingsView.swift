import BreakTimerCore
import SwiftUI

struct SettingsView: View {
    let controller: BreakController
    // Editing starts from a snapshot; unsaved changes stay local to this window.
    @State private var draft: BreakSettings

    init(controller: BreakController) {
        self.controller = controller
        _draft = State(initialValue: controller.settings)
    }

    private let weekdays: [(number: Int, label: String)] = [
        (2, "Mo"), (3, "Di"), (4, "Mi"), (5, "Do"), (6, "Fr"), (7, "Sa"), (1, "So")
    ]

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    Stepper(value: $draft.workMinutes, in: 5...180, step: 5) {
                        LabeledContent("Lernintervall", value: DurationText.minutes(draft.workMinutes))
                    }
                    Stepper(value: $draft.breakMinutes, in: 1...120) {
                        LabeledContent("Pausendauer", value: DurationText.minutes(draft.breakMinutes))
                    }
                    Stepper(value: $draft.snoozeMinutes, in: 1...15) {
                        LabeledContent("Aufschieben um", value: DurationText.minutes(draft.snoozeMinutes))
                    }
                } header: { Text("Intervalle") }
                footer: {
                    Text("Ein geändertes Lernintervall startet neu. Eine laufende Pause behält ihre Dauer.")
                }

                prewarningSettings
                idleSettings
                eyeBreakSettings

                Section {
                    Toggle("Täglich erinnern", isOn: $draft.lunchEnabled)
                    if draft.lunchEnabled {
                        DatePicker("Uhrzeit", selection: clockBinding(\.lunchStartMinutes), displayedComponents: .hourAndMinute)
                    }
                    Stepper(value: $draft.lunchDurationMinutes, in: 5...120, step: 5) {
                        LabeledContent("Dauer", value: DurationText.minutes(draft.lunchDurationMinutes))
                    }
                } header: { Text("Mittagspause") }
                footer: { Text("Erinnert nur während der Lernerfassung. Eine laufende Pause bleibt unverändert.") }

                Section {
                    Toggle("Nur zu bestimmten Zeiten erinnern und lernen", isOn: $draft.scheduleEnabled)
                    if draft.scheduleEnabled {
                        HStack {
                            DatePicker("Von", selection: clockBinding(\.scheduleStartMinutes), displayedComponents: .hourAndMinute)
                            DatePicker("Bis", selection: clockBinding(\.scheduleEndMinutes), displayedComponents: .hourAndMinute)
                        }
                        HStack(spacing: 6) {
                            Text("Tage").frame(width: 48, alignment: .leading)
                            ForEach(weekdays, id: \.number) { day in
                                Toggle(day.label, isOn: weekdayBinding(day.number))
                                    .toggleStyle(.button)
                                    .frame(maxWidth: .infinity)
                                    .accessibilityLabel(weekdayName(day.number))
                            }
                        }
                        if draft.weekdays.isEmpty {
                            Label("Wähle mindestens einen aktiven Tag.", systemImage: "exclamationmark.circle")
                                .foregroundStyle(.red).font(.callout)
                        }
                        if draft.scheduleEndMinutes <= draft.scheduleStartMinutes {
                            Text(draft.scheduleEndMinutes == draft.scheduleStartMinutes
                                 ? "Gleiche Uhrzeiten gelten als 24-Stunden-Fenster."
                                 : "Dieses Zeitfenster endet am folgenden Tag.")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                    }
                } header: { Text("Aktive Lernzeiten") }
                footer: { Text("Außerhalb des Zeitfensters stoppt die Lernzeiterfassung. Laufende Pausen bleiben erhalten.") }

                Section {
                    HStack {
                        Toggle("Ton bei Pausenerinnerung und Rückkehr", isOn: $draft.soundEnabled)
                        Button("Probehören") { controller.playSound() }
                    }
                    HStack {
                        Text("Pausenfenster")
                        Spacer()
                        Button("Vorschau") { controller.previewReminder() }
                    }
                    Toggle("Beim Anmelden öffnen", isOn: Binding(
                        get: { controller.loginEnabled },
                        set: { controller.setLaunchAtLogin($0) }
                    ))
                    if controller.loginNeedsApproval {
                        Button("Autostart in Systemeinstellungen erlauben …") { controller.openLoginSettings() }
                    }
                } header: { Text("Erinnerung und App-Start") }
                footer: { Text("Nach einem App-Neustart startest du die Lernzeit selbst. Ruhezustand und ausgeschalteter Bildschirm halten die Erfassung an.") }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)

            Divider()
            HStack(spacing: 16) {
                if let message = controller.statusMessage {
                    Text(message)
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button("Übernehmen") { controller.apply(draft) }
                    .buttonStyle(.borderedProminent)
                    .disabled(draft == controller.settings || (draft.scheduleEnabled && draft.weekdays.isEmpty))
                    .keyboardShortcut("s")
            }
            .padding(20)
        }
        .frame(width: 580, height: 650)
        .background(AppTheme.background)
        .tint(AppTheme.accent)
        .environment(\.locale, Locale(identifier: "de_DE"))
        .onAppear {
            draft = controller.settings
            controller.refreshLoginStatus()
        }
    }

    private var prewarningSettings: some View {
        Section {
            Toggle("Vorwarnung anzeigen", isOn: $draft.prewarningEnabled)
            if draft.prewarningEnabled {
                Stepper(value: $draft.prewarningMinutes, in: 1...5) {
                    LabeledContent("Vor der Pause", value: DurationText.minutes(draft.prewarningMinutes))
                }
            }
        } header: { Text("Vorwarnung") }
        footer: { Text("Kein Ton. Die Lernzeit läuft weiter.") }
    }

    private var idleSettings: some View {
        Section {
            Toggle("Automatisch anhalten", isOn: $draft.idleDetectionEnabled)
            if draft.idleDetectionEnabled {
                Stepper(value: $draft.idleMinutes, in: 1...30) {
                    LabeledContent("Ohne Eingabe für", value: DurationText.minutes(draft.idleMinutes))
                }
            }
        } header: { Text("Inaktivität") }
        footer: { Text("Erkennt Eingabepausen. Lesen oder Videos können als inaktiv gelten.") }
    }

    private var eyeBreakSettings: some View {
        Section {
            Toggle("Blickpausen anzeigen", isOn: $draft.eyeBreaksEnabled)
            if draft.eyeBreaksEnabled {
                Stepper(value: $draft.eyeBreakIntervalMinutes, in: 5...60, step: 5) {
                    LabeledContent("Intervall", value: DurationText.minutes(draft.eyeBreakIntervalMinutes))
                }
                Stepper(value: $draft.eyeBreakDurationSeconds, in: 10...60, step: 5) {
                    LabeledContent("Dauer", value: "\(draft.eyeBreakDurationSeconds) Sekunden")
                }
            }
        } header: { Text("Blickpausen") }
        footer: { Text("Session und Lernzeit laufen weiter. Im Prüfungsmodus ausgeschaltet.") }
    }

    private func clockBinding(_ key: WritableKeyPath<BreakSettings, Int>) -> Binding<Date> {
        Binding {
            let minutes = draft[keyPath: key]
            return Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
        } set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            draft[keyPath: key] = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
    }

    private func weekdayBinding(_ number: Int) -> Binding<Bool> {
        Binding { draft.weekdays.contains(number) } set: { selected in
            if selected { draft.weekdays.insert(number) }
            else { draft.weekdays.remove(number) }
        }
    }

    private func weekdayName(_ number: Int) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "de_DE")
        return calendar.weekdaySymbols[number - 1]
    }
}

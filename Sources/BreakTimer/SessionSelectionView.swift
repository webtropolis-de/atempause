import BreakTimerCore
import SwiftUI

@MainActor
struct SessionDraft: Equatable {
    var preset: SessionPreset?
    var workMinutes: Int
    var breakMinutes: Int
    var eyeBreaksEnabled: Bool
    var examMode: Bool

    init(settings: BreakSettings) {
        preset = SessionPreset.matching(settings)
        workMinutes = settings.workMinutes
        breakMinutes = settings.breakMinutes
        eyeBreaksEnabled = settings.eyeBreaksEnabled
        // A completed exam does not silently enable exam mode for the next session.
        examMode = false
    }

    func applying(to settings: BreakSettings) -> BreakSettings {
        var updated = settings
        updated.workMinutes = workMinutes
        updated.breakMinutes = breakMinutes
        updated.eyeBreaksEnabled = eyeBreaksEnabled
        updated.examMode = examMode
        return updated.normalized()
    }
}

@MainActor
struct SessionSelectionView: View {
    @Binding var draft: SessionDraft

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Session").font(.subheadline.weight(.semibold))
            Picker("Lernen / Pause", selection: presetSelection) {
                ForEach(SessionPreset.allCases) { preset in
                    Text(preset.title).tag(preset.rawValue)
                }
                Text("Eigene Zeiten").tag("custom")
            }
            .pickerStyle(.menu)

            if draft.preset == nil {
                Stepper(value: $draft.workMinutes, in: 5...180, step: 5) {
                    LabeledContent("Lernen", value: DurationText.minutes(draft.workMinutes))
                }
                Stepper(value: $draft.breakMinutes, in: 1...120) {
                    LabeledContent("Pause", value: DurationText.minutes(draft.breakMinutes))
                }
            }

            Toggle("Prüfungsmodus", isOn: $draft.examMode)
                .toggleStyle(.checkbox)
                .help("Vorwarnung, Blickpausen, Inaktivitätserkennung und geplante Mittagspause sind für diese Session ausgeschaltet.")
            Toggle("Blickpausen", isOn: Binding(
                get: { draft.eyeBreaksEnabled && !draft.examMode },
                set: { draft.eyeBreaksEnabled = $0 }
            ))
                .toggleStyle(.checkbox)
                .disabled(draft.examMode)
                .help("Kurze Hinweise während der Lernphase. Session und Lernzeit laufen weiter.")
            if draft.examMode {
                Text("Nur die Pause am Sessionende.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .font(.callout)
        .tint(AppTheme.accent)
    }

    private var presetSelection: Binding<String> {
        Binding {
            draft.preset?.rawValue ?? "custom"
        } set: { selection in
            let preset = SessionPreset(rawValue: selection)
            draft.preset = preset
            if let preset {
                draft.workMinutes = preset.workMinutes
                draft.breakMinutes = preset.breakMinutes
            }
        }
    }

}

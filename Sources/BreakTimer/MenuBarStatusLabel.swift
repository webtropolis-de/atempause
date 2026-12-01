import AppKit
import BreakTimerCore
import SwiftUI

@MainActor
struct MenuBarStatusLabel: View {
    let controller: BreakController

    var body: some View {
        MenuBarStatusContent(phase: controller.phase, isLunch: controller.session.breakKind == .lunch,
                             isIdleSuspended: controller.isIdleSuspended)
    }
}

/// Text and distinct symbols keep the state recognizable without relying on color.
@MainActor
struct MenuBarStatusContent: View {
    let phase: BreakPhase
    var isLunch = false
    var isIdleSuspended = false

    var body: some View {
        HStack(spacing: 5) {
            Image(nsImage: MenuStatusIcons.image(for: phase))
                .renderingMode(.original)
                .resizable()
                .scaledToFit()
                .frame(width: 15, height: 15)
                .accessibilityHidden(true)
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary)
                .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atempause: \(detail)")
        .help("Atempause: \(detail)")
    }

    private var title: String {
        switch phase {
        case .working: "Lernen"
        case .breakDue: isLunch ? "Mittag fällig" : "Pause fällig"
        case .resting: isLunch ? "Mittagspause" : "Pause"
        case .readyToReturn: "Einchecken"
        case .suspended: isIdleSuspended ? "Inaktiv" : "Stopp"
        case .outsideSchedule: "Aus"
        }
    }

    private var detail: String {
        switch phase {
        case .working: "Lernzeit läuft"
        case .breakDue: isLunch ? "Mittagspause fällig. Lernzeit läuft weiter" : "Pause fällig. Lernzeit läuft weiter"
        case .resting: isLunch ? "Mittagspause läuft. Lernzeiterfassung angehalten" : "Pause läuft. Lernzeiterfassung angehalten"
        case .readyToReturn: "Pause beendet. Rückkehr bestätigen"
        case .suspended: isIdleSuspended ? "Lernzeit wegen Inaktivität angehalten" : "Lernzeiterfassung angehalten"
        case .outsideSchedule: "Außerhalb der aktiven Lernzeiten"
        }
    }
}

@MainActor
private enum MenuStatusIcons {
    private static let working = make("book.fill", color: .systemGreen)
    private static let due = make("exclamationmark.circle", color: .systemOrange)
    private static let resting = make("cup.and.saucer.fill", color: .systemBlue)
    private static let returning = make("checkmark.circle", color: .systemBlue)
    private static let suspended = make("pause.circle", color: .secondaryLabelColor)
    private static let outside = make("clock", color: .secondaryLabelColor)

    static func image(for phase: BreakPhase) -> NSImage {
        switch phase {
        case .working: working
        case .breakDue: due
        case .resting: resting
        case .readyToReturn: returning
        case .suspended: suspended
        case .outsideSchedule: outside
        }
    }

    private static func make(_ name: String, color: NSColor) -> NSImage {
        let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil) ?? NSImage(size: NSSize(width: 15, height: 15))
        let configuration = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        let image = symbol.withSymbolConfiguration(configuration) ?? symbol
        image.isTemplate = false
        return image
    }
}

@MainActor
struct MenuStatusPreview: View {
    private let phases: [BreakPhase] = [.working, .breakDue, .resting, .readyToReturn, .suspended, .outsideSchedule]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(phases, id: \.rawValue) { phase in
                MenuBarStatusContent(phase: phase)
            }
            MenuBarStatusContent(phase: .resting, isLunch: true)
            MenuBarStatusContent(phase: .suspended, isIdleSuspended: true)
        }
        .padding(20)
        .background(AppTheme.background)
    }
}

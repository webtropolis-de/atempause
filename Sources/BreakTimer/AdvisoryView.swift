import BreakTimerCore
import SwiftUI

struct AdvisoryView: View {
    let advisory: SessionAdvisory
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(AppTheme.accent)
                .frame(width: 24, height: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.headline)
                Text(message)
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if case .eyeBreak = advisory {
                    Text("Session und Lernzeit laufen weiter.")
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onDismiss) {
                Image(systemName: "xmark").frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Hinweis schließen")
            .help("Hinweis schließen")
        }
        .padding(18)
        .frame(width: 340)
        .background(AppTheme.background)
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
        }
        .clipShape(.rect(cornerRadius: 12))
    }

    private var symbol: String {
        switch advisory {
        case .prewarning: "clock"
        case .eyeBreak: "eye"
        }
    }

    private var title: String {
        switch advisory {
        case let .prewarning(breakAt, kind):
            let minutes = max(1, Int(ceil(breakAt.timeIntervalSinceNow / 60)))
            let name = kind == .lunch ? "Mittagspause" : "Pause"
            return "\(name) in \(DurationText.minutes(minutes))"
        case .eyeBreak: return "Blickpause"
        }
    }

    private var message: String {
        switch advisory {
        case .prewarning: "Die Lernzeit läuft weiter."
        case let .eyeBreak(seconds): "\(seconds) Sekunden in die Ferne schauen."
        }
    }
}

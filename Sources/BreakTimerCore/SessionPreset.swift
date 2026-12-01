import Foundation

public enum SessionPreset: String, CaseIterable, Identifiable, Sendable {
    case short
    case standard
    case extended
    case lesson

    public var id: String { rawValue }
    public static var all: [SessionPreset] { allCases }

    public var workMinutes: Int {
        switch self {
        case .short: 30
        case .standard: 60
        case .extended, .lesson: 90
        }
    }

    public var breakMinutes: Int {
        switch self {
        case .short: 5
        case .standard: 10
        case .extended: 15
        case .lesson: 30
        }
    }

    public var title: String {
        self == .lesson ? "Unterricht · 90 / 30 Min." : "\(workMinutes) / \(breakMinutes) Min."
    }

    public func applying(to settings: BreakSettings) -> BreakSettings {
        var updated = settings
        updated.workMinutes = workMinutes
        updated.breakMinutes = breakMinutes
        return updated
    }

    public static func matching(_ settings: BreakSettings) -> SessionPreset? {
        allCases.first { $0.workMinutes == settings.workMinutes && $0.breakMinutes == settings.breakMinutes }
    }
}

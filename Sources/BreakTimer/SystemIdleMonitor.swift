import CoreGraphics
import Foundation

/// Reads only the elapsed time since any input in the current login session.
/// No event taps, event contents, or permission requests are installed here.
@MainActor
enum SystemIdleMonitor {
    static func secondsSinceLastInput() -> TimeInterval? {
        guard let anyInput = CGEventType(rawValue: UInt32.max) else { return nil }
        let seconds = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        return seconds.isFinite && seconds >= 0 ? seconds : nil
    }
}

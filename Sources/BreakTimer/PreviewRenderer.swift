import AppKit
import BreakTimerCore
import SwiftUI

@MainActor
enum PreviewRenderer {
    static func render(to directory: String) {
        do {
            try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
            for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", NSAppearance.Name.darkAqua)] {
                try snapshot(MenuPanelView(controller: .preview()),
                             size: NSSize(width: 370, height: 580),
                             appearance: appearance, path: "\(directory)/menu-\(name).png")
                try snapshot(MenuPanelView(controller: .previewWithEarlierLunch()),
                             size: NSSize(width: 370, height: 630),
                             appearance: appearance, path: "\(directory)/session-full-\(name).png")
                let ended = BreakController.preview()
                ended.endSession()
                try snapshot(MenuPanelView(controller: ended),
                             size: NSSize(width: 370, height: 530),
                             appearance: appearance, path: "\(directory)/session-ended-\(name).png")
                try snapshot(MenuPanelView(controller: .preview(phase: .suspended)),
                             size: NSSize(width: 370, height: 530),
                             appearance: appearance, path: "\(directory)/session-\(name).png")
                try snapshot(MenuPanelView(controller: .preview(phase: .suspended, idle: true)),
                             size: NSSize(width: 370, height: 570),
                             appearance: appearance, path: "\(directory)/idle-\(name).png")
                var exam = SessionDraft(settings: BreakSettings(workMinutes: 90, breakMinutes: 15, eyeBreaksEnabled: true))
                exam.examMode = true
                try snapshot(SessionSelectionView(draft: .constant(exam)).padding(22),
                             size: NSSize(width: 370, height: 240),
                             appearance: appearance, path: "\(directory)/exam-\(name).png")
                try snapshot(AdvisoryView(advisory: .prewarning(breakAt: Date().addingTimeInterval(55), kind: .regular), onDismiss: {}),
                             size: NSSize(width: 340, height: 130),
                             appearance: appearance, path: "\(directory)/prewarning-\(name).png")
                try snapshot(AdvisoryView(advisory: .eyeBreak(seconds: 20), onDismiss: {}),
                             size: NSSize(width: 340, height: 150),
                             appearance: appearance, path: "\(directory)/eye-break-\(name).png")
                try snapshot(MenuStatusPreview(), size: NSSize(width: 210, height: 340),
                             appearance: appearance, path: "\(directory)/menu-status-\(name).png")
                try snapshot(ReminderView(controller: .preview(phase: .breakDue)),
                             size: NSSize(width: 520, height: 540),
                             appearance: appearance, path: "\(directory)/reminder-\(name).png")
                try snapshot(ReminderView(controller: .preview(phase: .resting)),
                             size: NSSize(width: 520, height: 540),
                             appearance: appearance, path: "\(directory)/break-\(name).png")
                try snapshot(ReminderView(controller: .preview(phase: .readyToReturn)),
                             size: NSSize(width: 520, height: 720),
                             appearance: appearance, path: "\(directory)/checkin-\(name).png")
                try snapshot(ReminderView(controller: .preview(phase: .breakDue, lunch: true)),
                             size: NSSize(width: 520, height: 540),
                             appearance: appearance, path: "\(directory)/lunch-\(name).png")
                try snapshot(StatisticsView(controller: .preview()),
                             size: NSSize(width: 720, height: 760),
                             appearance: appearance, path: "\(directory)/statistics-\(name).png")
                try snapshot(SettingsView(controller: .preview(phase: .suspended, lunchPlan: true, eyeBreaks: true)),
                             size: NSSize(width: 580, height: 650),
                             appearance: appearance, path: "\(directory)/settings-\(name).png")
            }
            print("Vorschauen gespeichert: \(directory)")
        } catch {
            fputs("Vorschau fehlgeschlagen: \(error)\n", stderr)
        }
    }

    private static func snapshot<Content: View>(_ content: Content, size: NSSize,
                                               appearance: NSAppearance.Name, path: String) throws {
        let view = NSHostingView(rootView: content.frame(maxWidth: .infinity, maxHeight: .infinity).background(AppTheme.background))
        view.appearance = NSAppearance(named: appearance)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.appearance = view.appearance
        window.contentView = view
        view.frame = NSRect(origin: .zero, size: size)
        view.layoutSubtreeIfNeeded()
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            throw CocoaError(.fileWriteUnknown)
        }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        guard let data = bitmap.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try data.write(to: URL(fileURLWithPath: path))
        window.orderOut(nil)
    }
}

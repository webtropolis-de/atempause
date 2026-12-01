import AppKit
import ImageIO
import UniformTypeIdentifiers

guard CommandLine.arguments.count == 2 else { fatalError("Output .icns path required") }
let destination = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)

func drawIcon(side: Int) -> CGImage {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side,
                                  bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                  isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let side = CGFloat(side)
    NSColor(srgbRed: 0.16, green: 0.34, blue: 0.27, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: side * 0.07, y: side * 0.07, width: side * 0.86, height: side * 0.86),
                 xRadius: side * 0.20, yRadius: side * 0.20).fill()
    let config = NSImage.SymbolConfiguration(pointSize: side * 0.48, weight: .light)
    let symbol = NSImage(systemSymbolName: "leaf", accessibilityDescription: nil)!.withSymbolConfiguration(config)!
    let rect = NSRect(x: side * 0.25, y: side * 0.25, width: side * 0.5, height: side * 0.5)
    NSColor(srgbRed: 0.90, green: 0.96, blue: 0.91, alpha: 1).setFill()
    let tinted = NSImage(size: symbol.size)
    tinted.lockFocus()
    symbol.draw(at: .zero, from: .zero, operation: .sourceOver, fraction: 1)
    NSColor(srgbRed: 0.90, green: 0.96, blue: 0.91, alpha: 1).setFill()
    NSRect(origin: .zero, size: symbol.size).fill(using: .sourceAtop)
    tinted.unlockFocus()
    tinted.draw(in: rect)
    guard let image = bitmap.cgImage else { fatalError("Icon bitmap could not be rendered") }
    return image
}

// Image I/O packages standard and Retina representations directly. Explicit DPI
// distinguishes equally sized bitmaps such as 32pt @1x and 16pt @2x.
let data = NSMutableData()
guard let output = CGImageDestinationCreateWithData(data, UTType.icns.identifier as CFString, 10, nil) else {
    fatalError("ICNS image destination could not be created")
}
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let properties = [
            kCGImagePropertyDPIWidth: 72 * scale,
            kCGImagePropertyDPIHeight: 72 * scale
        ] as CFDictionary
        CGImageDestinationAddImage(output, drawIcon(side: size * scale), properties)
    }
}
guard CGImageDestinationFinalize(output) else { fatalError("ICNS image could not be finalized") }
try (data as Data).write(to: destination, options: .atomic)

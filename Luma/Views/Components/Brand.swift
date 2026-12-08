import AppKit
import LumaKit
import SwiftUI

/// Luma's brand basics: name, tagline and the menu bar version of the mark
/// (an open ring with a point of light in its opening, as in the app icon).
enum Brand {
    static let name = "Luma"
    static let tagline = "A calmer Mac starts here."

    /// The ring sweeps from just after the gap, clockwise, back to just before it.
    /// The gap is centred at 45° (upper right); angles in degrees, 0° = 3 o'clock, counter-clockwise.
    static let gapCenter: Double = 45
    static let gapWidth: Double = 62

    /// A template image of the mark for the menu bar (adapts to light and dark menu bars).
    @MainActor static let menuBarImage: NSImage = {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            let center = NSPoint(x: rect.midX, y: rect.midY)
            let radius: CGFloat = 6.4
            let ring = NSBezierPath()
            ring.appendArc(withCenter: center, radius: radius,
                           startAngle: gapCenter + gapWidth / 2, endAngle: gapCenter - gapWidth / 2 + 360)
            ring.lineWidth = 2.4
            ring.lineCapStyle = .round
            NSColor.black.setStroke()
            ring.stroke()
            let angle = gapCenter * .pi / 180
            let dot = NSPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
            NSBezierPath(ovalIn: NSRect(x: dot.x - 1.9, y: dot.y - 1.9, width: 3.8, height: 3.8)).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = name
        return image
    }()
}

/// Colours for status levels: calm, restrained, and never alarming without reason.
extension SystemStatus.Level {
    var color: Color {
        switch self {
        case .good: .green
        case .busy: .yellow
        case .strained: .orange
        case .unknown: .secondary
        }
    }

    var accessibilityName: String {
        switch self {
        case .good: "Good"
        case .busy: "Busy"
        case .strained: "Short on memory"
        case .unknown: "Unknown"
        }
    }
}

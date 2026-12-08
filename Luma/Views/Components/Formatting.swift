import AppKit
import LumaKit
import SwiftUI

enum Fmt {
    static func bytes(_ value: UInt64?) -> String {
        guard let value else { return "—" }
        return ByteCountFormatter.string(fromByteCount: Int64(clamping: value), countStyle: .memory)
    }

    static func signedBytes(_ value: Int64) -> String {
        let text = ByteCountFormatter.string(fromByteCount: abs(value), countStyle: .memory)
        return value >= 0 ? text : "−" + text
    }

    static func cpu(_ value: Double?) -> String {
        guard let value else { return "—" }
        return value < 0.05 ? "0%" : String(format: value < 10 ? "%.1f%%" : "%.0f%%", value)
    }

    static func gigabytes(_ value: UInt64) -> String {
        String(format: "%.1f", Double(value) / 1_073_741_824)
    }
}

extension MemoryPressure {
    var color: Color {
        switch self {
        case .normal: .green
        case .warning: .yellow
        case .critical: .red
        case .unknown: .secondary
        }
    }
}

extension BackgroundKind {
    /// One-line explanation that fits a list header; `detail` has the full text.
    var shortDetail: String {
        switch self {
        case .backgroundAgent: "Updaters, sync services and helpers with no interface."
        case .menuBarOrAgent: "May have a menu bar icon you use. macOS doesn't reveal which app owns each icon."
        }
    }

    /// Why the app is listed, in a few words.
    var reason: String {
        switch self {
        case .backgroundAgent: "Helper with no window"
        case .menuBarOrAgent: "May have a menu bar icon"
        }
    }

    var symbol: String {
        switch self {
        case .backgroundAgent: "gearshape.2"
        case .menuBarOrAgent: "menubar.rectangle"
        }
    }
}

/// Real app icons, looked up once per path.
@MainActor
final class IconCache {
    static let shared = IconCache()
    private let cache = NSCache<NSString, NSImage>()

    func icon(for path: String?) -> NSImage {
        let key = (path ?? "<generic>") as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let image: NSImage
        if let path {
            image = NSWorkspace.shared.icon(forFile: path)
        } else {
            image = NSWorkspace.shared.icon(for: .unixExecutable)
        }
        cache.setObject(image, forKey: key)
        return image
    }
}

struct AppIconView: View {
    let path: String?
    var size: CGFloat = 22

    var body: some View {
        Image(nsImage: IconCache.shared.icon(for: path))
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

enum FinderActions {
    @MainActor
    static func reveal(_ app: ApplicationInfo) {
        guard let path = app.displayPath else { return }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    @MainActor
    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

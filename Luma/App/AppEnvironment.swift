import AppKit
import Observation
import LumaKit
import SwiftUI

enum SidebarItem: String, CaseIterable, Identifiable, Hashable {
    case overview, background, protected, history

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: "Overview"
        case .background: "Background Apps"
        case .protected: "Protected Apps"
        case .history: "Activity"
        }
    }

    var symbol: String {
        switch self {
        case .overview: "circle.circle"
        case .background: "square.stack.3d.down.right"
        case .protected: "lock"
        case .history: "clock"
        }
    }

    var shortcut: Int {
        (Self.allCases.firstIndex(of: self) ?? 0) + 1
    }
}

@MainActor
@Observable
final class NavigationState {
    var selection: SidebarItem = .overview
}

/// Owns the single app model shared by the window, the menu bar extra and Settings.
@MainActor
@Observable
final class AppEnvironment {
    static let shared = AppEnvironment()
    static let mainWindowID = "main"

    let model: AppModel
    let navigation = NavigationState()

    private init() {
        let settings = AppSettings()
        model = AppModel(settings: settings, whitelist: WhitelistManager(), history: HistoryStore())
    }
}

/// Native alerts used outside the main window (Quick Review runs from the menu bar).
@MainActor
enum Alerts {
    static func confirmQuickPurge(_ apps: [ClassifiedApp], simulation: Bool) -> Bool {
        let alert = NSAlert()
        let count = apps.count
        let noun = count == 1 ? "app" : "apps"
        let total = apps.reduce(0) { $0 + ($1.memoryFootprint ?? 0) }
        alert.messageText = simulation ? "See what would happen if \(count) background \(noun) closed?"
                                       : "Close \(count) background \(noun)?"
        var lines = apps.prefix(12).map { "• \($0.name)  (\(Fmt.bytes($0.memoryFootprint)))" }
        if count > 12 { lines.append("…and \(count - 12) more") }
        let tail = simulation
            ? "What If is on: nothing will be closed. You'll get a report of what would happen."
            : "Each app is asked to quit normally, so it can save first. Nothing is force quit. Apps with a menu bar icon leave the menu bar until you open them again."
        alert.informativeText = lines.joined(separator: "\n") + "\n\nTogether they're using about \(Fmt.bytes(total)) right now (an estimate).\n\n" + tail
        alert.alertStyle = simulation ? .informational : .warning
        alert.addButton(withTitle: simulation ? "Show What Would Happen" : "Close \(count) \(noun.capitalized)")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertFirstButtonReturn
    }
}

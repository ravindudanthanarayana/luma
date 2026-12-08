import CoreGraphics
import Foundation

public protocol WindowProviding: Sendable {
    func snapshot() async -> WindowSnapshot
}

/// Finds which processes have a window on screen, using the public Core Graphics window list.
/// Only the owner PID, layer, size and on-screen flag are read: no window titles or contents,
/// so no Screen Recording or Accessibility permission is needed.
public struct WindowMonitor: WindowProviding {
    public init() {}

    public func snapshot() async -> WindowSnapshot { Self.read() }

    static func read() -> WindowSnapshot {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] else {
            return WindowSnapshot(visiblePIDs: [], isReliable: false)
        }
        var pids: Set<pid_t> = []
        for window in list {
            guard let pid = (window[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value else { continue }
            let alpha = (window[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1
            let layer = (window[kCGWindowLayer as String] as? NSNumber)?.intValue ?? 0
            guard alpha > 0.05, layer < Int(CGWindowLevelForKey(.screenSaverWindow)) else { continue }
            // Menu bar and status item layers: a menu bar icon is not a window the user is working in.
            if layer == Int(CGWindowLevelForKey(.mainMenuWindow)) || layer == Int(CGWindowLevelForKey(.statusWindow)) {
                continue
            }
            guard let boundsDict = window[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else { continue }
            // Ignore slivers and invisible helper windows; keep real panels, sidebars and windows.
            guard bounds.width >= 20, bounds.height >= 20, bounds.width * bounds.height >= 2_500 else { continue }
            pids.insert(pid)
        }
        return WindowSnapshot(visiblePIDs: pids, isReliable: true)
    }
}

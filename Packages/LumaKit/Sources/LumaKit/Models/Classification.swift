import Foundation

/// Why an app is never closed.
public enum ProtectionReason: Sendable, Hashable, Codable {
    case thisApp
    case whitelisted
    case visibleWindow
    case inDock
    case activeApp
    case macOS
    case systemManaged
    case security
    case hardware
    case productivity
    case developerTool
    case insideTerminal(String)
    case startedByProtectedApp(String)
    case partOfProtectedApp(String)
    case windowListUnavailable

    public var title: String {
        switch self {
        case .thisApp: "This app"
        case .whitelisted: "On your Always Protect list"
        case .visibleWindow: "Has a window on screen"
        case .inDock: "Open in the Dock"
        case .activeApp: "The app you're using"
        case .macOS: "Part of macOS"
        case .systemManaged: "Extension or service managed by macOS"
        case .security: "Security or password tool"
        case .hardware: "Audio, display, input or hardware utility"
        case .productivity: "System utility"
        case .developerTool: "Developer tool or terminal"
        case .insideTerminal(let name): "Running inside \(name)"
        case .startedByProtectedApp(let name): "Started by \(name)"
        case .partOfProtectedApp(let name): "Part of \(name)"
        case .windowListUnavailable: "Window visibility unknown"
        }
    }

    public var symbol: String {
        switch self {
        case .thisApp: "checkmark.seal"
        case .whitelisted: "star.fill"
        case .visibleWindow: "macwindow"
        case .inDock: "dock.rectangle"
        case .activeApp: "cursorarrow.rays"
        case .macOS: "apple.logo"
        case .systemManaged: "puzzlepiece.extension"
        case .security: "lock.shield"
        case .hardware: "hifispeaker.and.homepod"
        case .productivity: "wrench.and.screwdriver"
        case .developerTool: "terminal"
        case .insideTerminal: "apple.terminal"
        case .startedByProtectedApp, .partOfProtectedApp: "square.stack.3d.up"
        case .windowListUnavailable: "questionmark.diamond"
        }
    }

    /// Groups used to organise the Protected list.
    public var group: ProtectionGroup {
        switch self {
        case .thisApp, .whitelisted: .yours
        case .visibleWindow, .inDock, .activeApp, .startedByProtectedApp, .partOfProtectedApp,
             .insideTerminal, .windowListUnavailable: .inUse
        case .security, .hardware, .productivity, .developerTool: .essentialTools
        case .macOS, .systemManaged: .system
        }
    }
}

public enum ProtectionGroup: Int, Sendable, CaseIterable, Comparable {
    case inUse, yours, essentialTools, system

    public var title: String {
        switch self {
        case .inUse: "In Use"
        case .yours: "Always Protected"
        case .essentialTools: "Essential Tools"
        case .system: "macOS"
        }
    }

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// What kind of background app a candidate is.
public enum BackgroundKind: String, Sendable, Hashable, Codable {
    /// Background-only: macOS doesn't allow it to show any interface.
    case backgroundAgent
    /// No Dock icon and no window on screen. It may still have a menu bar icon.
    case menuBarOrAgent

    public var title: String {
        switch self {
        case .backgroundAgent: "Background agent"
        case .menuBarOrAgent: "Menu bar or agent app"
        }
    }

    public var detail: String {
        switch self {
        case .backgroundAgent:
            "Runs without any interface, for example an updater, sync service or helper."
        case .menuBarOrAgent:
            "Has no Dock icon and no window on screen. It may have a menu bar icon you use: macOS doesn't let apps see which menu bar icons belong to which app."
        }
    }
}

public enum AppStatus: Sendable, Hashable {
    case candidate(BackgroundKind)
    case protected([ProtectionReason])
}

/// One running app after the protection rules have been applied.
public struct ClassifiedApp: Sendable, Hashable, Identifiable {
    public var id: pid_t { info.pid }

    public let info: ApplicationInfo
    public let status: AppStatus
    /// Footprint of the app plus helper processes it started. `nil` when macOS doesn't share it.
    public let memoryFootprint: UInt64?
    public let helperProcessCount: Int
    /// CPU use since the previous scan, in percent of one core (like Activity Monitor). `nil` on the first scan.
    public let cpuPercent: Double?
    /// Whether the app is ticked in the Purge review by default.
    public let preselected: Bool

    public init(info: ApplicationInfo, status: AppStatus, memoryFootprint: UInt64? = nil,
                helperProcessCount: Int = 0, cpuPercent: Double? = nil, preselected: Bool = false) {
        self.info = info
        self.status = status
        self.memoryFootprint = memoryFootprint
        self.helperProcessCount = helperProcessCount
        self.cpuPercent = cpuPercent
        self.preselected = preselected
    }

    public var isCandidate: Bool {
        if case .candidate = status { return true }
        return false
    }

    public var backgroundKind: BackgroundKind? {
        if case .candidate(let kind) = status { return kind }
        return nil
    }

    public var protectionReasons: [ProtectionReason] {
        if case .protected(let reasons) = status { return reasons }
        return []
    }

    public var primaryReason: ProtectionReason? { protectionReasons.first }

    // Non-optional keys for table sorting.
    public var name: String { info.name }
    public var pidValue: Int { Int(info.pid) }
    public var memorySortKey: UInt64 { memoryFootprint ?? 0 }
    public var cpuSortKey: Double { cpuPercent ?? -1 }
    public var bundleIDSortKey: String { info.bundleID ?? "" }
}

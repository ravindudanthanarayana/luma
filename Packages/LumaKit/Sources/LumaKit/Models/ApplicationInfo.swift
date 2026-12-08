import Foundation

/// How an app presents itself to the user, mirroring `NSApplication.ActivationPolicy`.
public enum ActivationKind: String, Sendable, Codable, Hashable {
    /// Ordinary app: shown in the Dock and the app switcher.
    case regular
    /// No Dock icon, but may show windows and a menu bar icon (menu bar utilities, agents).
    case accessory
    /// Background-only: cannot show any user interface.
    case prohibited
}

/// A point-in-time, thread-safe copy of one `NSRunningApplication`.
public struct ApplicationInfo: Sendable, Hashable, Identifiable {
    public var id: pid_t { pid }

    public let pid: pid_t
    public let name: String
    public let bundleID: String?
    public let bundlePath: String?
    public let executablePath: String?
    public let activation: ActivationKind
    public let isActive: Bool
    public let isHidden: Bool
    public let launchDate: Date?

    public init(pid: pid_t, name: String, bundleID: String?, bundlePath: String?, executablePath: String?,
                activation: ActivationKind, isActive: Bool = false, isHidden: Bool = false, launchDate: Date? = nil) {
        self.pid = pid
        self.name = name
        self.bundleID = bundleID
        self.bundlePath = bundlePath
        self.executablePath = executablePath
        self.activation = activation
        self.isActive = isActive
        self.isHidden = isHidden
        self.launchDate = launchDate
    }

    /// The outermost `.app` bundle this app lives in. Helpers nested inside another app
    /// (for example `Google Chrome.app/.../Google Chrome Helper.app`) share the outer app's container.
    public var containerBundlePath: String? {
        guard let path = bundlePath else { return nil }
        var built = ""
        for component in path.split(separator: "/", omittingEmptySubsequences: true) {
            built += "/" + component
            if component.hasSuffix(".app") { return built }
        }
        return nil
    }

    /// App extensions and XPC services are started and stopped by macOS itself.
    public var isSystemManagedBundle: Bool {
        guard let path = bundlePath?.lowercased() else { return true }
        return path.hasSuffix(".appex") || path.hasSuffix(".xpc") || path.hasSuffix(".bundle")
            || path.hasSuffix(".framework")
    }

    /// The path used to look up the app's icon and to reveal it in Finder.
    public var displayPath: String? { bundlePath ?? executablePath }
}

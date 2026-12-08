import Foundation
import Observation

public enum AppearancePreference: String, CaseIterable, Sendable, Identifiable {
    case dark, light, system
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .system: "Match System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }
}

/// User preferences, stored in the app's standard preferences file.
@MainActor
@Observable
public final class AppSettings {
    @ObservationIgnored private let defaults: UserDefaults

    /// What If: scans and reports, but never closes anything.
    public var simulationMode: Bool { didSet { defaults.set(simulationMode, forKey: Keys.simulation) } }
    public var preselectMenuBarApps: Bool { didSet { defaults.set(preselectMenuBarApps, forKey: Keys.preselectMenuBar) } }
    /// Quick Purge shows a confirmation alert first. Turning this off is the user's standing consent.
    public var quickPurgeConfirms: Bool { didSet { defaults.set(quickPurgeConfirms, forKey: Keys.quickConfirm) } }
    /// Optional second, still graceful, request (SIGTERM) when an app ignores Quit. Off by default.
    public var allowSIGTERMFallback: Bool { didSet { defaults.set(allowSIGTERMFallback, forKey: Keys.sigterm) } }
    public var showMenuBarExtra: Bool { didSet { defaults.set(showMenuBarExtra, forKey: Keys.menuBar) } }
    public var notificationsEnabled: Bool { didSet { defaults.set(notificationsEnabled, forKey: Keys.notifications) } }
    public var showSystemProcesses: Bool { didSet { defaults.set(showSystemProcesses, forKey: Keys.showSystem) } }
    /// Seconds between automatic refreshes while the window is visible.
    public var refreshInterval: Double { didSet { defaults.set(refreshInterval, forKey: Keys.refresh) } }
    public var appearance: AppearancePreference { didSet { defaults.set(appearance.rawValue, forKey: Keys.appearance) } }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Keys.simulation: false,
            Keys.preselectMenuBar: true,
            Keys.quickConfirm: true,
            Keys.sigterm: false,
            Keys.menuBar: true,
            Keys.notifications: true,
            Keys.showSystem: false,
            Keys.refresh: 5.0,
            Keys.appearance: AppearancePreference.dark.rawValue,
        ])
        simulationMode = defaults.bool(forKey: Keys.simulation)
        preselectMenuBarApps = defaults.bool(forKey: Keys.preselectMenuBar)
        quickPurgeConfirms = defaults.bool(forKey: Keys.quickConfirm)
        allowSIGTERMFallback = defaults.bool(forKey: Keys.sigterm)
        showMenuBarExtra = defaults.bool(forKey: Keys.menuBar)
        notificationsEnabled = defaults.bool(forKey: Keys.notifications)
        showSystemProcesses = defaults.bool(forKey: Keys.showSystem)
        refreshInterval = max(1, defaults.double(forKey: Keys.refresh))
        appearance = AppearancePreference(rawValue: defaults.string(forKey: Keys.appearance) ?? "") ?? .dark
    }

    public var classificationOptions: ClassificationOptions {
        ClassificationOptions(preselectMenuBarApps: preselectMenuBarApps)
    }

    enum Keys {
        static let simulation = "simulationMode"
        static let preselectMenuBar = "preselectMenuBarApps"
        static let quickConfirm = "quickPurgeConfirms"
        static let sigterm = "allowSIGTERMFallback"
        static let menuBar = "showMenuBarExtra"
        static let notifications = "notificationsEnabled"
        static let showSystem = "showSystemProcesses"
        static let refresh = "refreshInterval"
        static let appearance = "appearance"
    }
}

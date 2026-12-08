import Foundation

/// The plain-language headline shown at the top of the Overview.
///
/// It is derived only from measured data: macOS's own memory-pressure level, the number of apps
/// that qualify for review, and whether window visibility could be read. It never claims the Mac
/// is fine when macOS reports pressure, and never claims background apps are the cause.
public struct SystemStatus: Sendable, Hashable {
    public enum Level: Sendable, Hashable {
        /// Memory pressure is normal.
        case good
        /// Memory is in demand (macOS reports elevated pressure).
        case busy
        /// macOS reports critical memory pressure.
        case strained
        /// Pressure couldn't be read, or Luma can't see windows; no judgement is made.
        case unknown
    }

    public let level: Level
    public let headline: String
    public let message: String

    public init(level: Level, headline: String, message: String) {
        self.level = level
        self.headline = headline
        self.message = message
    }

    public static func evaluate(_ scan: ScanResult) -> SystemStatus {
        evaluate(pressure: scan.memory.pressure, reviewCount: scan.candidates.count,
                 windowListReliable: scan.windowListReliable)
    }

    public static func evaluate(pressure: MemoryPressure, reviewCount: Int, windowListReliable: Bool) -> SystemStatus {
        guard windowListReliable else {
            return SystemStatus(level: .unknown,
                                headline: "Luma can't see which windows are open.",
                                message: "To be safe, nothing is offered for closing until window information is available again.")
        }

        let apps = reviewCount == 1 ? "One application is" : "\(reviewCount) applications are"
        let reviewHint = reviewCount == 0
            ? "Nothing needs your attention right now."
            : "\(apps) running in the background. Review them before closing anything."

        switch pressure {
        case .normal:
            return reviewCount == 0
                ? SystemStatus(level: .good, headline: "Everything looks good.", message: reviewHint)
                : SystemStatus(level: .good, headline: "Your Mac is doing just fine.", message: reviewHint)
        case .warning:
            return SystemStatus(level: .busy, headline: "Memory is in high demand.",
                                message: reviewCount == 0
                                    ? "macOS is managing it. The apps you have open are using most of it, and there's nothing in the background to review."
                                    : "macOS is managing it. " + reviewHint)
        case .critical:
            return SystemStatus(level: .strained, headline: "Your Mac is short on memory.",
                                message: reviewCount == 0
                                    ? "macOS reports critical memory pressure. Quitting apps you've finished with may help."
                                    : "macOS reports critical memory pressure. " + reviewHint)
        case .unknown:
            return SystemStatus(level: .unknown, headline: "Memory pressure isn't available right now.",
                                message: reviewCount == 0 ? "Nothing needs your attention right now." : reviewHint)
        }
    }
}

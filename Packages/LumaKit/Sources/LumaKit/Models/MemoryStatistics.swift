import Foundation

public enum MemoryPressure: String, Sendable, Codable, Hashable {
    case normal, warning, critical, unknown

    public var title: String {
        switch self {
        case .normal: "Normal"
        case .warning: "Elevated"
        case .critical: "Critical"
        case .unknown: "Unknown"
        }
    }
}

/// System-wide memory, using the same breakdown as Activity Monitor.
public struct MemoryStatistics: Sendable, Codable, Hashable {
    /// Installed RAM.
    public var total: UInt64
    /// Memory used by apps (anonymous, non-purgeable pages).
    public var appMemory: UInt64
    /// Memory the kernel has locked in place.
    public var wired: UInt64
    /// Memory held in compressed form.
    public var compressed: UInt64
    /// File cache and purgeable memory. macOS hands this back instantly when needed.
    public var cached: UInt64
    /// Pages that are completely unused.
    public var free: UInt64
    public var swapUsed: UInt64
    public var pressure: MemoryPressure

    public init(total: UInt64, appMemory: UInt64, wired: UInt64, compressed: UInt64, cached: UInt64,
                free: UInt64, swapUsed: UInt64 = 0, pressure: MemoryPressure = .normal) {
        self.total = total
        self.appMemory = appMemory
        self.wired = wired
        self.compressed = compressed
        self.cached = cached
        self.free = free
        self.swapUsed = swapUsed
        self.pressure = pressure
    }

    /// "Memory Used" in Activity Monitor: app + wired + compressed.
    public var used: UInt64 { min(total, appMemory + wired + compressed) }

    /// Memory available to start new work without pressure: everything that isn't used.
    /// Cached files count as available because macOS reclaims them on demand.
    public var available: UInt64 { total > used ? total - used : 0 }

    public var usedFraction: Double { total == 0 ? 0 : Double(used) / Double(total) }

    public static let empty = MemoryStatistics(total: 0, appMemory: 0, wired: 0, compressed: 0, cached: 0, free: 0,
                                               pressure: .unknown)
}

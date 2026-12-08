import AppKit
import Foundation

public protocol ApplicationProviding: Sendable {
    func runningApplications() async -> [ApplicationInfo]
}

/// Lists apps registered with Launch Services through `NSWorkspace`. Plain Unix daemons are not in
/// this list, so they can never become candidates.
public struct WorkspaceApplicationProvider: ApplicationProviding {
    private let cache = ApplicationInfoCache()

    public init() {}

    /// Runs off the main thread: `NSRunningApplication` is documented as thread-safe, and each property read
    /// is a Launch Services round trip, so doing this on the main thread would make the UI stutter.
    public func runningApplications() async -> [ApplicationInfo] {
        cache.snapshot(NSWorkspace.shared.runningApplications)
    }
}

/// Reading `bundleIdentifier`, `bundleURL`, `launchDate` and the like from `NSRunningApplication` costs
/// about 1 ms per app (each is a Launch Services lookup), yet they never change while a process runs.
/// They are cached per process, keyed by PID plus the kernel's start time so a reused PID is never confused
/// with the old process. Activation policy, active and hidden state are cheap and read on every scan.
final class ApplicationInfoCache: @unchecked Sendable {
    private let lock = NSLock()
    private struct Key: Hashable { let pid: pid_t; let start: UInt64 }
    private struct Static {
        let name: String
        let bundleID: String?
        let bundlePath: String?
        let executablePath: String?
        let launchDate: Date?
    }
    private var entries: [Key: Static] = [:]

    func snapshot(_ running: [NSRunningApplication]) -> [ApplicationInfo] {
        lock.lock()
        defer { lock.unlock() }
        var next: [Key: Static] = [:]
        let result = running.compactMap { app -> ApplicationInfo? in
            let pid = app.processIdentifier
            guard pid > 0, !app.isTerminated else { return nil }
            guard let start = Self.startTime(of: pid) else { return ApplicationInfo(reading: app) }
            let key = Key(pid: pid, start: start)
            let fixed = entries[key] ?? Self.readStatic(app)
            next[key] = fixed
            return ApplicationInfo(pid: pid, name: fixed.name, bundleID: fixed.bundleID, bundlePath: fixed.bundlePath,
                                   executablePath: fixed.executablePath, activation: ActivationKind(app.activationPolicy),
                                   isActive: app.isActive, isHidden: app.isHidden, launchDate: fixed.launchDate)
        }
        entries = next
        return result
    }

    private static func readStatic(_ app: NSRunningApplication) -> Static {
        let path = app.bundleURL?.path
        let exec = app.executableURL?.path
        return Static(name: app.localizedName ?? ApplicationInfo.fallbackName(path: path, exec: exec, pid: app.processIdentifier),
                      bundleID: app.bundleIdentifier, bundlePath: path, executablePath: exec, launchDate: app.launchDate)
    }

    static func startTime(of pid: pid_t) -> UInt64? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return info.pbi_start_tvsec &* 1_000_000 &+ info.pbi_start_tvusec
    }
}

extension ActivationKind {
    init(_ policy: NSApplication.ActivationPolicy) {
        switch policy {
        case .regular: self = .regular
        case .accessory: self = .accessory
        default: self = .prohibited
        }
    }
}

extension ApplicationInfo {
    @MainActor
    public init?(running app: NSRunningApplication) {
        self.init(reading: app)
    }

    /// Thread-safe: `NSRunningApplication` properties may be read from any thread.
    init?(reading app: NSRunningApplication) {
        guard !app.isTerminated, app.processIdentifier > 0 else { return nil }
        let activation = ActivationKind(app.activationPolicy)
        let path = app.bundleURL?.path
        let exec = app.executableURL?.path
        self.init(pid: app.processIdentifier,
                  name: app.localizedName ?? Self.fallbackName(path: path, exec: exec, pid: app.processIdentifier),
                  bundleID: app.bundleIdentifier,
                  bundlePath: path,
                  executablePath: exec,
                  activation: activation,
                  isActive: app.isActive,
                  isHidden: app.isHidden,
                  launchDate: app.launchDate)
    }
}

extension ApplicationInfo {
    static func fallbackName(path: String?, exec: String?, pid: pid_t) -> String {
        path.map { ($0 as NSString).lastPathComponent.replacingOccurrences(of: ".app", with: "") }
            ?? exec.map { ($0 as NSString).lastPathComponent } ?? "PID \(pid)"
    }
}

/// The result of one full scan.
public struct ScanResult: Sendable {
    public let date: Date
    public let memory: MemoryStatistics
    public let apps: [ClassifiedApp]
    public let windowListReliable: Bool

    public init(date: Date = Date(), memory: MemoryStatistics, apps: [ClassifiedApp], windowListReliable: Bool = true) {
        self.date = date
        self.memory = memory
        self.apps = apps
        self.windowListReliable = windowListReliable
    }

    public var candidates: [ClassifiedApp] {
        apps.filter(\.isCandidate).sorted { $0.memorySortKey > $1.memorySortKey }
    }

    public var protectedApps: [ClassifiedApp] { apps.filter { !$0.isCandidate } }

    /// Sum of the candidates' footprints. Shown as an estimate: macOS may keep, compress or reuse that memory.
    public var estimatedCandidateMemory: UInt64 {
        candidates.reduce(0) { $0 + ($1.memoryFootprint ?? 0) }
    }

    public static let empty = ScanResult(date: .distantPast, memory: .empty, apps: [])
}

/// Combines the system readers and the protection rules into one scan.
public struct ApplicationScanner: Sendable {
    public let applications: any ApplicationProviding
    public let windows: any WindowProviding
    public let processes: any ProcessProviding
    public let memory: any MemoryProviding
    public let cpu: CPUSampler

    public init(applications: any ApplicationProviding = WorkspaceApplicationProvider(),
                windows: any WindowProviding = WindowMonitor(),
                processes: any ProcessProviding = ProcessMonitor(),
                memory: any MemoryProviding = MemoryMonitor(),
                cpu: CPUSampler = CPUSampler()) {
        self.applications = applications
        self.windows = windows
        self.processes = processes
        self.memory = memory
        self.cpu = cpu
    }

    public func scan(using protection: ProtectionManager) async -> ScanResult {
        let apps = await applications.runningApplications()
        async let windowSnapshot = windows.snapshot()
        async let table = processes.processes()
        async let stats = memory.statistics()
        let (w, t, m) = await (windowSnapshot, table, stats)
        let cpuUsage = await cpu.sample(t)
        let classified = protection.classify(apps: apps, windows: w, processes: t, cpu: cpuUsage)
        return ScanResult(memory: m, apps: classified, windowListReliable: w.isReliable)
    }
}

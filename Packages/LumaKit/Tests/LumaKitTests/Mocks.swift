import Foundation
@testable import LumaKit

/// A fake Mac: apps, windows, processes and memory that tests can change between steps.
final class MockSystem: @unchecked Sendable {
    private let lock = NSLock()
    private var _apps: [ApplicationInfo] = []
    private var _windows = WindowSnapshot()
    private var _processes: [ProcessRecord] = []
    private var _memory = MemoryStatistics(total: 16 << 30, appMemory: 6 << 30, wired: 2 << 30,
                                           compressed: 1 << 30, cached: 4 << 30, free: 3 << 30)

    var apps: [ApplicationInfo] {
        get { lock.withLock { _apps } }
        set { lock.withLock { _apps = newValue } }
    }
    var windows: WindowSnapshot {
        get { lock.withLock { _windows } }
        set { lock.withLock { _windows = newValue } }
    }
    var processes: [ProcessRecord] {
        get { lock.withLock { _processes } }
        set { lock.withLock { _processes = newValue } }
    }
    var memory: MemoryStatistics {
        get { lock.withLock { _memory } }
        set { lock.withLock { _memory = newValue } }
    }

    /// Adds an app plus a matching process record.
    func add(_ app: ApplicationInfo, footprint: UInt64 = 100 << 20, parent: pid_t = 1, visible: Bool = false) {
        apps.append(app)
        processes.append(ProcessRecord(pid: app.pid, parentPID: parent, name: app.name, footprint: footprint))
        if visible { windows.visiblePIDs.insert(app.pid) }
    }

    func remove(pid: pid_t) {
        apps.removeAll { $0.pid == pid }
        processes.removeAll { $0.pid == pid }
        windows.visiblePIDs.remove(pid)
    }

    var scanner: ApplicationScanner {
        ApplicationScanner(applications: MockApps(system: self), windows: MockWindows(system: self),
                           processes: MockProcesses(system: self), memory: MockMemory(system: self))
    }
}

struct MockApps: ApplicationProviding {
    let system: MockSystem
    func runningApplications() async -> [ApplicationInfo] { system.apps }
}

struct MockWindows: WindowProviding {
    let system: MockSystem
    func snapshot() async -> WindowSnapshot { system.windows }
}

struct MockProcesses: ProcessProviding {
    let system: MockSystem
    func processes() async -> ProcessTable { ProcessTable(system.processes) }
}

struct MockMemory: MemoryProviding {
    let system: MockSystem
    func statistics() async -> MemoryStatistics { system.memory }
}

/// Records every quit request. Closing an app removes it from the mock system.
actor MockTerminator: ApplicationTerminating {
    let system: MockSystem
    var results: [pid_t: TerminationResult] = [:]
    private(set) var requests: [TerminationRequest] = []
    private(set) var fallbackFlags: [Bool] = []

    init(system: MockSystem) { self.system = system }

    func set(_ result: TerminationResult, for pid: pid_t) { results[pid] = result }

    func terminate(_ request: TerminationRequest, timeout: Duration, allowSIGTERMFallback: Bool) async -> TerminationResult {
        requests.append(request)
        fallbackFlags.append(allowSIGTERMFallback)
        let result = results[request.pid] ?? .closed
        if result == .closed { system.remove(pid: request.pid) }
        return result
    }
}

actor MockNotifier: Notifying {
    private(set) var posts: [(String, String)] = []
    func post(title: String, body: String) async { posts.append((title, body)) }
}

func app(_ pid: pid_t, _ name: String, id: String? = nil, path: String? = nil,
         activation: ActivationKind = .accessory, active: Bool = false) -> ApplicationInfo {
    let bundleID = id ?? "com.example.\(name.replacingOccurrences(of: " ", with: ""))"
    return ApplicationInfo(pid: pid, name: name, bundleID: bundleID,
                           bundlePath: path ?? "/Applications/\(name).app",
                           executablePath: (path ?? "/Applications/\(name).app") + "/Contents/MacOS/\(name)",
                           activation: activation, isActive: active, launchDate: Date(timeIntervalSince1970: 1000))
}

func temporaryDirectory() -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("LumaTests-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

@MainActor
func makeModel(system: MockSystem, terminator: MockTerminator, notifier: MockNotifier = MockNotifier(),
               directory: URL = temporaryDirectory()) -> AppModel {
    let defaults = UserDefaults(suiteName: "LumaTests-\(UUID().uuidString)")!
    return AppModel(settings: AppSettings(defaults: defaults),
                    whitelist: WhitelistManager(directory: directory),
                    history: HistoryStore(directory: directory),
                    scanner: system.scanner, terminator: terminator, notifier: notifier,
                    ownPID: 99_999, settleDelay: .zero, terminationTimeout: .milliseconds(200))
}

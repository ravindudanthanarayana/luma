import Foundation
import Observation
import os

private let refreshLog = Logger(subsystem: "local.luma.Luma", category: "refresh")

/// The review shown before anything is closed.
public struct PurgeReview: Sendable, Equatable {
    public enum Origin: Sendable, Equatable { case dashboard, quickPurge }

    public var candidates: [ClassifiedApp]
    public var selection: Set<pid_t>
    public var isSimulation: Bool
    public var origin: Origin

    public var selectedApps: [ClassifiedApp] { candidates.filter { selection.contains($0.id) } }
    public var selectedFootprint: UInt64 { selectedApps.reduce(0) { $0 + ($1.memoryFootprint ?? 0) } }
}

public enum PurgePhase: Sendable, Equatable {
    case idle
    case scanning
    case reviewing
    case executing(completed: Int, total: Int)
    case finished
}

/// App-wide state: the latest scan, automatic refresh, and the Purge / Quick Purge / Quit workflows.
///
/// Safety contract, enforced here and covered by tests:
/// * Nothing is closed without an explicit confirmation (`confirmPurge`, a `quickPurge` approval,
///   or `quit(_:)` called from a confirmation dialog). Quick Purge skips its alert only when the user
///   has turned confirmation off in Settings.
/// * Right before closing, every app is classified again; anything that became protected is skipped.
/// * In simulation mode (What If) the terminator is never called.
@MainActor
@Observable
public final class AppModel {
    public private(set) var scan: ScanResult = .empty
    /// True during any scan, including silent automatic refreshes. Not observed by views, so routine
    /// refreshes don't re-render controls.
    @ObservationIgnored public private(set) var isScanning = false
    /// True only while a scan the user asked for (Rescan) is running. Drives the spinner.
    public private(set) var isRescanning = false
    public private(set) var hasScanned = false
    public private(set) var phase: PurgePhase = .idle
    public var review: PurgeReview?
    public var report: ActivityRecord?
    /// pids currently being asked to quit from the lists.
    public private(set) var quitting: Set<pid_t> = []

    public let settings: AppSettings
    public let whitelist: WhitelistManager
    public let history: HistoryStore

    @ObservationIgnored private let scanner: ApplicationScanner
    @ObservationIgnored private let terminator: any ApplicationTerminating
    @ObservationIgnored private let notifier: any Notifying
    @ObservationIgnored private let settleDelay: Duration
    @ObservationIgnored private let terminationTimeout: Duration
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var activeViewers: Set<String> = []
    @ObservationIgnored public let ownPID: pid_t

    public init(settings: AppSettings, whitelist: WhitelistManager, history: HistoryStore,
                scanner: ApplicationScanner = ApplicationScanner(),
                terminator: any ApplicationTerminating = ApplicationTerminator(),
                notifier: any Notifying = NotificationManager(),
                ownPID: pid_t = ProcessInfo.processInfo.processIdentifier,
                settleDelay: Duration = .seconds(2),
                terminationTimeout: Duration = .seconds(5)) {
        self.settings = settings
        self.whitelist = whitelist
        self.history = history
        self.scanner = scanner
        self.terminator = terminator
        self.notifier = notifier
        self.ownPID = ownPID
        self.settleDelay = settleDelay
        self.terminationTimeout = terminationTimeout
    }

    // MARK: - Scanning

    public var protectionManager: ProtectionManager {
        ProtectionManager(whitelist: whitelist.entries, ownPID: ownPID, options: settings.classificationOptions)
    }

    @discardableResult
    public func refresh() async -> ScanResult {
        isScanning = true
        defer { isScanning = false }
        let result = await scanner.scan(using: protectionManager)
        scan = result
        hasScanned = true
        return result
    }

    /// A refresh the user asked for. It is recorded in Activity History.
    public func rescan() async {
        isRescanning = true
        defer { isRescanning = false }
        let result = await refresh()
        history.append(ActivityRecord(kind: .scan, candidateCount: result.candidates.count,
                                      protectedCount: result.protectedApps.count, apps: [],
                                      memoryBefore: result.memory, memoryAfter: nil))
    }

    /// Views call this when they appear or disappear. Refreshing only runs while something is visible.
    public func setViewer(_ id: String, visible: Bool) {
        refreshLog.debug("viewer \(id, privacy: .public) visible=\(visible)")
        guard visible != activeViewers.contains(id) else { return }
        if visible { activeViewers.insert(id) } else { activeViewers.remove(id) }
        if activeViewers.isEmpty {
            refreshTask?.cancel()
            refreshTask = nil
        } else if refreshTask == nil {
            refreshTask = Task { [weak self] in
                while !Task.isCancelled {
                    guard let self else { return }
                    refreshLog.debug("auto refresh tick")
                    if case .executing = self.phase {} else { await self.refresh() }
                    let interval = self.settings.refreshInterval
                    try? await Task.sleep(for: .seconds(interval))
                }
            }
        }
    }

    public var isAutoRefreshing: Bool { refreshTask != nil }

    // MARK: - Purge (dashboard)

    /// Scans and opens the review. Nothing is closed until `confirmPurge()`.
    public func beginPurge(origin: PurgeReview.Origin = .dashboard) async {
        guard phase == .idle || phase == .finished else { return }
        report = nil
        phase = .scanning
        let result = await refresh()
        let candidates = result.candidates
        review = PurgeReview(candidates: candidates,
                             selection: Set(candidates.filter(\.preselected).map(\.id)),
                             isSimulation: settings.simulationMode, origin: origin)
        phase = .reviewing
    }

    public func toggleSelection(_ pid: pid_t) {
        guard var current = review else { return }
        if current.selection.contains(pid) { current.selection.remove(pid) } else { current.selection.insert(pid) }
        review = current
    }

    public func setSelection(_ pids: Set<pid_t>) {
        guard var current = review else { return }
        current.selection = pids.intersection(Set(current.candidates.map(\.id)))
        review = current
    }

    public func cancelPurge() {
        review = nil
        phase = .idle
    }

    /// The user approved the review: close exactly the ticked apps (or simulate it).
    @discardableResult
    public func confirmPurge() async -> ActivityRecord? {
        guard phase == .reviewing, let current = review else { return nil }
        let kind: ActivityRecord.Kind = current.isSimulation ? .simulation
            : (current.origin == .quickPurge ? .quickPurge : .purge)
        let record = await execute(selected: current.selectedApps,
                                   skipped: current.candidates.filter { !current.selection.contains($0.id) },
                                   kind: kind, simulation: current.isSimulation)
        review = nil
        report = record
        phase = .finished
        return record
    }

    public func dismissReport() {
        report = nil
        if phase == .finished { phase = .idle }
    }

    // MARK: - Quick Purge (menu bar)

    /// Same rules as the dashboard. `approve` is shown the candidates and must return `true` to continue;
    /// it is skipped only when the user has turned off Quick Purge confirmation in Settings.
    @discardableResult
    public func quickPurge(approve: @MainActor ([ClassifiedApp], Bool) async -> Bool) async -> ActivityRecord? {
        guard phase == .idle || phase == .finished else { return nil }
        report = nil
        phase = .scanning
        let result = await refresh()
        let selected = result.candidates.filter(\.preselected)
        let skipped = result.candidates.filter { !$0.preselected }
        let simulation = settings.simulationMode

        guard !selected.isEmpty else {
            phase = .idle
            await notifyIfEnabled(title: "Nothing needs your attention",
                                  body: "Every running app is in use or protected right now.")
            return nil
        }
        if settings.quickPurgeConfirms || simulation {
            let approved = await approve(selected, simulation)
            guard approved else { phase = .idle; return nil }
        }
        let record = await execute(selected: selected, skipped: skipped,
                                   kind: simulation ? .simulation : .quickPurge, simulation: simulation)
        phase = .idle
        await notifyIfEnabled(title: record.title, body: Self.summary(of: record))
        return record
    }

    // MARK: - Quit one app

    /// Quits one app the user picked (after a confirmation dialog in the UI).
    @discardableResult
    public func quit(_ app: ClassifiedApp) async -> ActivityRecord {
        quitting.insert(app.id)
        defer { quitting.remove(app.id) }
        let record = await execute(selected: [app], skipped: [], kind: .singleQuit,
                                   simulation: settings.simulationMode, updatePhase: false)
        return record
    }

    // MARK: - Execution

    func execute(selected: [ClassifiedApp], skipped: [ClassifiedApp], kind: ActivityRecord.Kind,
                 simulation: Bool, updatePhase: Bool = true) async -> ActivityRecord {
        let total = selected.count
        if updatePhase { phase = .executing(completed: 0, total: total) }

        // Re-check every app right before acting on it.
        let fresh = await refresh()
        let memoryBefore = fresh.memory
        let current = Dictionary(fresh.apps.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

        var results: [ActivityAppResult] = skipped.map {
            ActivityAppResult(name: $0.name, bundleID: $0.info.bundleID, pid: $0.id,
                              memoryFootprint: $0.memoryFootprint, outcome: .skippedByUser)
        }
        var toClose: [ClassifiedApp] = []
        for app in selected {
            func result(_ outcome: ActivityAppResult.Outcome, _ message: String? = nil) -> ActivityAppResult {
                ActivityAppResult(name: app.name, bundleID: app.info.bundleID, pid: app.id,
                                  memoryFootprint: app.memoryFootprint, outcome: outcome, message: message)
            }
            guard let now = current[app.id], now.info.bundleID == app.info.bundleID,
                  now.info.launchDate == app.info.launchDate else {
                results.append(result(.alreadyGone, "Had already quit."))
                continue
            }
            guard now.isCandidate else {
                let why = now.primaryReason?.title ?? "Protected"
                results.append(result(.nowProtected, "Protected now: \(why)."))
                continue
            }
            if simulation {
                results.append(result(.wouldClose, "Would be asked to quit."))
            } else {
                toClose.append(now)
            }
        }

        if !toClose.isEmpty {
            let timeout = terminationTimeout
            let fallback = settings.allowSIGTERMFallback
            let terminator = self.terminator
            var completed = 0
            await withTaskGroup(of: (ClassifiedApp, TerminationResult).self) { group in
                for app in toClose {
                    group.addTask {
                        let outcome = await terminator.terminate(TerminationRequest(app.info), timeout: timeout,
                                                                 allowSIGTERMFallback: fallback)
                        return (app, outcome)
                    }
                }
                for await (app, outcome) in group {
                    completed += 1
                    if updatePhase { phase = .executing(completed: completed, total: total) }
                    let mapped: (ActivityAppResult.Outcome, String?) = switch outcome {
                    case .closed: (.closed, nil)
                    case .alreadyGone: (.alreadyGone, "Had already quit.")
                    case .refused(let why): (.failed, why)
                    case .blocked(let why): (.nowProtected, "Blocked by safety check: \(why).")
                    }
                    results.append(ActivityAppResult(name: app.name, bundleID: app.info.bundleID, pid: app.id,
                                                     memoryFootprint: app.memoryFootprint,
                                                     outcome: mapped.0, message: mapped.1))
                }
            }
        }

        var memoryAfter: MemoryStatistics?
        if !simulation, results.contains(where: { $0.outcome == .closed }) {
            try? await Task.sleep(for: settleDelay)
            memoryAfter = await refresh().memory
        } else {
            await refresh()
        }

        let order: [ActivityAppResult.Outcome] = [.closed, .wouldClose, .failed, .nowProtected, .alreadyGone, .skippedByUser]
        results.sort {
            let a = order.firstIndex(of: $0.outcome) ?? 0, b = order.firstIndex(of: $1.outcome) ?? 0
            return a == b ? $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending : a < b
        }
        let record = ActivityRecord(kind: simulation && kind != .singleQuit ? .simulation : kind,
                                    candidateCount: fresh.candidates.count,
                                    protectedCount: fresh.protectedApps.count, apps: results,
                                    memoryBefore: memoryBefore, memoryAfter: memoryAfter)
        history.append(record)
        return record
    }

    private func notifyIfEnabled(title: String, body: String) async {
        guard settings.notificationsEnabled else { return }
        await notifier.post(title: title, body: body)
    }

    public static func summary(of record: ActivityRecord) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .memory
        var parts: [String] = []
        if record.isSimulation {
            parts.append("Nothing was closed.")
            parts.append("\(record.wouldCloseCount) would be asked to quit (about \(formatter.string(fromByteCount: Int64(record.estimatedFootprint)))).")
        } else {
            parts.append("Closed \(record.closedCount).")
            if record.failedCount > 0 { parts.append("\(record.failedCount) couldn't be closed.") }
            if record.estimatedFootprint > 0 {
                parts.append("They were using about \(formatter.string(fromByteCount: Int64(record.estimatedFootprint))).")
            }
        }
        let protectedNow = record.apps(.nowProtected).count
        if protectedNow > 0 { parts.append("\(protectedNow) skipped because they became protected.") }
        return parts.joined(separator: " ")
    }
}

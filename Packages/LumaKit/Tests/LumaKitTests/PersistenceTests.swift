import AppKit
import Foundation
import Testing
@testable import LumaKit

@MainActor
@Suite("Whitelist, history and settings persistence")
struct PersistenceTests {
    @Test func whitelistPersistsAcrossLaunches() {
        let dir = temporaryDirectory()
        let first = WhitelistManager(directory: dir)
        #expect(first.add(app(1, "Sync", id: "com.example.sync")))
        #expect(first.add(app(2, "Notes Agent", id: "com.example.notes")))
        #expect(first.add(app(3, "sync", id: "COM.EXAMPLE.SYNC")) == false, "duplicates are ignored")

        let second = WhitelistManager(directory: dir)
        #expect(second.entries.map(\.bundleID) == ["com.example.notes", "com.example.sync"])
        #expect(second.contains(app(9, "Sync", id: "com.example.sync")))

        second.remove(second.entries[0])
        #expect(WhitelistManager(directory: dir).entries.map(\.name) == ["Sync"])
    }

    @Test func whitelistAddsAppsChosenInFinder() throws {
        let dir = temporaryDirectory()
        let bundle = dir.appendingPathComponent("Chosen.app/Contents", isDirectory: true)
        try FileManager.default.createDirectory(at: bundle, withIntermediateDirectories: true)
        let plist: [String: Any] = ["CFBundleIdentifier": "com.example.chosen", "CFBundleName": "Chosen Tool",
                                    "CFBundlePackageType": "APPL"]
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            .write(to: bundle.appendingPathComponent("Info.plist"))

        let manager = WhitelistManager(directory: dir)
        #expect(manager.add(appAt: dir.appendingPathComponent("Chosen.app")))
        #expect(manager.entries.first?.bundleID == "com.example.chosen")
        #expect(manager.entries.first?.name == "Chosen Tool")
    }

    @Test func corruptWhitelistFileIsNotOverwrittenOnLoad() throws {
        let dir = temporaryDirectory()
        let url = dir.appendingPathComponent("whitelist.json")
        try Data("not json".utf8).write(to: url)
        let manager = WhitelistManager(directory: dir)
        #expect(manager.entries.isEmpty)
        #expect(try String(contentsOf: url, encoding: .utf8) == "not json", "loading never rewrites the file")
    }

    @Test func historyKeepsNewestFirstAndCaps() {
        let dir = temporaryDirectory()
        let store = HistoryStore(store: JSONFileStore(directory: dir, fileName: "history.json"), limit: 3)
        for i in 0..<5 {
            store.append(ActivityRecord(date: Date(timeIntervalSince1970: Double(i)), kind: .scan, candidateCount: i,
                                        protectedCount: 0, apps: [], memoryBefore: nil, memoryAfter: nil))
        }
        #expect(store.records.map(\.candidateCount) == [4, 3, 2])
        let reloaded = HistoryStore(directory: dir)
        #expect(reloaded.records.map(\.candidateCount) == [4, 3, 2])
        reloaded.clear()
        #expect(HistoryStore(directory: dir).records.isEmpty)
    }

    @Test func historyRoundTripsMemoryAndOutcomes() {
        let dir = temporaryDirectory()
        let memory = MemoryStatistics(total: 100, appMemory: 40, wired: 10, compressed: 5, cached: 20, free: 25)
        let after = MemoryStatistics(total: 100, appMemory: 30, wired: 10, compressed: 5, cached: 20, free: 35)
        let record = ActivityRecord(date: Date(timeIntervalSince1970: 1_800_000_000.125), kind: .purge, candidateCount: 2, protectedCount: 5,
                                    apps: [ActivityAppResult(name: "A", bundleID: "a", pid: 3, memoryFootprint: 9,
                                                             outcome: .failed, message: "busy")],
                                    memoryBefore: memory, memoryAfter: after)
        HistoryStore(directory: dir).append(record)
        let loaded = HistoryStore(directory: dir).records.first
        #expect(loaded == record)
        #expect(loaded?.measuredUsedMemoryChange == 10)
    }

    @Test func settingsPersistAndHaveSafeDefaults() {
        let suite = "LumaTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let settings = AppSettings(defaults: defaults)
        #expect(settings.simulationMode == false)
        #expect(settings.quickPurgeConfirms == true)
        #expect(settings.allowSIGTERMFallback == false)
        #expect(settings.appearance == .dark)
        settings.simulationMode = true
        settings.refreshInterval = 10
        settings.appearance = .light
        let again = AppSettings(defaults: UserDefaults(suiteName: suite)!)
        #expect(again.simulationMode)
        #expect(again.refreshInterval == 10)
        #expect(again.appearance == .light)
    }
}

@Suite("Memory statistics")
struct MemoryStatisticsTests {
    @Test func usedAndAvailableFollowActivityMonitor() {
        let stats = MemoryStatistics(total: 16, appMemory: 6, wired: 2, compressed: 1, cached: 4, free: 3)
        #expect(stats.used == 9)
        #expect(stats.available == 7)
        #expect(abs(stats.usedFraction - 9.0 / 16.0) < 0.0001)
    }

    @Test func usedNeverExceedsTotal() {
        let stats = MemoryStatistics(total: 8, appMemory: 6, wired: 2, compressed: 3, cached: 0, free: 0)
        #expect(stats.used == 8)
        #expect(stats.available == 0)
        #expect(MemoryStatistics.empty.usedFraction == 0)
    }

    @Test func realMemoryReadingIsSane() async {
        let stats = await MemoryMonitor().statistics()
        #expect(stats.total == Foundation.ProcessInfo.processInfo.physicalMemory)
        #expect(stats.used > 0)
        #expect(stats.used <= stats.total)
        #expect(stats.appMemory > 0)
        #expect(stats.pressure != .unknown)
    }
}

@Suite("Real system readers (read-only)")
struct SystemReaderTests {
    @Test func processListContainsThisProcessWithFootprint() async {
        let table = await ProcessMonitor().processes()
        let me = table[Foundation.ProcessInfo.processInfo.processIdentifier]
        #expect(me != nil)
        #expect((me?.footprint ?? 0) > 0)
        #expect((me?.cpuTimeNanoseconds ?? 0) > 0)
        #expect(me?.parentPID ?? 0 > 0)
        #expect(table.records.count > 20)
    }

    @Test func cachedAppSnapshotsMatchFreshReads() async {
        let provider = WorkspaceApplicationProvider()
        let first = await provider.runningApplications()
        let second = await provider.runningApplications() // served from the per-process cache
        let fresh = await MainActor.run {
            Dictionary(NSWorkspace.shared.runningApplications.compactMap(ApplicationInfo.init(running:)).map { ($0.pid, $0) },
                       uniquingKeysWith: { a, _ in a })
        }
        #expect(!first.isEmpty)
        for app in second {
            guard let reference = fresh[app.pid] else { continue } // quit in between
            #expect(app.bundleID == reference.bundleID)
            #expect(app.bundlePath == reference.bundlePath)
            #expect(app.name == reference.name)
            #expect(app.activation == reference.activation)
        }
    }

    @Test func cpuSamplerComputesPercentages() async {
        let sampler = CPUSampler()
        let first = ProcessTable([ProcessRecord(pid: 5, parentPID: 1, name: "x", cpuTimeNanoseconds: 1_000_000_000)])
        let second = ProcessTable([ProcessRecord(pid: 5, parentPID: 1, name: "x", cpuTimeNanoseconds: 1_500_000_000)])
        #expect(await sampler.sample(first, now: 10_000_000_000).isEmpty)
        let usage = await sampler.sample(second, now: 11_000_000_000)
        #expect(usage[5] == 50)
    }

    @Test func windowListIsReadableWithoutPermissions() async {
        let snapshot = await WindowMonitor().snapshot()
        #expect(snapshot.isReliable)
    }

    @Test func realScanFindsAppsAndNeverMarksAppleAppsAsCandidates() async {
        let result = await ApplicationScanner().scan(using: ProtectionManager())
        #expect(!result.apps.isEmpty)
        #expect(result.memory.total > 0)
        for candidate in result.candidates {
            #expect(candidate.info.bundleID?.hasPrefix("com.apple.") != true, "\(candidate.name)")
            #expect(candidate.info.activation != .regular, "\(candidate.name)")
            #expect(!candidate.info.isSystemManagedBundle, "\(candidate.name)")
        }
        let finder = result.apps.first { $0.info.bundleID == "com.apple.finder" }
        #expect(finder?.isCandidate == false)
    }

    @Test func terminatorRefusesSystemTargetsBeforeSendingAnything() {
        let me = Foundation.ProcessInfo.processInfo.processIdentifier
        #expect(ApplicationTerminator.blockReason(for: TerminationRequest(pid: 1, bundleID: nil, launchDate: nil, name: "launchd")) != nil)
        #expect(ApplicationTerminator.blockReason(for: TerminationRequest(pid: me, bundleID: nil, launchDate: nil, name: "me")) != nil)
        #expect(ApplicationTerminator.blockReason(for: TerminationRequest(pid: 4242, bundleID: "com.apple.dock", launchDate: nil, name: "Dock")) != nil)
    }
}

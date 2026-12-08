import Foundation
import Testing
@testable import LumaKit

@MainActor
@Suite("Purge workflow, simulation and Quick Purge")
struct AppModelTests {
    func fixture() -> (MockSystem, MockTerminator) {
        let system = MockSystem()
        system.add(app(10, "Updater", activation: .prohibited), footprint: 200 << 20)
        system.add(app(11, "Weather Bar"), footprint: 50 << 20)
        system.add(app(12, "Browser", activation: .regular), visible: true)
        system.add(app(13, "Wi-Fi", id: "com.apple.wifi"))
        return (system, MockTerminator(system: system))
    }

    @Test func scanSeparatesCandidatesAndProtectedApps() async {
        let (system, terminator) = fixture()
        let model = makeModel(system: system, terminator: terminator)
        let result = await model.refresh()
        #expect(Set(result.candidates.map(\.id)) == [10, 11])
        #expect(Set(result.protectedApps.map(\.id)) == [12, 13])
        #expect(result.estimatedCandidateMemory == 250 << 20)
        #expect(result.candidates.first?.id == 10, "sorted by memory")
    }

    @Test func purgeGoesThroughReviewAndClosesNothingBeforeConfirmation() async {
        let (system, terminator) = fixture()
        let model = makeModel(system: system, terminator: terminator)
        #expect(model.phase == .idle)
        await model.beginPurge()
        #expect(model.phase == .reviewing)
        #expect(model.review?.selection == [10, 11])
        #expect(await terminator.requests.isEmpty)

        model.cancelPurge()
        #expect(model.phase == .idle)
        #expect(model.review == nil)
        #expect(await terminator.requests.isEmpty)
        #expect(model.history.records.isEmpty)
    }

    @Test func confirmClosesOnlyTickedAppsAndRecordsHistory() async {
        let (system, terminator) = fixture()
        let model = makeModel(system: system, terminator: terminator)
        await model.beginPurge()
        model.toggleSelection(11) // the user unticks the menu bar app
        let record = await model.confirmPurge()

        #expect(await terminator.requests.map(\.pid) == [10])
        #expect(model.phase == .finished)
        #expect(record?.kind == .purge)
        #expect(record?.apps(.closed).map(\.pid) == [10])
        #expect(record?.apps(.skippedByUser).map(\.pid) == [11])
        #expect(record?.memoryBefore != nil)
        #expect(record?.memoryAfter != nil)
        #expect(model.history.records.first?.id == record?.id)
        #expect(model.report?.id == record?.id)

        model.dismissReport()
        #expect(model.phase == .idle)
    }

    @Test func protectedAppsAreNeverSentToTheTerminator() async {
        let (system, terminator) = fixture()
        let model = makeModel(system: system, terminator: terminator)
        await model.beginPurge()
        model.setSelection([10, 11, 12, 13]) // try to sneak protected pids in
        #expect(model.review?.selection == [10, 11])
        await model.confirmPurge()
        let sent = Set(await terminator.requests.map(\.pid))
        #expect(sent.isDisjoint(with: [12, 13]))
    }

    @Test func simulationNeverCallsTheTerminator() async {
        let (system, terminator) = fixture()
        let model = makeModel(system: system, terminator: terminator)
        model.settings.simulationMode = true
        await model.beginPurge()
        #expect(model.review?.isSimulation == true)
        let record = await model.confirmPurge()
        #expect(await terminator.requests.isEmpty)
        #expect(record?.kind == .simulation)
        #expect(record?.wouldCloseCount == 2)
        #expect(record?.estimatedFootprint == 250 << 20)
        #expect(record?.memoryAfter == nil)
        #expect(system.apps.count == 4, "nothing was closed")

        // Quitting a single app in What If mode is simulated too.
        let candidate = model.scan.candidates[0]
        let single = await model.quit(candidate)
        #expect(single.apps.first?.outcome == .wouldClose)
        #expect(await terminator.requests.isEmpty)
    }

    @Test func appsThatBecomeProtectedAfterReviewAreSkipped() async {
        let (system, terminator) = fixture()
        let model = makeModel(system: system, terminator: terminator)
        await model.beginPurge()
        system.windows.visiblePIDs.insert(11) // the user opened its window meanwhile
        let record = await model.confirmPurge()
        #expect(await terminator.requests.map(\.pid) == [10])
        #expect(record?.apps(.nowProtected).map(\.pid) == [11])
    }

    @Test func appsThatQuitOrWereReplacedAreNotTargeted() async {
        let (system, terminator) = fixture()
        let model = makeModel(system: system, terminator: terminator)
        await model.beginPurge()
        // pid 10 quits; a different app reuses pid 11.
        system.remove(pid: 10)
        system.remove(pid: 11)
        system.add(app(11, "Something Else", id: "com.example.other"))
        let record = await model.confirmPurge()
        #expect(await terminator.requests.isEmpty)
        #expect(record?.apps(.alreadyGone).count == 2)
    }

    @Test func refusalsAreReportedWithoutEscalation() async {
        let (system, terminator) = fixture()
        await terminator.set(.refused("busy"), for: 10)
        let model = makeModel(system: system, terminator: terminator)
        await model.beginPurge()
        let record = await model.confirmPurge()
        #expect(record?.apps(.failed).map(\.pid) == [10])
        #expect(record?.apps(.closed).map(\.pid) == [11])
        let requests = await terminator.requests
        #expect(requests.filter { $0.pid == 10 }.count == 1, "asked once, never retried more aggressively")
        #expect(await terminator.fallbackFlags.allSatisfy { $0 == false }, "SIGTERM fallback is off by default")
    }

    @Test func quickPurgeRequiresApproval() async {
        let (system, terminator) = fixture()
        let notifier = MockNotifier()
        let model = makeModel(system: system, terminator: terminator, notifier: notifier)
        var shown: [pid_t] = []
        let declined = await model.quickPurge { apps, _ in shown = apps.map(\.id); return false }
        #expect(declined == nil)
        #expect(Set(shown) == [10, 11])
        #expect(await terminator.requests.isEmpty)
        #expect(model.phase == .idle)

        let approved = await model.quickPurge { _, _ in true }
        #expect(approved?.kind == .quickPurge)
        #expect(Set(await terminator.requests.map(\.pid)) == [10, 11])
        #expect(await notifier.posts.count == 1)
    }

    @Test func quickPurgeUsesStandingConsentOnlyWhenConfigured() async {
        let (system, terminator) = fixture()
        let model = makeModel(system: system, terminator: terminator)
        model.settings.quickPurgeConfirms = false
        var asked = false
        await model.quickPurge { _, _ in asked = true; return false }
        #expect(asked == false)
        #expect(Set(await terminator.requests.map(\.pid)) == [10, 11])
    }

    @Test func quickPurgeRespectsPreselectionRules() async {
        let (system, terminator) = fixture()
        let model = makeModel(system: system, terminator: terminator)
        model.settings.preselectMenuBarApps = false
        await model.quickPurge { _, _ in true }
        #expect(await terminator.requests.map(\.pid) == [10])
    }

    @Test func quickPurgeWithNothingToCloseNotifies() async {
        let system = MockSystem()
        system.add(app(12, "Browser", activation: .regular), visible: true)
        let terminator = MockTerminator(system: system)
        let notifier = MockNotifier()
        let model = makeModel(system: system, terminator: terminator, notifier: notifier)
        let record = await model.quickPurge { _, _ in true }
        #expect(record == nil)
        #expect(await notifier.posts.first?.0 == "Nothing needs your attention")
    }

    @Test func whitelistChangesTakeEffectOnNextScan() async {
        let (system, terminator) = fixture()
        let model = makeModel(system: system, terminator: terminator)
        let updater = await model.refresh().candidates.first { $0.id == 10 }!
        model.whitelist.add(updater.info)
        #expect(await model.refresh().candidates.map(\.id) == [11])
        model.whitelist.remove(matching: updater.info)
        #expect(Set(await model.refresh().candidates.map(\.id)) == [10, 11])
    }

    @Test func manualRescanIsRecorded() async {
        let (system, terminator) = fixture()
        let model = makeModel(system: system, terminator: terminator)
        await model.rescan()
        #expect(model.history.records.first?.kind == .scan)
        #expect(model.history.records.first?.candidateCount == 2)
    }

    @Test func autoRefreshRunsOnlyWhileSomethingIsVisible() async throws {
        let (system, terminator) = fixture()
        let model = makeModel(system: system, terminator: terminator)
        #expect(model.isAutoRefreshing == false)
        model.setViewer("window", visible: true)
        model.setViewer("menu", visible: true)
        #expect(model.isAutoRefreshing)
        model.setViewer("window", visible: false)
        #expect(model.isAutoRefreshing)
        model.setViewer("menu", visible: false)
        #expect(model.isAutoRefreshing == false)
    }

    @Test func summaryTextDistinguishesSimulation() {
        let sim = ActivityRecord(kind: .simulation, candidateCount: 1, protectedCount: 0,
                                 apps: [ActivityAppResult(name: "A", bundleID: nil, pid: 1, memoryFootprint: 1 << 20, outcome: .wouldClose)],
                                 memoryBefore: nil, memoryAfter: nil)
        #expect(AppModel.summary(of: sim).hasPrefix("Nothing was closed."))
        let real = ActivityRecord(kind: .purge, candidateCount: 1, protectedCount: 0,
                                  apps: [ActivityAppResult(name: "A", bundleID: nil, pid: 1, memoryFootprint: nil, outcome: .failed)],
                                  memoryBefore: nil, memoryAfter: nil)
        #expect(AppModel.summary(of: real).contains("1 couldn't be closed"))
    }
}

import Foundation
import Testing
@testable import LumaKit

@Suite("Classification and protection rules")
struct ProtectionManagerTests {
    let engine = ProtectionManager(ownPID: 500)

    func classify(_ apps: [ApplicationInfo], visible: Set<pid_t> = [], processes: [ProcessRecord]? = nil,
                  engine: ProtectionManager? = nil, reliable: Bool = true) -> [pid_t: ClassifiedApp] {
        let records = processes ?? apps.map { ProcessRecord(pid: $0.pid, parentPID: 1, name: $0.name, footprint: 10) }
        let result = (engine ?? self.engine).classify(apps: apps,
                                                      windows: WindowSnapshot(visiblePIDs: visible, isReliable: reliable),
                                                      processes: ProcessTable(records))
        return Dictionary(uniqueKeysWithValues: result.map { ($0.id, $0) })
    }

    @Test func backgroundOnlyAppIsPreselectedCandidate() {
        let r = classify([app(10, "Updater", activation: .prohibited)])
        #expect(r[10]?.backgroundKind == .backgroundAgent)
        #expect(r[10]?.preselected == true)
    }

    @Test func accessoryAppIsMenuBarCandidateAndPreselectionFollowsOption() {
        let apps = [app(10, "Weather Bar")]
        #expect(classify(apps)[10]?.backgroundKind == .menuBarOrAgent)
        #expect(classify(apps)[10]?.preselected == true)
        let cautious = ProtectionManager(ownPID: 500, options: ClassificationOptions(preselectMenuBarApps: false))
        #expect(classify(apps, engine: cautious)[10]?.preselected == false)
        #expect(classify(apps, engine: cautious)[10]?.isCandidate == true)
    }

    @Test func thisAppIsProtected() {
        #expect(classify([app(500, "Luma", activation: .accessory)])[500]?.protectionReasons.contains(.thisApp) == true)
    }

    @Test func dockAppsAreProtected() {
        #expect(classify([app(10, "Editor", activation: .regular)])[10]?.protectionReasons.contains(.inDock) == true)
    }

    @Test func appWithVisibleWindowIsProtected() {
        let r = classify([app(10, "Floating Notes")], visible: [10])
        #expect(r[10]?.protectionReasons.contains(.visibleWindow) == true)
    }

    @Test func activeAppIsProtected() {
        #expect(classify([app(10, "Spotlightish", active: true)])[10]?.protectionReasons.contains(.activeApp) == true)
    }

    @Test func appleAndSystemPathAppsAreProtected() {
        let r = classify([
            app(10, "Wi-Fi", id: "com.apple.wifi.WiFiAgent"),
            app(11, "daemonish", id: "org.example.d", path: "/System/Library/CoreServices/d.app"),
            ApplicationInfo(pid: 12, name: "sharingd", bundleID: nil, bundlePath: nil,
                            executablePath: "/usr/libexec/sharingd", activation: .prohibited),
        ])
        #expect(r[10]?.protectionReasons.contains(.macOS) == true)
        #expect(r[11]?.protectionReasons.contains(.macOS) == true)
        #expect(r[12]?.isCandidate == false)
    }

    @Test func extensionsXPCAndBundlelessProcessesAreProtected() {
        let r = classify([
            app(10, "Finder Sync", path: "/Applications/Sync.app/Contents/PlugIns/FinderSync.appex"),
            app(11, "Helper Service", path: "/Applications/X.app/Contents/XPCServices/Helper.xpc"),
            ApplicationInfo(pid: 12, name: "Web Content", bundleID: "org.example.web", bundlePath: nil,
                            executablePath: nil, activation: .accessory),
        ])
        #expect(r.values.allSatisfy { !$0.isCandidate })
        #expect(r[10]?.protectionReasons.contains(.systemManaged) == true)
    }

    @Test func essentialToolCategoriesAreProtected() {
        let r = classify([
            app(10, "1Password", id: "com.1password.1password"),
            app(11, "Karabiner-Elements", id: "org.pqrs.karabiner.agent"),
            app(12, "iTerm2", id: "com.googlecode.iterm2"),
            app(13, "SoundSource", id: "com.rogueamoeba.soundsource"),
            app(14, "Little Snitch Agent", id: "at.obdev.littlesnitch.agent"),
            app(15, "Docker", id: "com.docker.docker"),
            app(16, "Caffeine", id: "net.domzilla.caffeine"),
        ])
        #expect(r[10]?.protectionReasons.contains(.security) == true)
        #expect(r[11]?.protectionReasons.contains(.hardware) == true)
        #expect(r[12]?.protectionReasons.contains(.developerTool) == true)
        #expect(r[13]?.protectionReasons.contains(.hardware) == true)
        #expect(r[14]?.protectionReasons.contains(.security) == true)
        #expect(r[15]?.protectionReasons.contains(.developerTool) == true)
        #expect(r[16]?.protectionReasons.contains(.productivity) == true)
    }

    @Test func prefixRulesDoNotMatchUnrelatedVendors() {
        // "com.logi" must not match "com.logicool" style IDs by accident, but must match its children.
        let r = classify([app(10, "Logi Options", id: "com.logi.optionsplus"), app(11, "Logical", id: "com.logicalapps.app")])
        #expect(r[10]?.isCandidate == false)
        #expect(r[11]?.isCandidate == true)
    }

    @Test func whitelistByBundleIDPathAndName() {
        let engine = ProtectionManager(whitelist: [
            WhitelistEntry(bundleID: "com.example.Sync", name: "Sync", path: nil),
            WhitelistEntry(bundleID: nil, name: "Pathy", path: "/Applications/Pathy.app"),
            WhitelistEntry(bundleID: nil, name: "namedonly", path: nil),
        ], ownPID: 500)
        let r = classify([app(10, "Sync", id: "com.example.sync"), app(11, "Pathy"), app(12, "NamedOnly"), app(13, "Other")],
                         engine: engine)
        #expect(r[10]?.protectionReasons.contains(.whitelisted) == true)
        #expect(r[11]?.protectionReasons.contains(.whitelisted) == true)
        #expect(r[12]?.protectionReasons.contains(.whitelisted) == true)
        #expect(r[13]?.isCandidate == true)
    }

    @Test func appsRunningInsideATerminalAreProtected() {
        let tool = app(20, "Dev Server UI")
        let processes = [
            ProcessRecord(pid: 5, parentPID: 1, name: "Terminal"),
            ProcessRecord(pid: 6, parentPID: 5, name: "login"),
            ProcessRecord(pid: 7, parentPID: 6, name: "zsh"),
            ProcessRecord(pid: 20, parentPID: 7, name: "Dev Server UI"),
        ]
        let r = classify([tool], processes: processes)
        #expect(r[20]?.protectionReasons.contains(.insideTerminal("zsh")) == true)
    }

    @Test func helpersInsideAProtectedAppAreProtected() {
        let chrome = app(10, "Google Chrome", id: "com.google.Chrome", activation: .regular)
        let helper = app(11, "Google Chrome Helper", id: "com.google.Chrome.helper",
                         path: "/Applications/Google Chrome.app/Contents/Frameworks/Helpers/Google Chrome Helper.app")
        let r = classify([chrome, helper])
        #expect(r[11]?.protectionReasons == [.partOfProtectedApp("Google Chrome")])
    }

    @Test func hostAppOfAVisibleHelperIsProtected() {
        // A visible panel lives inside an accessory app's bundle: the whole group stays.
        let host = app(10, "Grammar Desktop", id: "com.example.grammar")
        let panel = app(11, "Grammar Panel", id: "com.other.panel",
                        path: "/Applications/Grammar Desktop.app/Contents/Frameworks/UI.framework/Helpers/Panel.app")
        let sibling = app(12, "Grammar Updater", id: "com.example.grammar.updater",
                          path: "/Users/me/Library/Application Support/Grammar/Updater.app")
        let r = classify([host, panel, sibling], visible: [11])
        #expect(r[11]?.protectionReasons.contains(.visibleWindow) == true)
        #expect(r[10]?.isCandidate == false)
        #expect(r[12]?.isCandidate == false, "bundle-ID family must spread through the chain")
    }

    @Test func appExtensionsDoNotProtectTheirHostApp() {
        // A Finder Sync extension is run by macOS; it must not make its background host app protected.
        let host = app(10, "Content Sync", id: "com.vendor.sync", path: "/Applications/Sync.app")
        let ext = app(11, "Content Sync Finder Extension", id: "com.vendor.sync.FinderSync",
                      path: "/Applications/Sync.app/Contents/PlugIns/FinderSync.appex")
        let r = classify([host, ext])
        #expect(r[11]?.isCandidate == false)
        #expect(r[10]?.isCandidate == true)
    }

    @Test func genericWordsDoNotTriggerHardwareRule() {
        let r = classify([app(10, "bare-modifier-monitor", id: nil, path: "/opt/tools/monitor.app")])
        #expect(r[10]?.isCandidate == true)
    }

    @Test func appsStartedByAProtectedAppAreProtected() {
        let ide = app(10, "Editor", id: "com.example.editor", activation: .regular)
        let child = app(11, "Language Server UI", id: "org.lsp.ui")
        let processes = [ProcessRecord(pid: 10, parentPID: 1, name: "Editor"),
                         ProcessRecord(pid: 11, parentPID: 10, name: "lsp")]
        #expect(classify([ide, child], processes: processes)[11]?.protectionReasons == [.startedByProtectedApp("Editor")])
    }

    @Test func helpersStartedByMacOSBackgroundAgentsAreStillCandidates() {
        let agent = app(10, "Some Agent", id: "com.apple.someagent", path: "/System/Library/CoreServices/Agent.app")
        let child = app(11, "Vendor Helper", id: "com.vendor.helper")
        let processes = [ProcessRecord(pid: 10, parentPID: 1, name: "agent"),
                         ProcessRecord(pid: 11, parentPID: 10, name: "helper")]
        #expect(classify([agent, child], processes: processes)[11]?.isCandidate == true)
    }

    @Test func unreadableWindowListProtectsEverything() {
        let r = classify([app(10, "Updater", activation: .prohibited)], reliable: false)
        #expect(r[10]?.protectionReasons.contains(.windowListUnavailable) == true)
    }

    @Test func memoryIncludesHelperProcessesButNotOtherApps() {
        let a = app(10, "Sync Agent")
        let b = app(12, "Sync UI")
        let processes = [
            ProcessRecord(pid: 10, parentPID: 1, name: "sync", footprint: 100),
            ProcessRecord(pid: 11, parentPID: 10, name: "sync-worker", footprint: 50),
            ProcessRecord(pid: 13, parentPID: 11, name: "sync-sub", footprint: 5),
            ProcessRecord(pid: 12, parentPID: 10, name: "sync-ui", footprint: 1000),
        ]
        let r = classify([a, b], processes: processes)
        #expect(r[10]?.memoryFootprint == 155)
        #expect(r[10]?.helperProcessCount == 2)
        #expect(r[12]?.memoryFootprint == 1000)
    }

    @Test func cpuIsSummedOverHelpers() {
        let a = app(10, "Sync Agent")
        let processes = [ProcessRecord(pid: 10, parentPID: 1, name: "sync"),
                         ProcessRecord(pid: 11, parentPID: 10, name: "worker")]
        let result = engine.classify(apps: [a], windows: WindowSnapshot(), processes: ProcessTable(processes),
                                     cpu: [10: 1.5, 11: 2.0])
        #expect(result.first?.cpuPercent == 3.5)
    }
}

@Suite("Process table")
struct ProcessTableTests {
    let table = ProcessTable([
        ProcessRecord(pid: 1, parentPID: 0, name: "launchd"),
        ProcessRecord(pid: 2, parentPID: 1, name: "a"),
        ProcessRecord(pid: 3, parentPID: 2, name: "b"),
        ProcessRecord(pid: 4, parentPID: 3, name: "c"),
        ProcessRecord(pid: 5, parentPID: 2, name: "d"),
    ])

    @Test func ancestorsStopAtLaunchd() {
        #expect(table.ancestors(of: 4).map(\.pid) == [3, 2])
    }

    @Test func descendantsAreTransitive() {
        #expect(Set(table.descendants(of: 2).map(\.pid)) == [3, 4, 5])
    }

    @Test func cyclesDoNotHang() {
        let cyclic = ProcessTable([ProcessRecord(pid: 7, parentPID: 8, name: "x"), ProcessRecord(pid: 8, parentPID: 7, name: "y")])
        #expect(cyclic.ancestors(of: 7).map(\.pid) == [8])
        #expect(cyclic.descendants(of: 7).map(\.pid) == [8])
    }

    @Test func containerPathIsOutermostApp() {
        let helper = app(1, "H", path: "/Applications/Big.app/Contents/Frameworks/X.framework/Helpers/H.app")
        #expect(helper.containerBundlePath == "/Applications/Big.app")
        #expect(app(2, "Plain").containerBundlePath == "/Applications/Plain.app")
    }
}

import AppKit
import Foundation
import Testing
@testable import LumaKit

/// End-to-end check of the real scanner and terminator.
///
/// It builds two tiny throwaway menu-bar-style apps in a temporary folder, launches them, and closes only
/// those. No app of the user's is ever targeted: every request is checked against the fixture's own PID
/// and bundle identifier. Skipped automatically when the Swift compiler isn't available.
@Suite("Graceful termination (throwaway fixture apps only)", .serialized)
struct TerminationIntegrationTests {
    static let compilerAvailable = FileManager.default.isExecutableFile(atPath: "/usr/bin/xcrun")

    @Test(.enabled(if: compilerAvailable))
    func realScannerFindsAndTerminatorClosesAFixtureAgent() async throws {
        let fixture = try FixtureApp(refusesToQuit: false)
        defer { fixture.cleanUp() }
        let running = try await fixture.launch()

        let result = await ApplicationScanner().scan(using: ProtectionManager())
        let classified = try #require(result.apps.first { $0.id == running.pid })
        #expect(classified.isCandidate)
        #expect(classified.backgroundKind == .menuBarOrAgent)
        #expect((classified.memoryFootprint ?? 0) > 0)

        let outcome = await ApplicationTerminator().terminate(TerminationRequest(classified.info), timeout: .seconds(5),
                                                            allowSIGTERMFallback: false)
        #expect(outcome == .closed)
        #expect(!ApplicationTerminator.isRunning(running.pid))
    }

    @Test(.enabled(if: compilerAvailable))
    func appThatRefusesIsReportedNotForceKilled() async throws {
        let fixture = try FixtureApp(refusesToQuit: true)
        defer { fixture.cleanUp() }
        let running = try await fixture.launch()

        let outcome = await ApplicationTerminator().terminate(TerminationRequest(running), timeout: .seconds(1.5),
                                                            allowSIGTERMFallback: false)
        guard case .refused = outcome else {
            Issue.record("expected refused, got \(outcome)")
            return
        }
        #expect(ApplicationTerminator.isRunning(running.pid), "never escalated to a force quit")
    }

    /// The exact path the Quit button uses (AppModel → real scanner → real terminator), aimed only at the fixture.
    @Test(.enabled(if: compilerAvailable))
    @MainActor
    func appModelQuitClosesOnlyTheChosenFixture() async throws {
        let fixture = try FixtureApp(refusesToQuit: false)
        defer { fixture.cleanUp() }
        let running = try await fixture.launch()
        let dir = temporaryDirectory()
        let model = AppModel(settings: AppSettings(defaults: UserDefaults(suiteName: "SKIT-\(UUID().uuidString)")!),
                             whitelist: WhitelistManager(directory: dir), history: HistoryStore(directory: dir),
                             notifier: MockNotifier(), settleDelay: .milliseconds(200))
        let before = await model.refresh()
        let target = try #require(before.candidates.first { $0.id == running.pid })

        let record = await model.quit(target)
        #expect(record.apps.map(\.outcome) == [.closed])
        #expect(record.memoryBefore != nil && record.memoryAfter != nil)
        #expect(!ApplicationTerminator.isRunning(running.pid))
        #expect(model.history.records.first?.kind == .singleQuit)
        // Only the chosen app appears in the record: nothing else was asked to quit.
        #expect(record.apps.map(\.pid) == [running.pid])
    }

    @Test(.enabled(if: compilerAvailable))
    func pidReuseGuardDoesNotTouchADifferentApp() async throws {
        let fixture = try FixtureApp(refusesToQuit: false)
        defer { fixture.cleanUp() }
        let running = try await fixture.launch()
        // Same PID but a different launch date: must be treated as "already gone", not closed.
        let stale = TerminationRequest(pid: running.pid, bundleID: running.bundleID,
                                       launchDate: Date(timeIntervalSince1970: 0), name: running.name)
        #expect(await ApplicationTerminator().terminate(stale, timeout: .seconds(1), allowSIGTERMFallback: false) == .alreadyGone)
        #expect(ApplicationTerminator.isRunning(running.pid))
    }
}

/// A minimal LSUIElement app compiled on the fly.
struct FixtureApp {
    let directory: URL
    let appURL: URL
    let bundleID: String

    init(refusesToQuit: Bool) throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("SKFixture-\(UUID().uuidString)")
        bundleID = "local.luma.tests.fixture\(Int.random(in: 100_000...999_999))"
        appURL = directory.appendingPathComponent("SKFixtureAgent.app")
        let macOS = appURL.appendingPathComponent("Contents/MacOS")
        try FileManager.default.createDirectory(at: macOS, withIntermediateDirectories: true)

        let source = """
        import AppKit
        final class Delegate: NSObject, NSApplicationDelegate {
            func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
                \(refusesToQuit ? ".terminateCancel" : ".terminateNow")
            }
        }
        let app = NSApplication.shared
        let delegate = Delegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
        """
        let sourceURL = directory.appendingPathComponent("main.swift")
        try source.write(to: sourceURL, atomically: true, encoding: .utf8)

        let plist: [String: Any] = [
            "CFBundleIdentifier": bundleID, "CFBundleName": "SKFixtureAgent", "CFBundleExecutable": "SKFixtureAgent",
            "CFBundlePackageType": "APPL", "LSUIElement": true, "CFBundleShortVersionString": "1.0",
        ]
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            .write(to: appURL.appendingPathComponent("Contents/Info.plist"))

        let compile = Process()
        compile.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        compile.arguments = ["swiftc", "-swift-version", "5", "-O", sourceURL.path, "-o",
                             macOS.appendingPathComponent("SKFixtureAgent").path]
        compile.standardOutput = FileHandle.nullDevice
        compile.standardError = FileHandle.nullDevice
        try compile.run()
        compile.waitUntilExit()
        guard compile.terminationStatus == 0 else { throw FixtureError.compileFailed }
    }

    @MainActor
    func launchOnMain() async throws -> NSRunningApplication {
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        config.addsToRecentItems = false
        config.createsNewApplicationInstance = true
        return try await NSWorkspace.shared.openApplication(at: appURL, configuration: config)
    }

    func launch() async throws -> ApplicationInfo {
        let running = try await launchOnMain()
        // Give it a moment to finish launching.
        for _ in 0..<50 {
            let ready = await MainActor.run { running.isFinishedLaunching }
            if ready { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        try await Task.sleep(for: .milliseconds(300))
        guard let info = await MainActor.run(body: { ApplicationInfo(running: running) }) else {
            throw FixtureError.launchFailed
        }
        return info
    }

    /// Removes the fixture. Stops it if a test left it running (it is our own throwaway process).
    func cleanUp() {
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
        for app in apps { kill(app.processIdentifier, SIGKILL) }
        try? FileManager.default.removeItem(at: directory)
    }

    enum FixtureError: Error { case compileFailed, launchFailed }
}

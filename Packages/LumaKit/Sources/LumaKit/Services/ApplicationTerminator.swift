import AppKit
import Darwin
import Foundation

public enum TerminationResult: Sendable, Hashable {
    case closed
    case alreadyGone
    /// The app didn't accept or act on the quit request (it may be showing a "save changes?" prompt).
    case refused(String)
    /// The safety guard stopped the request before anything was sent.
    case blocked(String)
}

public struct TerminationRequest: Sendable, Hashable {
    public let pid: pid_t
    public let bundleID: String?
    public let launchDate: Date?
    public let name: String

    public init(pid: pid_t, bundleID: String?, launchDate: Date?, name: String) {
        self.pid = pid
        self.bundleID = bundleID
        self.launchDate = launchDate
        self.name = name
    }

    public init(_ app: ApplicationInfo) {
        self.init(pid: app.pid, bundleID: app.bundleID, launchDate: app.launchDate, name: app.name)
    }
}

public protocol ApplicationTerminating: Sendable {
    func terminate(_ request: TerminationRequest, timeout: Duration, allowSIGTERMFallback: Bool) async -> TerminationResult
}

/// Asks apps to quit the normal way, like choosing Quit from their menu.
///
/// It never force-quits. If an app ignores the request it is reported as "couldn't close".
/// Only when the user turns on the SIGTERM option in Settings does it send one polite Unix termination
/// signal as a second request; SIGKILL is never used.
public struct ApplicationTerminator: ApplicationTerminating {
    public init() {}

    public func terminate(_ request: TerminationRequest, timeout: Duration = .seconds(5),
                          allowSIGTERMFallback: Bool = false) async -> TerminationResult {
        if let reason = Self.blockReason(for: request) { return .blocked(reason) }

        let sent: Bool? = await MainActor.run {
            guard let app = NSRunningApplication(processIdentifier: request.pid), !app.isTerminated else { return nil }
            // Make sure the PID still belongs to the same app (PIDs can be reused).
            guard app.bundleIdentifier == request.bundleID, app.launchDate == request.launchDate else { return nil }
            return app.terminate()
        }
        guard let sent else { return .alreadyGone }

        if sent, await Self.waitForExit(request.pid, timeout: timeout) { return .closed }

        if allowSIGTERMFallback, Self.isRunning(request.pid) {
            if kill(request.pid, SIGTERM) == 0, await Self.waitForExit(request.pid, timeout: .seconds(3)) {
                return .closed
            }
        }
        if !Self.isRunning(request.pid) { return .closed }
        return .refused(sent ? "Didn't quit within \(timeout.components.seconds) seconds. It may be waiting for you to save something."
                             : "The app didn't accept the quit request.")
    }

    /// Defence in depth: requests that must never be sent, whatever the classifier said.
    static func blockReason(for request: TerminationRequest) -> String? {
        if request.pid <= 1 { return "System process" }
        if request.pid == Foundation.ProcessInfo.processInfo.processIdentifier { return "This app" }
        if let id = request.bundleID?.lowercased(), id.hasPrefix("com.apple.") { return "Part of macOS" }
        if let path = ProcessMonitor.path(of: request.pid), ProtectionRules.default.isSystemPath(path) {
            return "Part of macOS"
        }
        return nil
    }

    static func isRunning(_ pid: pid_t) -> Bool {
        if kill(pid, 0) == 0 { return true }
        return errno == EPERM
    }

    static func waitForExit(_ pid: pid_t, timeout: Duration) async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while clock.now < deadline {
            if !isRunning(pid) { return true }
            try? await Task.sleep(for: .milliseconds(150))
        }
        return !isRunning(pid)
    }
}

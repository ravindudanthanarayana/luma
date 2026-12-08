import AppKit
import Foundation
import LumaKit

/// `Luma --what-if [--json]`
///
/// Runs the full detection with your saved Always Protect list and prints what a Purge would close.
/// Read-only: it never closes anything.
enum CommandLineReport {
    static func run(json: Bool) -> Never {
        Task { @MainActor in
            let whitelist = WhitelistManager()
            let settings = AppSettings()
            let engine = ProtectionManager(whitelist: whitelist.entries, options: settings.classificationOptions)
            let result = await ApplicationScanner().scan(using: engine)
            print(json ? jsonReport(result) : textReport(result))
            exit(0)
        }
        dispatchMain()
    }

    static func textReport(_ result: ScanResult) -> String {
        let m = result.memory
        var out = [
            "Luma — What If report (nothing was closed)",
            "Memory: \(Fmt.bytes(m.used)) used of \(Fmt.bytes(m.total)), \(Fmt.bytes(m.available)) available, pressure \(m.pressure.title.lowercased())",
            "Running apps: \(result.apps.count)  Background candidates: \(result.candidates.count)  Protected: \(result.protectedApps.count)",
            "",
            "WOULD BE ASKED TO QUIT (ticked by default):",
        ]
        for app in result.candidates where app.preselected { out.append(line(app, detail: app.backgroundKind?.title ?? "")) }
        let unticked = result.candidates.filter { !$0.preselected }
        if !unticked.isEmpty {
            out.append("")
            out.append("CANDIDATES NOT TICKED BY DEFAULT:")
            for app in unticked { out.append(line(app, detail: app.backgroundKind?.title ?? "")) }
        }
        out.append("")
        out.append("PROTECTED (non-macOS):")
        for app in result.protectedApps where !app.protectionReasons.contains(.macOS) && !app.protectionReasons.contains(.systemManaged) {
            out.append(line(app, detail: app.protectionReasons.map(\.title).joined(separator: ", ")))
        }
        out.append("")
        out.append("Estimated memory used by the candidates: about \(Fmt.bytes(result.estimatedCandidateMemory)). macOS may keep or reuse some of it, so the amount actually freed will differ.")
        return out.joined(separator: "\n")
    }

    static func line(_ app: ClassifiedApp, detail: String) -> String {
        let name = app.name.padding(toLength: 38, withPad: " ", startingAt: 0)
        let pid = String(app.info.pid).padding(toLength: 7, withPad: " ", startingAt: 0)
        let mem = Fmt.bytes(app.memoryFootprint).padding(toLength: 10, withPad: " ", startingAt: 0)
        return "  \(name) \(pid) \(mem) \(detail)"
    }

    static func jsonReport(_ result: ScanResult) -> String {
        let apps: [[String: Any]] = result.apps.map { app in
            var entry: [String: Any] = [
                "name": app.name, "pid": app.info.pid, "bundleID": app.info.bundleID ?? NSNull(),
                "candidate": app.isCandidate, "preselected": app.preselected,
                "memoryFootprint": app.memoryFootprint.map { NSNumber(value: $0) } ?? NSNull(),
            ]
            if let kind = app.backgroundKind { entry["kind"] = kind.rawValue }
            if !app.protectionReasons.isEmpty { entry["protectedBecause"] = app.protectionReasons.map(\.title) }
            return entry
        }
        let root: [String: Any] = [
            "simulation": true,
            "memory": ["total": result.memory.total, "used": result.memory.used, "available": result.memory.available,
                       "pressure": result.memory.pressure.rawValue],
            "estimatedCandidateMemory": result.estimatedCandidateMemory,
            "apps": apps,
        ]
        let data = (try? JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }
}

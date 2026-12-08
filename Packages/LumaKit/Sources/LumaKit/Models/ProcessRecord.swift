import Foundation

/// One BSD process as seen through libproc.
public struct ProcessRecord: Sendable, Hashable {
    public let pid: pid_t
    public let parentPID: pid_t
    public let name: String
    public let path: String?
    /// Physical footprint in bytes (what Activity Monitor calls "Memory"). `nil` when macOS doesn't share it.
    public let footprint: UInt64?
    /// Total CPU time used so far, in nanoseconds.
    public let cpuTimeNanoseconds: UInt64?

    public init(pid: pid_t, parentPID: pid_t, name: String, path: String? = nil,
                footprint: UInt64? = nil, cpuTimeNanoseconds: UInt64? = nil) {
        self.pid = pid
        self.parentPID = parentPID
        self.name = name
        self.path = path
        self.footprint = footprint
        self.cpuTimeNanoseconds = cpuTimeNanoseconds
    }
}

/// All processes from one scan, with parent/child lookups.
public struct ProcessTable: Sendable {
    public let records: [pid_t: ProcessRecord]
    private let children: [pid_t: [pid_t]]

    public init(_ records: [ProcessRecord]) {
        var byPID: [pid_t: ProcessRecord] = [:]
        var kids: [pid_t: [pid_t]] = [:]
        for record in records {
            byPID[record.pid] = record
            if record.parentPID != record.pid {
                kids[record.parentPID, default: []].append(record.pid)
            }
        }
        self.records = byPID
        self.children = kids
    }

    public subscript(pid: pid_t) -> ProcessRecord? { records[pid] }

    /// Parent, grandparent, … up to (but not including) launchd.
    public func ancestors(of pid: pid_t) -> [ProcessRecord] {
        var result: [ProcessRecord] = []
        var seen: Set<pid_t> = [pid]
        var current = records[pid]?.parentPID
        while let next = current, next > 1, !seen.contains(next), let record = records[next] {
            result.append(record)
            seen.insert(next)
            current = record.parentPID
        }
        return result
    }

    /// Every process started (directly or indirectly) by `pid`.
    public func descendants(of pid: pid_t) -> [ProcessRecord] {
        var result: [ProcessRecord] = []
        var stack = children[pid] ?? []
        var seen: Set<pid_t> = [pid]
        while let next = stack.popLast() {
            guard seen.insert(next).inserted else { continue }
            if let record = records[next] { result.append(record) }
            stack.append(contentsOf: children[next] ?? [])
        }
        return result
    }
}

import Darwin
import Foundation

/// Reads the process list. Abstracted so tests can supply fake processes.
public protocol ProcessProviding: Sendable {
    func processes() async -> ProcessTable
}

/// Real implementation using public libproc calls (`proc_listallpids`, `proc_pidinfo`, `proc_pid_rusage`).
/// Needs no special permission: macOS shares footprint and CPU time for the user's own processes.
public struct ProcessMonitor: ProcessProviding {
    public init() {}

    public func processes() async -> ProcessTable {
        ProcessTable(Self.readAll())
    }

    static func readAll() -> [ProcessRecord] {
        let estimate = proc_listallpids(nil, 0)
        guard estimate > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(estimate) + 128)
        let count = pids.withUnsafeMutableBytes { buffer in
            proc_listallpids(buffer.baseAddress, Int32(buffer.count))
        }
        guard count > 0 else { return [] }

        let timebase = Self.timebase
        return pids.prefix(Int(count)).compactMap { pid -> ProcessRecord? in
            guard pid > 0 else { return nil }
            var info = proc_bsdshortinfo()
            let size = Int32(MemoryLayout<proc_bsdshortinfo>.size)
            guard proc_pidinfo(pid, PROC_PIDT_SHORTBSDINFO, 0, &info, size) == size else { return nil }
            let name = withUnsafeBytes(of: info.pbsi_comm) { raw in
                String(decoding: raw.prefix(while: { $0 != 0 }), as: UTF8.self)
            }

            var usage = rusage_info_v4()
            let usageResult = withUnsafeMutablePointer(to: &usage) { pointer in
                pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
                }
            }
            var footprint: UInt64?
            var cpu: UInt64?
            if usageResult == 0 {
                footprint = usage.ri_phys_footprint
                let ticks = usage.ri_user_time + usage.ri_system_time
                cpu = ticks * UInt64(timebase.numer) / UInt64(max(timebase.denom, 1))
            }
            return ProcessRecord(pid: pid, parentPID: pid_t(info.pbsi_ppid), name: name, path: Self.path(of: pid),
                                 footprint: footprint, cpuTimeNanoseconds: cpu)
        }
    }

    static func path(of pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: 4096)
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        guard length > 0 else { return nil }
        return String(decoding: buffer.prefix(Int(length)).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    static let timebase: mach_timebase_info_data_t = {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        return info
    }()
}

/// Turns cumulative CPU time into a percentage between two scans.
public actor CPUSampler {
    private var last: [pid_t: (cpu: UInt64, time: UInt64)] = [:]

    public init() {}

    public func sample(_ table: ProcessTable, now: UInt64 = DispatchTime.now().uptimeNanoseconds) -> [pid_t: Double] {
        var result: [pid_t: Double] = [:]
        var next: [pid_t: (cpu: UInt64, time: UInt64)] = [:]
        for (pid, record) in table.records {
            guard let cpu = record.cpuTimeNanoseconds else { continue }
            next[pid] = (cpu, now)
            if let previous = last[pid], now > previous.time, cpu >= previous.cpu {
                result[pid] = Double(cpu - previous.cpu) / Double(now - previous.time) * 100
            }
        }
        last = next
        return result
    }
}

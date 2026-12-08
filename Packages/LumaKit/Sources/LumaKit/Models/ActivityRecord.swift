import Foundation

/// An app that was part of a purge, and what happened to it.
public struct ActivityAppResult: Sendable, Codable, Hashable, Identifiable {
    public enum Outcome: String, Sendable, Codable, Hashable {
        /// The app quit after being asked to.
        case closed
        /// Simulation only: the app would have been asked to quit.
        case wouldClose
        /// The user unticked it in the review.
        case skippedByUser
        /// Protection rules changed between review and execution (for example it opened a window).
        case nowProtected
        /// It had already quit by itself.
        case alreadyGone
        /// It ignored or refused the quit request.
        case failed
    }

    public var id: UUID
    public var name: String
    public var bundleID: String?
    public var pid: Int32
    public var memoryFootprint: UInt64?
    public var outcome: Outcome
    public var message: String?

    public init(id: UUID = UUID(), name: String, bundleID: String?, pid: Int32, memoryFootprint: UInt64?,
                outcome: Outcome, message: String? = nil) {
        self.id = id
        self.name = name
        self.bundleID = bundleID
        self.pid = pid
        self.memoryFootprint = memoryFootprint
        self.outcome = outcome
        self.message = message
    }
}

/// One entry in Activity History.
public struct ActivityRecord: Sendable, Codable, Hashable, Identifiable {
    public enum Kind: String, Sendable, Codable, Hashable {
        case purge, quickPurge, simulation, singleQuit, scan
    }

    public var id: UUID
    public var date: Date
    public var kind: Kind
    public var candidateCount: Int
    public var protectedCount: Int
    public var apps: [ActivityAppResult]
    public var memoryBefore: MemoryStatistics?
    public var memoryAfter: MemoryStatistics?

    public init(id: UUID = UUID(), date: Date = Date(), kind: Kind, candidateCount: Int, protectedCount: Int,
                apps: [ActivityAppResult], memoryBefore: MemoryStatistics?, memoryAfter: MemoryStatistics?) {
        self.id = id
        self.date = date
        self.kind = kind
        self.candidateCount = candidateCount
        self.protectedCount = protectedCount
        self.apps = apps
        self.memoryBefore = memoryBefore
        self.memoryAfter = memoryAfter
    }

    public var isSimulation: Bool { kind == .simulation }

    public func apps(_ outcome: ActivityAppResult.Outcome) -> [ActivityAppResult] {
        apps.filter { $0.outcome == outcome }
    }

    public var closedCount: Int { apps(.closed).count }
    public var failedCount: Int { apps(.failed).count }
    public var wouldCloseCount: Int { apps(.wouldClose).count }

    /// Sum of the footprints of the apps that closed (or would close). An estimate, not a promise.
    public var estimatedFootprint: UInt64 {
        apps.filter { $0.outcome == .closed || $0.outcome == .wouldClose }
            .reduce(0) { $0 + ($1.memoryFootprint ?? 0) }
    }

    /// Change in "Memory Used" between before and after (positive = less memory used afterwards).
    public var measuredUsedMemoryChange: Int64? {
        guard let before = memoryBefore, let after = memoryAfter else { return nil }
        return Int64(bitPattern: before.used) - Int64(bitPattern: after.used)
    }

    public var title: String {
        switch kind {
        case .simulation:
            return "What If: \(wouldCloseCount) \(wouldCloseCount == 1 ? "app" : "apps") would close"
        case .purge, .quickPurge:
            let noun = closedCount == 1 ? "background app" : "background apps"
            return kind == .quickPurge ? "Quick Review: closed \(closedCount) \(noun)"
                                       : "Closed \(closedCount) \(noun)"
        case .singleQuit:
            if let app = apps.first {
                switch app.outcome {
                case .closed: return "Quit \(app.name)"
                case .wouldClose: return "What If: quit \(app.name)"
                default: return "Couldn't quit \(app.name)"
                }
            }
            return "Quit app"
        case .scan:
            return "Checked: \(candidateCount) background \(candidateCount == 1 ? "app" : "apps") found"
        }
    }
}

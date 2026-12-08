import Foundation

/// Options that change how candidates are pre-selected. They never make a protected app closable.
public struct ClassificationOptions: Sendable, Hashable {
    /// Tick menu bar / accessory apps in the Purge review by default.
    public var preselectMenuBarApps: Bool

    public init(preselectMenuBarApps: Bool = true) {
        self.preselectMenuBarApps = preselectMenuBarApps
    }
}

/// Decides, for every running app, whether it is protected or a background candidate.
///
/// Pure and deterministic: everything it needs is passed in, so it is fully unit-tested.
/// The rules, in order:
/// 1. This app, the user's whitelist, macOS itself and extensions/XPC services are protected.
/// 2. Apps with a window on screen, in the Dock, or currently active are protected.
/// 3. Security, hardware, developer and system-utility tools are protected.
/// 4. Anything running inside a terminal or shell session is protected.
/// 5. Protection spreads to the whole app group: helpers inside the same `.app`, apps whose bundle ID
///    extends a protected app's bundle ID, and apps started by a protected app.
/// 6. Everything left is a candidate. Nothing is ever closed without the user confirming it.
public struct ProtectionManager: Sendable {
    public var rules: ProtectionRules
    public var whitelist: [WhitelistEntry]
    public var ownPID: pid_t
    public var options: ClassificationOptions

    public init(rules: ProtectionRules = .default, whitelist: [WhitelistEntry] = [],
                ownPID: pid_t = ProcessInfo.processInfo.processIdentifier,
                options: ClassificationOptions = ClassificationOptions()) {
        self.rules = rules
        self.whitelist = whitelist
        self.ownPID = ownPID
        self.options = options
    }

    public func classify(apps: [ApplicationInfo], windows: WindowSnapshot, processes: ProcessTable,
                         cpu: [pid_t: Double] = [:]) -> [ClassifiedApp] {
        // 1–4: direct reasons.
        var reasons: [pid_t: [ProtectionReason]] = [:]
        for app in apps {
            reasons[app.pid] = directReasons(for: app, windows: windows, processes: processes)
        }

        // 5: spread protection through app groups until nothing changes.
        let groups = apps.map(GroupKey.init)
        var changed = true
        while changed {
            changed = false
            let protectedGroups = groups.filter { !(reasons[$0.app.pid] ?? []).isEmpty && !$0.app.isSystemManagedBundle }
            let protectedPIDs = Dictionary(protectedGroups.map { ($0.app.pid, $0.app) }, uniquingKeysWith: { a, _ in a })
            for group in groups where (reasons[group.app.pid] ?? []).isEmpty {
                if let reason = groupReason(for: group, protected: protectedGroups, protectedPIDs: protectedPIDs,
                                            processes: processes) {
                    let app = group.app
                    reasons[app.pid] = [reason]
                    changed = true
                }
            }
        }

        // Memory: attribute helper processes (that aren't apps themselves) to the app that started them.
        let appPIDs = Set(apps.map(\.pid))
        return apps.map { app in
            let helpers = processes.descendants(of: app.pid).filter { !appPIDs.contains($0.pid) }
            let own = processes[app.pid]?.footprint
            let helperMemory = helpers.compactMap(\.footprint).reduce(0, +)
            let footprint: UInt64? = own.map { $0 + helperMemory } ?? (helperMemory > 0 ? helperMemory : nil)
            let appCPU = cpu[app.pid].map { value in helpers.reduce(value) { $0 + (cpu[$1.pid] ?? 0) } }

            let found = reasons[app.pid] ?? []
            if !found.isEmpty {
                return ClassifiedApp(info: app, status: .protected(found), memoryFootprint: footprint,
                                     helperProcessCount: helpers.count, cpuPercent: appCPU, preselected: false)
            }
            let kind: BackgroundKind = app.activation == .prohibited ? .backgroundAgent : .menuBarOrAgent
            let preselect = kind == .backgroundAgent || options.preselectMenuBarApps
            return ClassifiedApp(info: app, status: .candidate(kind), memoryFootprint: footprint,
                                 helperProcessCount: helpers.count, cpuPercent: appCPU, preselected: preselect)
        }
    }

    // MARK: - Rules

    func directReasons(for app: ApplicationInfo, windows: WindowSnapshot, processes: ProcessTable) -> [ProtectionReason] {
        var found: [ProtectionReason] = []
        func add(_ reason: ProtectionReason) { if !found.contains(reason) { found.append(reason) } }

        if app.pid == ownPID { add(.thisApp) }
        if app.pid <= 1 { add(.macOS) }
        if whitelist.contains(where: { $0.matches(app) }) { add(.whitelisted) }
        if app.isActive { add(.activeApp) }
        if windows.visiblePIDs.contains(app.pid) { add(.visibleWindow) }
        if app.activation == .regular { add(.inDock) }
        if !windows.isReliable { add(.windowListUnavailable) }
        rules.reasons(for: app).forEach(add)
        if app.isSystemManagedBundle { add(.systemManaged) }

        // Running inside a terminal, shell or protected developer tool.
        for ancestor in processes.ancestors(of: app.pid) {
            if rules.shellProcessNames.contains(ancestor.name.lowercased()) {
                add(.insideTerminal(ancestor.name))
                break
            }
        }
        return found
    }

    /// Values used to match app groups, computed once per scan.
    struct GroupKey {
        let app: ApplicationInfo
        let container: String?
        let bundleID: String?

        init(_ app: ApplicationInfo) {
            self.app = app
            container = app.containerBundlePath
            bundleID = app.bundleID?.lowercased()
        }
    }

    func groupReason(for group: GroupKey, protected: [GroupKey], protectedPIDs: [pid_t: ApplicationInfo],
                     processes: ProcessTable) -> ProtectionReason? {
        let app = group.app
        // Same outer .app bundle (helpers inside an app, or an app hosting a protected helper).
        if let container = group.container, let owner = protected.first(where: { $0.container == container }) {
            return .partOfProtectedApp(owner.app.name)
        }
        // Bundle ID family: com.vendor.App.Helper belongs to com.vendor.App (and the reverse).
        if let id = group.bundleID {
            for other in protected {
                guard let otherID = other.bundleID, !otherID.hasPrefix("com.apple.") else { continue }
                if id.hasPrefix(otherID + ".") || otherID.hasPrefix(id + ".") {
                    return .partOfProtectedApp(other.app.name)
                }
            }
        }
        // Started by a protected app (directly or indirectly).
        for ancestor in processes.ancestors(of: app.pid) {
            guard let owner = protectedPIDs[ancestor.pid], !owner.isSystemManagedBundle else { continue }
            // macOS background agents launch many third-party helpers; that alone doesn't make them important.
            if owner.bundleID?.lowercased().hasPrefix("com.apple.") == true, owner.activation != .regular { continue }
            return .startedByProtectedApp(owner.name)
        }
        return nil
    }
}

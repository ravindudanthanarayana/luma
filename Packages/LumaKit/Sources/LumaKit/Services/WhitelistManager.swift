import Foundation
import Observation

/// The user's Always Protect list. Entries are only ever removed by the user.
@MainActor
@Observable
public final class WhitelistManager {
    public private(set) var entries: [WhitelistEntry] = []
    public private(set) var lastError: String?

    @ObservationIgnored private let store: JSONFileStore<[WhitelistEntry]>

    public init(store: JSONFileStore<[WhitelistEntry]>) {
        self.store = store
        self.entries = store.load() ?? []
    }

    public convenience init(directory: URL = AppStorageLocation.defaultDirectory) {
        self.init(store: JSONFileStore(directory: directory, fileName: "whitelist.json"))
    }

    public func contains(_ app: ApplicationInfo) -> Bool {
        entries.contains { $0.matches(app) }
    }

    /// Adds an app chosen in Finder. Returns `false` if it was already on the list or isn't an app.
    @discardableResult
    public func add(appAt url: URL) -> Bool {
        let bundle = Bundle(url: url)
        let name = (bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? url.deletingPathExtension().lastPathComponent
        return add(WhitelistEntry(bundleID: bundle?.bundleIdentifier, name: name, path: url.path))
    }

    @discardableResult
    public func add(_ app: ApplicationInfo) -> Bool {
        add(WhitelistEntry(bundleID: app.bundleID, name: app.name, path: app.bundleID == nil ? app.bundlePath : nil))
    }

    @discardableResult
    public func add(_ entry: WhitelistEntry) -> Bool {
        let duplicate = entries.contains { existing in
            if let a = existing.bundleID, let b = entry.bundleID { return a.caseInsensitiveCompare(b) == .orderedSame }
            return existing.path != nil && existing.path == entry.path
        }
        guard !duplicate else { return false }
        entries.append(entry)
        entries.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        persist()
        return true
    }

    public func remove(_ entry: WhitelistEntry) {
        entries.removeAll { $0.id == entry.id }
        persist()
    }

    /// Removes the entries that protect this app (used by "Stop Protecting").
    public func remove(matching app: ApplicationInfo) {
        entries.removeAll { $0.matches(app) }
        persist()
    }

    private func persist() {
        do {
            try store.save(entries)
            lastError = nil
        } catch {
            lastError = "Couldn't save the Always Protect list: \(error.localizedDescription)"
        }
    }
}

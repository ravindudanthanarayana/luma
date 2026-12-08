import Foundation
import Observation

/// Activity History, newest first, kept in a small JSON file on this Mac.
@MainActor
@Observable
public final class HistoryStore {
    public private(set) var records: [ActivityRecord] = []
    public var limit: Int

    @ObservationIgnored private let store: JSONFileStore<[ActivityRecord]>

    public init(store: JSONFileStore<[ActivityRecord]>, limit: Int = 300) {
        self.store = store
        self.limit = limit
        self.records = (store.load() ?? []).sorted { $0.date > $1.date }
    }

    public convenience init(directory: URL = AppStorageLocation.defaultDirectory) {
        self.init(store: JSONFileStore(directory: directory, fileName: "history.json"))
    }

    public func append(_ record: ActivityRecord) {
        records.insert(record, at: 0)
        if records.count > limit { records.removeLast(records.count - limit) }
        try? store.save(records)
    }

    public func remove(_ record: ActivityRecord) {
        records.removeAll { $0.id == record.id }
        try? store.save(records)
    }

    public func clear() {
        records.removeAll()
        store.delete()
    }
}

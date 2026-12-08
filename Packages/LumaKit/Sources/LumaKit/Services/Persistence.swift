import Foundation

/// Where the app keeps its two small data files. Everything stays on this Mac.
public enum AppStorageLocation {
    public static let folderName = "Luma"

    public static var defaultDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent(folderName, isDirectory: true)
    }
}

/// Reads and writes one Codable value as a JSON file, atomically. Writes happen only when data changes.
public struct JSONFileStore<Value: Codable & Sendable>: Sendable {
    public let url: URL

    public init(url: URL) { self.url = url }

    public init(directory: URL, fileName: String) {
        self.url = directory.appendingPathComponent(fileName)
    }

    public func load() -> Value? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            if let date = (try? Date(text, strategy: Self.preciseDates)) ?? (try? Date(text, strategy: .iso8601)) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad date \(text)"))
        }
        return try? decoder.decode(Value.self, from: data)
    }

    public func save(_ value: Value) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(date.formatted(Self.preciseDates))
        }
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(value).write(to: url, options: .atomic)
    }

    /// ISO 8601 with milliseconds, so dates survive a save/load round trip.
    static var preciseDates: Date.ISO8601FormatStyle { .iso8601.year().month().day().time(includingFractionalSeconds: true) }

    public func delete() {
        try? FileManager.default.removeItem(at: url)
    }
}

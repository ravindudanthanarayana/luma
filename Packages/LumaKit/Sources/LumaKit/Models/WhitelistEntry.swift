import Foundation

/// An app the user never wants closed.
public struct WhitelistEntry: Sendable, Codable, Hashable, Identifiable {
    public var id: String { bundleID ?? path ?? name }

    public var bundleID: String?
    public var name: String
    public var path: String?
    public var dateAdded: Date

    public init(bundleID: String?, name: String, path: String?, dateAdded: Date = Date()) {
        self.bundleID = bundleID
        self.name = name
        self.path = path
        self.dateAdded = dateAdded
    }

    public func matches(_ app: ApplicationInfo) -> Bool {
        if let bundleID, let other = app.bundleID, bundleID.caseInsensitiveCompare(other) == .orderedSame {
            return true
        }
        if let path {
            if app.bundlePath == path || app.containerBundlePath == path { return true }
        }
        // Entries without a bundle ID or path match by process name.
        if bundleID == nil, path == nil, name.caseInsensitiveCompare(app.name) == .orderedSame {
            return true
        }
        return false
    }
}

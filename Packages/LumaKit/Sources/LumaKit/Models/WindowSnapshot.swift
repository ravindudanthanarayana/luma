import Foundation

/// Which processes currently have something on screen.
public struct WindowSnapshot: Sendable, Hashable {
    /// Processes with at least one window that is on screen right now (any space the user is looking at).
    public var visiblePIDs: Set<pid_t>
    /// `false` when the window list couldn't be read. Every app is then treated as possibly visible.
    public var isReliable: Bool

    public init(visiblePIDs: Set<pid_t> = [], isReliable: Bool = true) {
        self.visiblePIDs = visiblePIDs
        self.isReliable = isReliable
    }
}

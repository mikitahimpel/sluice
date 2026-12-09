import Foundation

public struct RouteEvent: Codable, Equatable {
    public let timestamp: Date
    public let url: URL
    public let sourceBundleID: String?
    public let target: String
    public let matchedRuleID: UUID?
    public let chromeProfile: String?

    public init(
        timestamp: Date,
        url: URL,
        sourceBundleID: String?,
        target: String,
        matchedRuleID: UUID?,
        chromeProfile: String? = nil
    ) {
        self.timestamp = timestamp
        self.url = url
        self.sourceBundleID = sourceBundleID
        self.target = target
        self.matchedRuleID = matchedRuleID
        self.chromeProfile = chromeProfile
    }
}

public final class RouteLog {
    private let capacity: Int
    private let history: RouteHistoryFile?
    private var buffer: [RouteEvent] = []
    private let lock = NSLock()

    /// - Parameter history: when set, every event is also written there so the CLI
    ///   can read routes after the app has handled them.
    public init(capacity: Int = 50, history: RouteHistoryFile? = nil) {
        precondition(capacity > 0, "RouteLog capacity must be positive")
        self.capacity = capacity
        self.history = history
        self.buffer.reserveCapacity(capacity)
    }

    public func append(_ event: RouteEvent) {
        lock.lock()
        buffer.append(event)
        if buffer.count > capacity {
            buffer.removeFirst(buffer.count - capacity)
        }
        lock.unlock()
        history?.append(event)
    }

    public func recent() -> [RouteEvent] {
        lock.lock()
        let snapshot = buffer
        lock.unlock()
        return snapshot.reversed()
    }

    public func clear() {
        lock.lock()
        buffer.removeAll(keepingCapacity: true)
        lock.unlock()
    }
}

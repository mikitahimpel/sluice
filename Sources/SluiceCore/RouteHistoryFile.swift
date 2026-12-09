import Foundation

/// Routed links as JSON lines in `routes.jsonl`, newest last. The app writes it; the CLI
/// reads it for `sluice log`.
public final class RouteHistoryFile {
    /// Lines kept after a trim. Enough to debug a day of clicks.
    private static let keptEvents = 200
    /// Trim once the file passes this size, so appends stay a plain write.
    private static let trimThresholdBytes = 256 * 1024

    public let fileURL: URL
    private let lock = NSLock()

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public convenience init() throws {
        let directory = try SluiceIdentity.supportDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        self.init(fileURL: directory.appendingPathComponent("routes.jsonl"))
    }

    public func append(_ event: RouteEvent) {
        lock.lock()
        defer { lock.unlock() }
        do {
            try appendLine(for: event)
            try trimIfLarge()
        } catch {
            NSLog("RouteHistoryFile: could not record route: %@", String(describing: error))
        }
    }

    /// The most recent events, newest first.
    public func recent(limit: Int) -> [RouteEvent] {
        lock.lock()
        defer { lock.unlock() }
        let events = readAll()
        return Array(events.suffix(limit).reversed())
    }

    private func appendLine(for event: RouteEvent) throws {
        var line = try Self.encoder.encode(event)
        line.append(0x0A)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            try line.write(to: fileURL, options: .atomic)
            return
        }
        let handle = try FileHandle(forWritingTo: fileURL)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: line)
    }

    private func trimIfLarge() throws {
        let attributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        let size = (attributes[.size] as? NSNumber)?.intValue ?? 0
        guard size > Self.trimThresholdBytes else { return }
        let kept = readAll().suffix(Self.keptEvents)
        var data = Data()
        for event in kept {
            data.append(try Self.encoder.encode(event))
            data.append(0x0A)
        }
        try data.write(to: fileURL, options: .atomic)
    }

    private func readAll() -> [RouteEvent] {
        guard let text = try? String(contentsOf: fileURL, encoding: .utf8) else { return [] }
        let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
        return lines.compactMap { try? Self.decoder.decode(RouteEvent.self, from: Data($0.utf8)) }
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}

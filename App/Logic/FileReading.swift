import Foundation

/// Reads a file the person picked, never more than `limit` bytes.
enum FileReading {
    enum Failure: Error, Equatable {
        case tooLarge
        case unreadable
    }

    static func read(_ url: URL, limit: Int) throws -> Data {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > limit {
            throw Failure.tooLarge
        }
        guard let handle = try? FileHandle(forReadingFrom: url) else { throw Failure.unreadable }
        defer { try? handle.close() }
        guard let data = (try? handle.read(upToCount: limit + 1)) ?? nil else { throw Failure.unreadable }
        if data.count > limit { throw Failure.tooLarge }
        return data
    }
}

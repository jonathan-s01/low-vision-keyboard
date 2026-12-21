import Foundation

/// What reading one of the person's list files found.
public enum ListFile<Value: Sendable>: Sendable {
    /// Nothing saved yet.
    case missing
    case loaded(Value)
    /// The file was read but its content is not a list this app understands.
    case damaged
    /// The file is there but couldn't be read now, for example while the phone is locked after a restart.
    /// It is not damaged, and it must not be written over.
    case unavailable

    /// The list, or nil when there is none or it can't be used.
    public var value: Value? {
        if case .loaded(let value) = self { return value }
        return nil
    }
}

enum ListFileReading {
    /// Reads a file and says what happened. `decode` returns nil when the bytes aren't a list.
    static func read<Value: Sendable>(_ url: URL, maxBytes: Int, decode: (Data) -> Value?) -> ListFile<Value> {
        guard FileManager.default.fileExists(atPath: url.path) else { return .missing }
        guard let data = try? Data(contentsOf: url) else { return .unavailable }
        guard data.count <= maxBytes, let value = decode(data) else { return .damaged }
        return .loaded(value)
    }

    /// Copies a file that can't be understood next to itself and returns the copy's name, or nil.
    static func keepCopy(of url: URL, called prefix: String) -> String? {
        let name = "\(prefix)-unreadable-\(Int(Date().timeIntervalSince1970)).json"
        let copy = url.deletingLastPathComponent().appendingPathComponent(name)
        return (try? FileManager.default.copyItem(at: url, to: copy)) == nil ? nil : name
    }

    static func write(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

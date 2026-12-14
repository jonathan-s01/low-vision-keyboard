import CoreTransferable
import Foundation
import UniformTypeIdentifiers

/// A JSON file made only when the person shares it.
struct FileShare: Transferable {
    let name: String
    let makeData: @Sendable () throws -> Data

    init(name: String, makeData: @escaping @Sendable () throws -> Data) {
        self.name = name
        self.makeData = makeData
    }

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { item in
            let folder = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appendingPathComponent(item.name)
            try item.makeData().write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}

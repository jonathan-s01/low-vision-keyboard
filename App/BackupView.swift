import KeyboardCore
import SwiftUI
import UniformTypeIdentifiers

struct BackupView: View {
    @Environment(AppModel.self) private var model
    @State private var choosingFile = false
    @State private var pending: BackupFile.RestoreResult?
    @State private var message: String?
    @State private var confirming = false

    var body: some View {
        Form {
            Section {
                NoticeRow(systemImage: "exclamationmark.triangle", title: "Keep the file private",
                          text: "The backup file holds all your settings, including your saved text, such as email addresses and phone numbers. Anyone who gets the file can read it. The file is not protected.")
                ShareLink(item: FileShare(name: BackupFile.fileName()) { [settings = model.settings] in
                    try BackupFile.export(settings)
                }, preview: SharePreview("Accessible Keyboard backup")) {
                    Label("Save a backup file", systemImage: "square.and.arrow.up").frame(minHeight: 44)
                }
            } header: {
                Text("Save")
            } footer: {
                Text("Includes themes, typing, speech, favourite emoji and saved text.")
            }

            Section {
                Text("Restoring replaces everything now in the app with what is in the file. You can undo the restore once, until you close the app.")
                Button { choosingFile = true } label: {
                    Label("Restore from a backup file", systemImage: "square.and.arrow.down").frame(minHeight: 44)
                }
                if model.canUndoRestore {
                    Button { model.undoRestore() } label: {
                        Label("Undo restore", systemImage: "arrow.uturn.backward").frame(minHeight: 44)
                    }
                }
            } header: {
                Text("Restore")
            }
        }
        .navigationTitle("Backup and restore")
        .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): check(url)
            case .failure: message = BackupFile.Failure.unreadable.message
            }
        }
        .confirmationDialog("Replace all your settings?", isPresented: $confirming, titleVisibility: .visible,
                            presenting: pending) { result in
            Button("Replace everything", role: .destructive) {
                model.applyRestore(result.settings)
                message = "Restored. Use Undo restore if this was a mistake."
                pending = nil
            }
            Button("Cancel", role: .cancel) { pending = nil }
        } message: { result in
            Text("The backup has \(result.settings.themes.count) themes and \(result.settings.savedText.count) saved texts. Everything you have now will be replaced."
                 + (result.notes.isEmpty ? "" : " " + result.notes.joined(separator: " ")))
        }
        .alert("Backup", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    private func check(_ url: URL) {
        do {
            pending = try BackupFile.restore(from: FileReading.read(url, limit: BackupFile.maxBytes))
            confirming = true
        } catch let failure as BackupFile.Failure {
            message = failure.message
        } catch FileReading.Failure.tooLarge {
            message = BackupFile.Failure.tooLarge.message
        } catch {
            message = BackupFile.Failure.unreadable.message
        }
    }
}

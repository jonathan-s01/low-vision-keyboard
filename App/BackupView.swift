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
                          text: "The backup file holds your settings and saved text, such as email addresses and phone numbers, and My words with any names from your contacts. Anyone who gets the file can read it. The file is not protected.")
                ShareLink(item: FileShare(name: BackupFile.fileName()) { [settings = model.settings] in
                    // A list that can't be read now is left out of the file, rather than saved as empty.
                    try BackupFile.export(settings,
                                          myWords: CustomWordsStore.shared()?.read().value,
                                          typoFixes: PersonalCorrectionsStore.shared()?.read().value)
                }, preview: SharePreview("Accessible Keyboard backup")) {
                    Label("Save a backup file", systemImage: "square.and.arrow.up").frame(minHeight: 44)
                }
            } header: {
                Text("Save")
            } footer: {
                Text("Includes themes, typing, speech, favourite emoji, saved text, My words, names from your contacts and My typo fixes. It does not include swipe practice. If My words or My typo fixes can't be read when you save, they are left out of the file.")
            }

            Section {
                Text("Restoring replaces your settings, saved text, My words, contact names and My typo fixes with what is in the file. A file without My words or typo fixes leaves yours as they are. Swipe practice is not changed. You can undo the restore once, until you close the app.")
                Button { choosingFile = true } label: {
                    Label("Restore from a backup file", systemImage: "square.and.arrow.down").frame(minHeight: 44)
                }
                if model.canUndoRestore {
                    Button {
                        let notes = model.undoRestore()
                        if !notes.isEmpty { message = notes.joined(separator: " ") }
                    } label: {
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
        .confirmationDialog("Replace your settings?", isPresented: $confirming, titleVisibility: .visible,
                            presenting: pending) { result in
            Button("Replace everything", role: .destructive) {
                let notes = model.applyRestore(result)
                message = "Restored. Use Undo restore if this was a mistake."
                    + (notes.isEmpty ? "" : " " + notes.joined(separator: " "))
                pending = nil
            }
            Button("Cancel", role: .cancel) { pending = nil }
        } message: { result in
            Text(BackupFile.confirmationText(for: result))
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

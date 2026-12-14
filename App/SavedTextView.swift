import KeyboardCore
import SwiftUI

struct PasswordWarning: View {
    var body: some View {
        NoticeRow(systemImage: "exclamationmark.triangle",
                  title: "Not for passwords",
                  text: "Saved text is stored on this phone without extra protection. Don't save passwords, bank details or other secrets here.")
    }
}

struct SavedTextView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigator.self) private var navigator

    var body: some View {
        let items = model.settings.savedText
        List {
            Section { PasswordWarning() }
            Section {
                Text("Each button on the keyboard's saved text page types its text. You can add an email address, a postal address or a phone number.")
                if items.isEmpty {
                    Text("Nothing saved yet.")
                }
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    NavigationLink(value: Destination.savedTextItem(item.id)) {
                        SavedTextRow(item: item)
                    }
                    .moveActions(canMoveUp: index > 0, canMoveDown: index < items.count - 1,
                                 removeTitle: "Delete",
                                 onUp: { model.moveSavedText(item.id, by: -1) },
                                 onDown: { model.moveSavedText(item.id, by: 1) },
                                 onRemove: { model.deleteSavedText(item.id) })
                }
                .onMove { model.moveSavedText(from: $0, to: $1) }
                .onDelete { offsets in
                    for index in offsets { model.deleteSavedText(items[index].id) }
                }
            }
            Section {
                Button {
                    navigator.path.append(.savedTextItem(model.addSavedText()))
                } label: {
                    Label("Add saved text", systemImage: "plus.circle").frame(minHeight: 44)
                }
            }
        }
        .navigationTitle("Saved text")
        .toolbar { if !items.isEmpty { EditButton() } }
    }
}

struct SavedTextRow: View {
    let item: SavedText

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if let emoji = item.emoji, !emoji.isEmpty {
                Text(emoji).font(.title)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name.isEmpty ? "No name" : item.name).font(.headline)
                Text(item.text.isEmpty ? "No text" : item.text)
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: 44, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct SavedTextEditView: View {
    let itemID: UUID
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var emojiText = ""
    @State private var confirmingDelete = false

    var body: some View {
        if let item = model.savedText(itemID) {
            form(item)
        } else {
            Text("This text was deleted.").padding().onAppear { dismiss() }
        }
    }

    private func form(_ item: SavedText) -> some View {
        let items = model.settings.savedText
        let index = items.firstIndex { $0.id == itemID } ?? 0
        let emojiProblem = EmojiCheck.problem(with: emojiText)
        return Form {
            Section { PasswordWarning() }
            Section {
                TextField("Short name, such as Home email", text: nameBinding, axis: .vertical)
                    .frame(minHeight: 44)
                    .accessibilityLabel("Name")
                if item.name.trimmingCharacters(in: .whitespaces).isEmpty {
                    Label("Give it a short name. The keyboard says the name out loud.",
                          systemImage: "exclamationmark.triangle")
                }
            } header: {
                Text("Name")
            }
            Section {
                TextField("The text to type", text: textBinding, axis: .vertical)
                    .lineLimit(3...)
                    .frame(minHeight: 88, alignment: .topLeading)
                    .accessibilityLabel("Text to type")
            } header: {
                Text("Text to type")
            }
            Section {
                EmojiTextField(text: $emojiText, label: "Emoji, optional")
                    .frame(minHeight: 56)
                if let emojiProblem {
                    Label(emojiProblem, systemImage: "exclamationmark.triangle")
                }
            } header: {
                Text("Emoji, optional")
            } footer: {
                Text("Tap the box, then use the globe key to switch to the emoji keyboard. Leave it empty for no emoji.")
            }
            Section {
                ReorderButtons(canMoveUp: index > 0, canMoveDown: index < items.count - 1,
                               removeTitle: "Delete",
                               onUp: { model.moveSavedText(itemID, by: -1) },
                               onDown: { model.moveSavedText(itemID, by: 1) },
                               onRemove: { confirmingDelete = true })
            } header: {
                Text("Order and delete")
            }
        }
        .navigationTitle(item.name.isEmpty ? "New saved text" : item.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { emojiText = item.emoji ?? "" }
        .onChange(of: emojiText) { _, text in
            if text.isEmpty {
                model.updateSavedText(itemID) { $0.emoji = nil }
            } else if EmojiCheck.isSingleEmoji(text) {
                model.updateSavedText(itemID) { $0.emoji = text }
            }
        }
        .onDisappear {
            // Drop an entry that was added and left empty.
            if let item = model.savedText(itemID), item.name.isEmpty, item.text.isEmpty {
                model.deleteSavedText(itemID)
            }
        }
        .confirmationDialog("Delete this saved text?", isPresented: $confirmingDelete,
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                model.deleteSavedText(itemID)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This can't be undone.")
        }
    }

    private var nameBinding: Binding<String> {
        Binding(get: { model.savedText(itemID)?.name ?? "" },
                set: { value in model.updateSavedText(itemID) { $0.name = value } })
    }

    private var textBinding: Binding<String> {
        Binding(get: { model.savedText(itemID)?.text ?? "" },
                set: { value in model.updateSavedText(itemID) { $0.text = value } })
    }
}

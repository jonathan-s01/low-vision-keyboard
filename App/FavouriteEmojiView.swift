import KeyboardCore
import SwiftUI

struct FavouriteEmojiView: View {
    @Environment(AppModel.self) private var model
    @State private var newEmoji = ""

    var body: some View {
        let emoji = model.settings.favoriteEmoji.emoji
        List {
            Section {
                Text("These \(FavoriteEmoji.capacity) emoji come first on the emoji keyboard. They stay in this order. The keyboard never moves them. Recent emoji have their own section after this one and never change this list.")
            }
            Section {
                // Emoji can repeat nowhere, so the emoji itself identifies a row.
                ForEach(Array(emoji.enumerated()), id: \.element) { slot, item in
                    HStack(spacing: 12) {
                        Text("Slot \(slot + 1)").font(.headline)
                        Text(item).font(.largeTitle)
                    }
                    .frame(minHeight: 44, alignment: .leading)
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)
                    .moveActions(name: item, index: slot, count: emoji.count) {
                        model.moveFavouriteEmoji(from: $0, to: $1)
                    }
                }
                .onMove { model.moveFavouriteEmoji(from: $0, to: $1) }
                .onDelete { offsets in
                    for index in offsets.sorted(by: >) { model.removeFavouriteEmoji(at: index) }
                }
                ForEach(emoji.count..<FavoriteEmoji.capacity, id: \.self) { slot in
                    Text("Slot \(slot + 1): empty")
                        .frame(minHeight: 44, alignment: .leading)
                        .moveDisabled(true)
                        .deleteDisabled(true)
                }
            } header: {
                Text("Your \(FavoriteEmoji.capacity) slots")
            } footer: {
                Text("Tap Edit to drag them into a new order or to remove one. With VoiceOver, use Move up and Move down in the actions menu.")
            }
            addSection(emoji)
        }
        .navigationTitle("Favourite emoji")
        .toolbar { if !emoji.isEmpty { EditButton() } }
    }

    private func addSection(_ emoji: [String]) -> some View {
        let full = emoji.count >= FavoriteEmoji.capacity
        let problem = EmojiCheck.problem(with: newEmoji)
            ?? (emoji.contains(newEmoji) ? "That emoji is already in your favourites." : nil)
        let canAdd = !full && !newEmoji.isEmpty && problem == nil
        return Section {
            if full {
                Text("All \(FavoriteEmoji.capacity) slots are full. Remove one to add another.")
            } else {
                Text("Tap the box, then switch to the emoji keyboard with the globe key on Apple's keyboard. Choose one emoji.")
                EmojiTextField(text: $newEmoji, label: "New favourite emoji")
                    .frame(minHeight: 56)
                if let problem {
                    Label(problem, systemImage: "exclamationmark.triangle")
                }
                Button {
                    if model.addFavouriteEmoji(newEmoji) { newEmoji = "" }
                } label: {
                    Label("Add to favourites", systemImage: "plus.circle").frame(minHeight: 44)
                }
                .disabled(!canAdd)
            }
        } header: {
            Text("Add an emoji")
        }
    }
}


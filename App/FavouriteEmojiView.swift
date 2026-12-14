import KeyboardCore
import SwiftUI

struct FavouriteEmojiView: View {
    @Environment(AppModel.self) private var model
    @State private var newEmoji = ""

    var body: some View {
        let emoji = model.settings.favoriteEmoji.emoji
        Form {
            Section {
                Text("These 10 emoji come first on the keyboard. They stay in this order. The keyboard never moves them.")
            }
            Section {
                ForEach(0..<FavoriteEmoji.capacity, id: \.self) { slot in
                    slotRow(slot, emoji: emoji)
                }
            } header: {
                Text("Your 10 slots")
            }
            addSection(emoji)
        }
        .navigationTitle("Favourite emoji")
    }

    @ViewBuilder
    private func slotRow(_ slot: Int, emoji: [String]) -> some View {
        if slot < emoji.count {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    Text("Slot \(slot + 1)").font(.headline)
                    Text(emoji[slot]).font(.largeTitle)
                }
                .accessibilityElement(children: .combine)
                .moveActions(canMoveUp: slot > 0, canMoveDown: slot < emoji.count - 1,
                             onUp: { model.moveFavouriteEmoji(from: slot, to: slot - 1) },
                             onDown: { model.moveFavouriteEmoji(from: slot, to: slot + 1) },
                             onRemove: { model.removeFavouriteEmoji(at: slot) })
                ReorderButtons(canMoveUp: slot > 0, canMoveDown: slot < emoji.count - 1,
                               onUp: { model.moveFavouriteEmoji(from: slot, to: slot - 1) },
                               onDown: { model.moveFavouriteEmoji(from: slot, to: slot + 1) },
                               onRemove: { model.removeFavouriteEmoji(at: slot) })
            }
            .padding(.vertical, 4)
        } else {
            Text("Slot \(slot + 1): empty")
                .frame(minHeight: 44, alignment: .leading)
        }
    }

    private func addSection(_ emoji: [String]) -> some View {
        let full = emoji.count >= FavoriteEmoji.capacity
        let problem = EmojiCheck.problem(with: newEmoji)
            ?? (emoji.contains(newEmoji) ? "That emoji is already in your favourites." : nil)
        let canAdd = !full && !newEmoji.isEmpty && problem == nil
        return Section {
            if full {
                Text("All 10 slots are full. Remove one to add another.")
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


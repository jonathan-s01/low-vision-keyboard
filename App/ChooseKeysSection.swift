import KeyboardCore
import SwiftUI

struct ChooseKeysSection: View {
    let session: EditorSession
    let context: KeyContext

    var body: some View {
        Section {
            Menu {
                if session.page == .emoji {
                    emojiMenu
                } else {
                    keysMenu
                }
            } label: {
                Label("Choose keys", systemImage: "square.grid.3x3")
                    .frame(minHeight: 44)
            }
            if let selector = session.selector {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Chosen: \(selector.title)").font(.headline)
                    Text(counts)
                }
                .accessibilityElement(children: .combine)
                Button("Clear choice", role: .cancel) { session.choose(nil) }
                    .frame(minHeight: 44)
            } else {
                Text("No keys chosen. Tap keys in the preview to choose them. Tap a chosen key again to unchoose it. Chosen keys have a thick black and white outline.")
            }
        } header: {
            Text("Which keys")
        } footer: {
            Text(session.page == .emoji
                 ? "The emoji keyboard's parts are chosen by tapping them. Individual emoji cannot be styled. Delete and the globe share their style with the other pages. Row and column styles do not reach the emoji keyboard."
                 : "Rows and columns are counted on the page shown above. Row and column styles depend on the letter layout. If you change the layout in Look, Size and layout, they may look different.")
        }
    }

    @ViewBuilder private var emojiMenu: some View {
        Button("All emoji keyboard parts") { session.choose(.keys(EmojiPart.allIDs)) }
        Button("Emoji cells: favourites, recent and others") {
            session.choose(.keys([EmojiPart.favourite.id, EmojiPart.recent.id, EmojiPart.cell.id]))
        }
        Button("Category buttons") {
            session.choose(.keys([EmojiPart.category.id, EmojiPart.categorySelected.id]))
        }
        Button("The keys I tapped") { session.chooseTapped() }
            .disabled(session.tapped.isEmpty)
    }

    @ViewBuilder private var keysMenu: some View {
        Group {
            Button("All keys") { session.choose(.all) }
            Menu("A row") {
                if context.showsNumberRow, session.page == .letters {
                    Button("Number row") { session.choose(.row(KeyboardGeometry.numberRowIndex)) }
                }
                ForEach(0..<KeyCatalog.rowCount(page: session.page, context: context), id: \.self) { row in
                    Button("Row \(row + 1)") { session.choose(.row(row)) }
                }
            }
            Menu("A column") {
                ForEach(0..<KeyCatalog.columnCount(page: session.page, context: context), id: \.self) { column in
                    Button("Column \(column + 1)") { session.choose(.column(column)) }
                }
            }
            Menu("Alternating rows") {
                Button("Rows 1, 3 and so on") { session.choose(.alternatingRows(odd: false)) }
                Button("Rows 2, 4 and so on") { session.choose(.alternatingRows(odd: true)) }
            }
            Menu("Alternating columns") {
                Button("Columns 1, 3 and so on") { session.choose(.alternatingColumns(odd: false)) }
                Button("Columns 2, 4 and so on") { session.choose(.alternatingColumns(odd: true)) }
            }
            Menu("Checkerboard") {
                Button("Checkerboard A, with the top left key") { session.choose(.checkerboard(odd: false)) }
                Button("Checkerboard B, the other keys") { session.choose(.checkerboard(odd: true)) }
            }
            Button("Vowels") { session.choose(.category(.vowel)) }
            Button("Consonants") { session.choose(.category(.consonant)) }
            Button("Numbers") { session.choose(.category(.number)) }
            Button("Punctuation") { session.choose(.category(.punctuation)) }
            Button("Action keys") { session.choose(.category(.action)) }
            Button("Return key as Go, Search, Send and so on") { session.choose(.actionReturn) }
            Button("Space bar") { session.choose(.category(.space)) }
            Button("The keys I tapped") { session.chooseTapped() }
                .disabled(session.tapped.isEmpty)
        }
    }

    private var counts: String {
        let here = session.selectedIDs(on: session.page, context: context).count
        let all = session.selectedCountOnAllPages(context: context)
        return "\(here) on the \(session.page.displayName.lowercased()) page, \(all) on all pages."
    }
}

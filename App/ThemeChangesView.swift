import KeyboardCore
import SwiftUI

/// The rules of a theme, on a page of their own. Later rules win over earlier ones.
/// Edit turns on reordering and deleting; the theme editor's Done only ever means leaving.
struct ThemeChangesView: View {
    let themeID: UUID
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let theme = model.theme(themeID) {
            list(theme)
        } else {
            Text("This theme was deleted.")
                .padding()
                .onAppear { dismiss() }
        }
    }

    private func list(_ theme: Theme) -> some View {
        List {
            Section {
                if theme.rules.isEmpty {
                    Text("No changes yet. Choose keys and change how they look.")
                }
                ForEach(Array(theme.rules.enumerated()), id: \.element.id) { index, rule in
                    row(rule, index: index, count: theme.rules.count)
                        .moveActions(name: rule.selector.title, index: index, count: theme.rules.count) { source, destination in
                            move(source, destination)
                        }
                }
                .onMove { move($0, $1) }
                .onDelete { offsets in
                    model.updateTheme(theme.id) { $0.rules.remove(atOffsets: offsets) }
                }
            } footer: {
                Text("Later changes win over earlier ones. Tap Edit to drag them into a new order or to delete one. With VoiceOver, use Move up and Move down in the actions menu. In the theme editor, Undo takes a change back.")
            }
        }
        .navigationTitle("Changes")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { if !theme.rules.isEmpty { EditButton() } }
    }

    private func move(_ source: IndexSet, _ destination: Int) {
        model.updateTheme(themeID) { $0.rules.move(fromOffsets: source, toOffset: destination) }
    }

    private func row(_ rule: StyleRule, index: Int, count: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(rule.selector.title).font(.headline)
            Text(StyleEditing.summary(of: rule.style))
            Text("Change \(index + 1) of \(count)").font(.footnote).foregroundStyle(.secondary)
        }
        .frame(minHeight: 44, alignment: .leading)
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

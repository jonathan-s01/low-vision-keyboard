import KeyboardCore
import SwiftUI

/// Lists the rules of a theme. Later rules win over earlier ones.
struct ChangesSection: View {
    let theme: Theme
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            if theme.rules.isEmpty {
                Text("No changes yet. Choose keys and change how they look.")
            }
            ForEach(Array(theme.rules.enumerated()), id: \.element.id) { index, rule in
                row(rule, index: index)
            }
            .onMove { source, destination in
                model.updateTheme(theme.id) { $0.rules.move(fromOffsets: source, toOffset: destination) }
            }
            .onDelete { offsets in
                model.updateTheme(theme.id) { $0.rules.remove(atOffsets: offsets) }
            }
        } header: {
            Text("Changes")
        } footer: {
            Text("Later changes win over earlier ones. Use the buttons to reorder, or tap Edit at the top and drag.")
        }
    }

    private func row(_ rule: StyleRule, index: Int) -> some View {
        let last = theme.rules.count - 1
        return VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(rule.selector.title).font(.headline)
                Text(StyleEditing.summary(of: rule.style))
                Text("Change \(index + 1) of \(last + 1)").font(.footnote).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .moveActions(canMoveUp: index > 0, canMoveDown: index < last, removeTitle: "Delete",
                         onUp: { move(index, by: -1) }, onDown: { move(index, by: 1) },
                         onRemove: { delete(rule.id) })
            ReorderButtons(canMoveUp: index > 0, canMoveDown: index < last, removeTitle: "Delete",
                           onUp: { move(index, by: -1) }, onDown: { move(index, by: 1) },
                           onRemove: { delete(rule.id) })
        }
        .padding(.vertical, 4)
    }

    private func move(_ index: Int, by offset: Int) {
        model.updateTheme(theme.id) { theme in
            let target = index + offset
            guard theme.rules.indices.contains(index), theme.rules.indices.contains(target) else { return }
            theme.rules.swapAt(index, target)
        }
    }

    private func delete(_ id: UUID) {
        model.updateTheme(theme.id) { $0.rules.removeAll { $0.id == id } }
    }
}

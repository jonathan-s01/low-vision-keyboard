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
            HStack {
                Text("Changes")
                Spacer()
                if theme.rules.count > 1 { ReorderToggle().textCase(nil) }
            }
        } footer: {
            Text("Later changes win over earlier ones. Tap Reorder to drag them into a new order. Swipe a change to delete it.")
        }
    }

    private func row(_ rule: StyleRule, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(rule.selector.title).font(.headline)
            Text(StyleEditing.summary(of: rule.style))
            Text("Change \(index + 1) of \(theme.rules.count)").font(.footnote).foregroundStyle(.secondary)
        }
        .frame(minHeight: 44, alignment: .leading)
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

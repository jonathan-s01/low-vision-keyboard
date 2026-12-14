import KeyboardCore
import SwiftUI

/// Warns about keys that are hard to read or find. It never stops a choice.
struct ReadabilitySection: View {
    let theme: Theme
    let context: KeyContext
    @Environment(AppModel.self) private var model

    var body: some View {
        let issues = StyleEditing.issues(in: theme, context: context)
        let fix = StyleEditing.fixedTextColour(theme, context: context)
        let hidden = StyleEditing.findabilityIssues(in: theme, context: context)
        Section {
            if issues.isEmpty {
                Label("Text on every key has contrast of 7 to 1 or more.", systemImage: "checkmark.circle")
            } else {
                Label(issues.count == 1 ? "1 key has text that is hard to read."
                      : "\(issues.count) keys have text that is hard to read.",
                      systemImage: "exclamationmark.triangle")
                    .font(.headline)
                Text("Contrast of 7 to 1 or more is easy to read. You can keep your colours. This is only a warning.")
                DisclosureGroup("Show these keys") {
                    ForEach(issues) { issue in
                        Text(issue.description).padding(.vertical, 2)
                    }
                }
                .frame(minHeight: 44)
                Button {
                    model.updateTheme(theme.id) { StyleEditing.fixTextColour(in: &$0, context: context) }
                } label: {
                    Label("Fix text colour", systemImage: "wand.and.stars").frame(minHeight: 44)
                }
                Text("Sets black or white text on these keys, whichever reads better. You can undo it.")
                    .font(.footnote).foregroundStyle(.secondary)
                if !fix.remaining.isEmpty {
                    Label("Black or white text can't reach 7 to 1 on \(fix.remaining.count) of these keys, because their key colour is a mid tone. To fix that, make the key colour lighter or darker.",
                          systemImage: "info.circle")
                }
            }
        } header: {
            Text("Readability, all pages")
        }

        Section {
            if hidden.isEmpty {
                Label("Every key stands out from the keyboard background by 3 to 1 or more.",
                      systemImage: "checkmark.circle")
            } else {
                Label(hidden.count == 1 ? "1 key may be hard to find." : "\(hidden.count) keys may be hard to find.",
                      systemImage: "exclamationmark.triangle")
                    .font(.headline)
                Text("Both the key colour and the border are close to the keyboard background. A border width above 0 and a stronger border colour help. You can keep your colours.")
                DisclosureGroup("Show these keys") {
                    ForEach(hidden) { issue in
                        Text(issue.findDescription).padding(.vertical, 2)
                    }
                }
                .frame(minHeight: 44)
            }
        } header: {
            Text("Finding keys, all pages")
        }
    }
}

struct KeyboardBackgroundSection: View {
    let theme: Theme
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            ColorEditorRow(title: "Keyboard background", color: theme.keyboardBackground,
                           supportsOpacity: false) { colour in
                model.updateTheme(theme.id, coalescing: "keyboardBackground") { $0.keyboardBackground = colour }
            }
        } header: {
            Text("Keyboard background")
        }
    }
}

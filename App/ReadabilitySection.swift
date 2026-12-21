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
            SettingSlider(title: "Space between keys",
                          valueText: theme.keySpacing == 0 ? "No space" : "\(Int(theme.keySpacing)) points",
                          detail: "Used by this theme only, on every page.",
                          value: Binding(get: { theme.keySpacing },
                                         set: { value in
                                             model.updateTheme(theme.id, coalescing: "keySpacing") { $0.keySpacing = value }
                                         }),
                          range: Theme.keySpacingRange, step: 1,
                          onEditing: { $0 ? model.beginGesture() : model.endGesture() })
        } header: {
            Text("Keyboard background and spacing")
        }
        numberRowSection
    }

    private var numberRowSection: some View {
        let divider = theme.numberRowDivider
        return Section {
            SettingSlider(title: "Gap under the number row",
                          valueText: theme.numberRowGap == 0 ? "No extra gap" : "\(Int(theme.numberRowGap)) points",
                          value: Binding(get: { theme.numberRowGap },
                                         set: { value in
                                             model.updateTheme(theme.id, coalescing: "numberRowGap") { $0.numberRowGap = value }
                                         }),
                          range: 0...30, step: 1,
                          onEditing: { $0 ? model.beginGesture() : model.endGesture() })
            Toggle("Line between the number row and the letters", isOn: Binding(
                get: { divider.isOn },
                set: { value in model.updateTheme(theme.id) { $0.numberRowDivider.isOn = value } }))
                .frame(minHeight: 44)
            if divider.isOn {
                ColorEditorRow(title: "Line colour", color: divider.color ?? theme.base.text,
                               supportsOpacity: false) { colour in
                    model.updateTheme(theme.id, coalescing: "numberRowDividerColor") { $0.numberRowDivider.color = colour }
                }
                SettingSlider(title: "Line thickness",
                              valueText: "\(Int(divider.thickness)) points",
                              detail: "A line can't be thicker than the gap.",
                              value: Binding(get: { divider.thickness },
                                             set: { value in
                                                 model.updateTheme(theme.id, coalescing: "numberRowDividerThickness") {
                                                     $0.numberRowDivider.thickness = value
                                                 }
                                             }),
                              range: 1...8, step: 1,
                              onEditing: { $0 ? model.beginGesture() : model.endGesture() })
            }
        } header: {
            Text("Number row")
        } footer: {
            Text("This only shows when the extra row of numbers is on in Look, Size and layout.")
        }
    }
}

/// How big the bubble above a pressed key is, for the whole theme. Chosen keys can scale it
/// in the Bubble part of their own style.
struct BubbleSizeSection: View {
    let theme: Theme
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            Picker("Bubble size, whole theme", selection: Binding(
                get: { theme.bubbleSize },
                set: { value in model.updateTheme(theme.id) { $0.bubbleSize = value } })) {
                ForEach(KeyPopupSize.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            .frame(minHeight: 44)
            Text(theme.bubbleSize == .huge
                 ? "Huge is about three keys wide and most of the keyboard high. It appears beside your finger so it never hides the key you are pressing."
                 : "The bubble appears above the key. On the top row it may draw over the large preview strip. If the size doesn't fit above a key, the largest size that does is used.")
                .font(.footnote).foregroundStyle(.secondary)
        } header: {
            Text("Bubble, whole theme")
        } footer: {
            Text("The bubble is the large copy of a key that appears while you press it. Turn it on or off in Look, Size and layout. To change one group of keys, choose them above, then use the Bubble part of their style.")
        }
    }
}

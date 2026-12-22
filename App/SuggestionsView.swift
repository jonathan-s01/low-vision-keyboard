import KeyboardCore
import SwiftUI

/// Word suggestions in the preview strip: on or off, and how they look.
struct SuggestionsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var textBinding: Binding<RGBAColor?> { model.binding(\.suggestions.textColor) }
    private var backgroundBinding: Binding<RGBAColor?> { model.binding(\.suggestions.backgroundColor) }
    private var options: SuggestionSettings { model.settings.suggestions }
    private var theme: Theme { model.settings.activeTheme }

    var body: some View {
        Form {
            Section {
                SettingToggle(title: "Suggest words",
                              detail: "Shows words in the large strip above the keys while you type with taps. Tap one to finish the word and add a space. Delete straight after brings back what you typed. Not shown in password, email, web address or number fields, or where autocorrect is off.",
                              isOn: model.binding(\.suggestions.enabled))
            } header: {
                Text("Word suggestions")
            }

            if options.enabled {
                Section {
                    SuggestionPreview(options: options, theme: theme)
                } header: {
                    Text("Preview")
                }

                Section {
                    Picker("Words shown", selection: model.binding(\.suggestions.count)) {
                        ForEach(Array(SuggestionSettings.counts), id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .frame(minHeight: 44)
                    Text("With fewer words, each button is wider and its text is larger.")
                        .font(.footnote).foregroundStyle(.secondary)
                    SettingToggle(title: "Suggest the next word",
                                  detail: "After a space, shows words that often come next.",
                                  isOn: model.binding(\.suggestions.suggestsNextWords))
                } header: {
                    Text("What they show")
                }

                Section {
                    SettingSlider(title: "Text size",
                                  valueText: "\(Int(options.textSize)) points",
                                  detail: "Long words shrink to fit. Text can't be taller than the strip.",
                                  value: model.binding(\.suggestions.textSize),
                                  range: SuggestionSettings.sizeRange, step: 1)
                    Picker("Font", selection: model.binding(\.suggestions.font)) {
                        ForEach(SuggestionFont.allCases, id: \.self) { Text($0.displayName).tag($0) }
                    }
                    .frame(minHeight: 44)
                    SettingToggle(title: "Bold", isOn: model.binding(\.suggestions.bold))
                    Text("Bold Text in iOS Settings makes it bold too, as it does for the keys.")
                        .font(.footnote).foregroundStyle(.secondary)
                } header: {
                    Text("Text")
                }

                Section {
                    ColorEditorRow(title: "Text colour", color: textColor) { colour in
                        textBinding.wrappedValue = colour
                    }
                    ColorEditorRow(title: "Button background", color: backgroundColor) { colour in
                        backgroundBinding.wrappedValue = colour
                    }
                    Label(ContrastWords.describe(ratio), systemImage: ContrastWords.symbol(ratio))
                        .font(.footnote)
                        .accessibilityLabel("Contrast of the words on their buttons. \(ContrastWords.describe(ratio))")
                    if ratio < ContrastWords.goal {
                        Text("Hard to read for some people. Aim for 7 to 1 or more.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    if options.textColor != nil || options.backgroundColor != nil {
                        Button("Use the theme's colours") {
                            textBinding.wrappedValue = nil
                            backgroundBinding.wrappedValue = nil
                        }
                        .frame(minHeight: 44)
                    }
                } header: {
                    Text("Colours")
                } footer: {
                    Text("Until you choose, the buttons use the colours of the theme in use.")
                }
            }
        }
        .navigationTitle("Word suggestions")
    }

    private var textColor: RGBAColor { options.textColor ?? theme.base.text }
    private var backgroundColor: RGBAColor { options.backgroundColor ?? theme.base.background }

    private var ratio: Double {
        let fill = backgroundColor.composited(over: theme.keyboardBackground)
        return textColor.composited(over: fill).contrastRatio(with: fill)
    }
}

extension SuggestionFont {
    var displayName: String {
        switch self {
        case .system: "System"
        case .rounded: "Rounded"
        case .serif: "Serif"
        case .monospaced: "Monospaced"
        }
    }

    var design: Font.Design {
        switch self {
        case .system: .default
        case .rounded: .rounded
        case .serif: .serif
        case .monospaced: .monospaced
        }
    }
}

/// What the strip will look like, drawn at the strip's own size.
private struct SuggestionPreview: View {
    let options: SuggestionSettings
    let theme: Theme

    private static let samples = ["the", "there", "then"]
    private static let height = 52.0

    var body: some View {
        let shown = Array(Self.samples.prefix(options.clamped.count))
        let style = theme.base
        HStack(spacing: 6) {
            ForEach(shown, id: \.self) { word in
                Text(word)
                    .font(.system(size: options.fontSize(buttonHeight: Self.height),
                                  weight: options.usesBold(systemBoldText: false) ? .bold : .regular,
                                  design: options.font.design))
                    .minimumScaleFactor(0.2)
                    .lineLimit(1)
                    .foregroundStyle(Color(options.textColor ?? style.text))
                    .frame(maxWidth: .infinity, minHeight: Self.height)
                    .background(Color(options.backgroundColor ?? style.background),
                                in: RoundedRectangle(cornerRadius: style.cornerRadius))
                    .overlay(RoundedRectangle(cornerRadius: style.cornerRadius)
                        .stroke(Color(style.border), lineWidth: style.borderWidth))
            }
        }
        .padding(8)
        .background(Color(theme.keyboardBackground))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of the suggestions: \(shown.joined(separator: ", "))")
    }
}

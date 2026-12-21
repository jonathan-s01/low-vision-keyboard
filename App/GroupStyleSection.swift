import KeyboardCore
import SwiftUI

/// Edits the look of the chosen keys.
struct GroupStyleSection: View {
    let theme: Theme
    let selector: KeySelector
    let context: KeyContext
    @Environment(AppModel.self) private var model

    private var values: GroupValues {
        GroupValues(selector: selector, theme: theme, context: context)
    }

    var body: some View {
        styleSection
        bubbleSection
    }

    @ViewBuilder private var bubbleSection: some View {
        if !values.isEmpty {
            Section {
                colourRow("Bubble colour", \.effectiveBubbleBackground, key: "bubbleBackground") { KeyStyle(bubbleBackground: $0) }
                colourRow("Bubble border colour", \.effectiveBubbleBorder, key: "bubbleBorder") { KeyStyle(bubbleBorder: $0) }
                colourRow("Bubble text colour", \.effectiveBubbleText, key: "bubbleText") { KeyStyle(bubbleText: $0) }
                slider("Bubble size for these keys", \.effectiveBubbleScale, range: 0.5...2, step: 0.05, key: "bubbleScale",
                       text: { "\(Int(($0 * 100).rounded())) percent of the theme's bubble size" },
                       patch: { KeyStyle(bubbleScale: $0) })
            } header: {
                Text("Bubble for \(selector.title)")
            } footer: {
                Text("The bubble is the large copy of a key that appears above it while you press it. Turn it on in Look, Size and layout. The size for the whole theme is set in the Bubble section below.")
            }
        }
    }

    private var styleSection: some View {
        let values = values
        return Section {
            if values.isEmpty {
                Text("No keys match this choice. Choose other keys.")
            } else {
                colourRow("Key colour", \.background, key: "background") { KeyStyle(background: $0) }
                colourRow("Border colour", \.border, key: "border") { KeyStyle(border: $0) }
                slider("Border width", \.borderWidth, range: 0...8, step: 0.5, key: "borderWidth",
                       text: { $0 == 0 ? "No border" : "\(format($0)) points" },
                       patch: { KeyStyle(borderWidth: $0) })
                colourRow("Text colour", \.text, key: "text") { KeyStyle(text: $0) }
                if let worst = lowestContrast(values) {
                    Label(ContrastWords.describe(worst), systemImage: ContrastWords.symbol(worst))
                        .accessibilityLabel("Lowest contrast in these keys. \(ContrastWords.describe(worst))")
                }
                weightPicker(values)
                slider("Label size", \.fontScale, range: 0.6...1.6, step: 0.05, key: "fontScale",
                       text: { "\(Int(($0 * 100).rounded())) percent" },
                       patch: { KeyStyle(fontScale: $0) })
                slider("Corner roundness", \.cornerRadius, range: 0...30, step: 1, key: "cornerRadius",
                       text: { $0 == 0 ? "Square corners" : "\(format($0)) points" },
                       patch: { KeyStyle(cornerRadius: $0) })
            }
        } header: {
            Text("Style for \(selector.title)")
        } footer: {
            Text("Changes apply to every chosen key, on every page.")
        }
    }

    private func format(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }

    private func lowestContrast(_ values: GroupValues) -> Double? {
        values.styles.map { StyleEditing.textContrast($0, in: theme) }.min()
    }

    private func apply(_ patch: KeyStyle, key: String) {
        model.updateTheme(theme.id, coalescing: "\(selector.title).\(key)") {
            StyleEditing.apply(patch, to: selector, in: &$0)
        }
    }

    private func colourRow(_ title: String, _ keyPath: KeyPath<ResolvedKeyStyle, RGBAColor>, key: String,
                           patch: @escaping (RGBAColor) -> KeyStyle) -> some View {
        let values = values
        let common = values.common(keyPath)
        return ColorEditorRow(title: title, color: common ?? values.first(keyPath) ?? .black,
                              isMixed: common == nil) { apply(patch($0), key: key) }
    }

    private func slider(_ title: String, _ keyPath: KeyPath<ResolvedKeyStyle, Double>,
                        range: ClosedRange<Double>, step: Double, key: String,
                        text: (Double) -> String, patch: @escaping (Double) -> KeyStyle) -> some View {
        let values = values
        let common = values.common(keyPath)
        let shown = common ?? values.first(keyPath) ?? range.lowerBound
        return SettingSlider(
            title: title, valueText: common == nil ? "Mixed" : text(shown),
            value: Binding(get: { shown }, set: { apply(patch($0), key: key) }),
            range: range, step: step,
            onEditing: { $0 ? model.beginGesture() : model.endGesture() })
    }

    private func weightPicker(_ values: GroupValues) -> some View {
        let common = values.common(\.fontWeight)
        return Picker("Font weight", selection: Binding<KeyFontWeight?>(
            get: { common },
            set: { if let weight = $0 { apply(KeyStyle(fontWeight: weight), key: "weight") } })) {
            if common == nil { Text("Mixed").tag(KeyFontWeight?.none) }
            ForEach(KeyFontWeight.allCases, id: \.self) { Text($0.displayName).tag(Optional($0)) }
        }
        .frame(minHeight: 44)
    }
}

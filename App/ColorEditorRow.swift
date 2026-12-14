import KeyboardCore
import SwiftUI

/// Picks a colour with the system picker or a hex code.
struct ColorEditorRow: View {
    let title: String
    let color: RGBAColor
    var isMixed = false
    var supportsOpacity = true
    let onChange: (RGBAColor) -> Void

    @State private var hex = ""
    @State private var error: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ColorPicker(selection: pickerBinding, supportsOpacity: supportsOpacity) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    Text(isMixed ? "Mixed" : color.hexString)
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .frame(minHeight: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text("Hex code").font(.footnote).foregroundStyle(.secondary)
                TextField(isMixed ? "Mixed" : "For example #FFCC00", text: $hex)
                    .font(.body.monospaced())
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .focused($focused)
                    .submitLabel(.done)
                    .frame(minHeight: 44)
                    .accessibilityLabel("\(title), hex code")
                    .onSubmit(checkHex)
                    .onChange(of: hex) { _, text in applyIfValid(text) }
                    .onChange(of: focused) { _, isFocused in if !isFocused { checkHex() } }
            }
            if let error {
                Label(error, systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .accessibilityLabel("Problem. \(error)")
            }
        }
        .onAppear { hex = isMixed ? "" : color.hexString }
        .onChange(of: color) { _, new in
            if !focused { hex = isMixed ? "" : new.hexString }
        }
        .onChange(of: isMixed) { _, mixed in
            if !focused { hex = mixed ? "" : color.hexString }
        }
    }

    private var pickerBinding: Binding<Color> {
        Binding(
            get: { Color(color) },
            set: { picked in
                var new = RGBAColor(picked)
                if !supportsOpacity { new.alpha = 1 }
                guard new.hexString != color.hexString || isMixed else { return }
                error = nil
                onChange(new)
            })
    }

    private func applyIfValid(_ text: String) {
        guard let new = RGBAColor(hex: text.trimmingCharacters(in: .whitespaces)) else { return }
        if !supportsOpacity && text.filter(\.isHexDigit).count == 8 { return }
        error = nil
        if new.hexString != color.hexString || isMixed { onChange(new) }
    }

    /// Explains a problem once the person has finished typing.
    private func checkHex() {
        let text = hex.trimmingCharacters(in: .whitespaces)
        if text.isEmpty {
            hex = isMixed ? "" : color.hexString
            error = nil
            return
        }
        let digits = text.hasPrefix("#") ? String(text.dropFirst()) : text
        if digits.contains(where: { !$0.isHexDigit }) {
            error = "Use only the digits 0 to 9 and the letters A to F."
        } else if !supportsOpacity && digits.count != 6 {
            error = "Type 6 digits, like #FFCC00. This colour can't be see-through."
        } else if digits.count != 6 && digits.count != 8 {
            error = "Type 6 digits, like #FFCC00. That is 2 for red, 2 for green and 2 for blue. You can add 2 more for see-through."
        } else {
            error = nil
        }
    }
}

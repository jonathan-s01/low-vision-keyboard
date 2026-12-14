import SwiftUI

struct SettingToggle: View {
    let title: String
    var detail: String?
    var needsFullAccess = false
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                if let detail {
                    Text(detail).font(.footnote).foregroundStyle(.secondary)
                }
                if needsFullAccess {
                    Label("Needs Full Access", systemImage: "key")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .frame(minHeight: 44)
    }
}

/// A slider that shows its value in words.
struct SettingSlider: View {
    let title: String
    let valueText: String
    var detail: String?
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    var onEditing: (Bool) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
            Text(valueText).font(.headline)
            if let detail {
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                nudge("minus", "Decrease \(title)", by: -step)
                Slider(value: $value, in: range, step: step, onEditingChanged: onEditing)
                    .accessibilityLabel(title)
                    .accessibilityValue(valueText)
                nudge("plus", "Increase \(title)", by: step)
            }
        }
        .padding(.vertical, 4)
    }
}

extension SettingSlider {
    private func nudge(_ symbol: String, _ label: String, by amount: Double) -> some View {
        Button {
            value = min(max(value + amount, range.lowerBound), range.upperBound)
        } label: {
            Image(systemName: symbol)
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .accessibilityLabel(label)
    }
}

/// An icon with plain text, for notices and warnings.
struct NoticeRow: View {
    let systemImage: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: systemImage)
                .font(.title2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(text)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Move up, move down and remove, as buttons that stack when there is no room.
struct ReorderButtons: View {
    var canMoveUp: Bool
    var canMoveDown: Bool
    var removeTitle = "Remove"
    var onUp: () -> Void
    var onDown: () -> Void
    var onRemove: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack { buttons }
            VStack(alignment: .leading) { buttons }
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }

    @ViewBuilder private var buttons: some View {
        Button(action: onUp) { Label("Move up", systemImage: "arrow.up") }
            .disabled(!canMoveUp)
        Button(action: onDown) { Label("Move down", systemImage: "arrow.down") }
            .disabled(!canMoveDown)
        Button(role: .destructive, action: onRemove) { Label(removeTitle, systemImage: "trash") }
    }
}

extension View {
    /// The same moves as the buttons, for VoiceOver's actions menu.
    func moveActions(canMoveUp: Bool, canMoveDown: Bool, removeTitle: String = "Remove",
                     onUp: @escaping () -> Void, onDown: @escaping () -> Void,
                     onRemove: @escaping () -> Void) -> some View {
        accessibilityAction(named: "Move up") { if canMoveUp { onUp() } }
            .accessibilityAction(named: "Move down") { if canMoveDown { onDown() } }
            .accessibilityAction(named: removeTitle, onRemove)
    }
}

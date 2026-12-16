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

/// Turns reordering on and off for the list it sits in. It says what it does, unlike a bare Edit
/// button, and it is separate from a screen's own Done button. While it is on, each row shows a
/// handle to drag, and VoiceOver offers Move up, Move down and drag in the actions menu. Swiping a
/// row to delete keeps working.
struct ReorderToggle: View {
    @Environment(\.editMode) private var editMode

    private var isOn: Bool { editMode?.wrappedValue.isEditing == true }

    var body: some View {
        Button(isOn ? "Stop reordering" : "Reorder") {
            withAnimation { editMode?.wrappedValue = isOn ? .inactive : .active }
        }
        .accessibilityHint(isOn ? "Hides the handles" : "Shows handles to drag rows into a new order. VoiceOver adds Move up and Move down actions.")
    }
}

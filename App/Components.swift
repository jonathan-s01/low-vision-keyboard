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

/// Sentence for a time setting, such as "0.25 seconds".
func seconds(_ value: Double) -> String {
    String(format: "%.2f seconds", value)
}

/// Says something through VoiceOver. Does nothing when VoiceOver is off.
@MainActor
func announce(_ message: String) {
    AccessibilityNotification.Announcement(message).post()
}

/// Where `Array.move(fromOffsets:toOffset:)` must put a row to move it one place up (-1) or down (1).
func insertionPoint(from index: Int, by step: Int) -> Int {
    step < 0 ? index - 1 : index + 2
}

extension View {
    /// Move up and Move down in VoiceOver's actions menu, for a row in a list that can be reordered.
    /// `move` gets the insertion point for `Array.move(fromOffsets:toOffset:)`. The announcement
    /// names the row and its new place.
    func moveActions(name: String, index: Int, count: Int, move: @escaping (IndexSet, Int) -> Void) -> some View {
        accessibilityActions {
            if index > 0 {
                Button("Move up") {
                    move(IndexSet(integer: index), insertionPoint(from: index, by: -1))
                    announce("\(name) moved up. Now \(index) of \(count).")
                }
            }
            if index < count - 1 {
                Button("Move down") {
                    move(IndexSet(integer: index), insertionPoint(from: index, by: 1))
                    announce("\(name) moved down. Now \(index + 2) of \(count).")
                }
            }
        }
    }
}

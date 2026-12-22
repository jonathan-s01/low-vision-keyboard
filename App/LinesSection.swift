import KeyboardCore
import SwiftUI

/// Lines between rows and between keys: simple choices first, the detail behind "Choose lines".
struct LinesSection: View {
    let theme: Theme
    let context: KeyContext
    @Environment(AppModel.self) private var model

    var body: some View {
        let lines = theme.lines
        Section {
            ForEach([KeyLines.Preset.none, .underNumberRow, .everyRow, .grid], id: \.self) { preset in
                presetRow(preset, current: lines.preset)
            }
            if lines.preset == .custom {
                presetRow(.custom, current: .custom)
            }
            NavigationLink {
                ChooseLinesView(themeID: theme.id)
            } label: {
                Text("Choose lines").frame(minHeight: 44)
            }
            .accessibilityHint("Pick which rows and keys get lines.")
            if !lines.isEmpty {
                ColorEditorRow(title: "Line colour", color: lines.color ?? theme.base.text,
                               supportsOpacity: false) { colour in
                    model.updateTheme(theme.id, coalescing: "linesColor") { $0.lines.color = colour }
                }
                Button("Use the keys' text colour") {
                    model.updateTheme(theme.id) { $0.lines.color = nil }
                }
                .frame(minHeight: 44)
                .disabled(lines.color == nil)
                if let warning = LinesChoices.contrastWarning(for: theme) {
                    Label(warning, systemImage: "exclamationmark.triangle")
                        .accessibilityLabel("Warning. \(warning)")
                }
                SettingSlider(title: "Line thickness", valueText: "\(Int(lines.thickness)) points",
                              detail: "Lines sit in the space between keys. They never cover a key.",
                              value: Binding(get: { lines.thickness },
                                             set: { value in
                                                 model.updateTheme(theme.id, coalescing: "linesThickness") {
                                                     $0.lines.thickness = value
                                                 }
                                             }),
                              range: KeyLines.thicknessRange, step: 1,
                              onEditing: { $0 ? model.beginGesture() : model.endGesture() })
                if let note = LinesChoices.widenedNote(for: theme) {
                    Label(note, systemImage: "info.circle")
                }
            }
        } header: {
            Text("Lines")
        } footer: {
            Text("Lines go between rows, between keys, or both. They show in the preview above and on every page that has the rows.")
        }
    }

    private func presetRow(_ preset: KeyLines.Preset, current: KeyLines.Preset) -> some View {
        Button {
            model.updateTheme(theme.id) { $0.lines.apply(preset) }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(LinesChoices.name(preset)).foregroundStyle(.primary)
                    Text(LinesChoices.detail(preset)).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                if preset == current { Image(systemName: "checkmark").accessibilityHidden(true) }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(preset == current ? [.isSelected] : [])
    }
}

/// Every gap between rows and every row's key lines, one by one.
struct ChooseLinesView: View {
    let themeID: UUID
    @Environment(AppModel.self) private var model

    var body: some View {
        if let theme = model.theme(themeID) {
            let typing = model.settings.typing
            let context = KeyContext(typing)
            let lines = theme.lines
            Form {
                Section {
                    KeyPreview(theme: theme,
                               layout: KeyCatalog.layout(page: .letters, context: context) ?? .letters,
                               lettersLayout: KeyCatalog.layout(page: .letters, context: context) ?? .letters,
                               spacing: theme.effectiveKeySpacing,
                               showsNumberRow: typing.showsNumberRow, labelCase: typing.labelCase,
                               interactive: false)
                        .frame(height: 160)
                        .accessibilityHidden(true)
                } footer: {
                    Text("Rows are counted on each page. A page with fewer rows only shows the lines it has.")
                }
                Section {
                    Toggle("Between every row", isOn: Binding(
                        get: { lines.allRowGaps },
                        set: { value in model.updateTheme(theme.id) { $0.lines.allRowGaps = value } }))
                        .frame(minHeight: 44)
                    if !lines.allRowGaps {
                        ForEach(LinesChoices.gapChoices(context: context)) { choice in
                            Toggle(choice.title, isOn: Binding(
                                get: { lines.rowGaps.contains(choice.row) },
                                set: { value in
                                    model.updateTheme(theme.id) {
                                        if value { $0.lines.rowGaps.insert(choice.row) } else { $0.lines.rowGaps.remove(choice.row) }
                                    }
                                }))
                                .frame(minHeight: 44)
                        }
                    }
                } header: {
                    Text("Lines between rows")
                }
                Section {
                    Picker("Lines between keys", selection: Binding(
                        get: { lines.columns },
                        set: { value in model.updateTheme(theme.id) { $0.lines.columns = value } })) {
                        Text("None").tag(KeyLines.ColumnMode.none)
                        Text("In every row").tag(KeyLines.ColumnMode.all)
                        Text("Only in chosen rows").tag(KeyLines.ColumnMode.chosenRows)
                    }
                    .pickerStyle(.menu)
                    .frame(minHeight: 44)
                    if lines.columns == .chosenRows {
                        ForEach(LinesChoices.rowChoices(context: context)) { choice in
                            Toggle(choice.title, isOn: Binding(
                                get: { lines.columnRows.contains(choice.row) },
                                set: { value in
                                    model.updateTheme(theme.id) {
                                        if value { $0.lines.columnRows.insert(choice.row) } else { $0.lines.columnRows.remove(choice.row) }
                                    }
                                }))
                                .frame(minHeight: 44)
                        }
                    }
                } header: {
                    Text("Lines between keys")
                } footer: {
                    Text("Row lines and key lines together make a grid.")
                }
                if let note = LinesChoices.widenedNote(for: theme) {
                    Section { Label(note, systemImage: "info.circle") }
                }
            }
            .navigationTitle("Choose lines")
            .navigationBarTitleDisplayMode(.inline)
        } else {
            Text("This theme was deleted.").padding()
        }
    }
}

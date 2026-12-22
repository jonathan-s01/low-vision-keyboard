import KeyboardCore
import SwiftUI
import UIKit

/// Where a key is on the page being edited.
private struct KeyRef: Identifiable, Hashable {
    let row: Int
    let index: Int
    var id: String { "\(row).\(index)" }
}

/// Which row the add key sheet adds to.
private struct RowRef: Identifiable, Hashable {
    let row: Int
    var id: Int { row }
}

private func widthText(_ width: Double) -> String {
    width == width.rounded() ? String(Int(width)) : String(format: "%g", (width * 100).rounded() / 100)
}

/// How VoiceOver names a key, such as "Key Q" or "Key delete".
private func keyName(_ key: Key) -> String {
    if case .character(let text) = key.action, text.count == 1, text.first?.isLetter == true {
        return text.uppercased()
    }
    return key.spokenName
}

/// Choose which keys appear on each page, row by row.
struct CustomLayoutView: View {
    @Environment(AppModel.self) private var model
    @State private var page = KeyboardPage.letters
    @State private var editing: KeyRef?
    @State private var adding: RowRef?
    @State private var movingKey: KeyRef?
    @State private var removingRow: Int?
    @State private var confirmingReset = false

    private var custom: CustomLayouts { model.settings.typing.customLayouts }
    private var rows: [[Key]] { custom[page] }
    private var issues: [LayoutIssue] { custom.issues(for: page) }

    var body: some View {
        List {
            introSection
            previewSection
            if !issues.isEmpty { issuesSection }
            ForEach(Array(rows.enumerated()), id: \.offset) { row, keys in
                rowSection(row: row, keys: keys)
            }
            Section {
                Button {
                    change { LayoutEditing.addRow(to: &$0) }
                    announce("Row \(rows.count + 1) added. Add keys to it.")
                } label: {
                    Label("Add a row", systemImage: "plus")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .disabled(rows.count >= LayoutRules.maxRows)
                if rows.count >= LayoutRules.maxRows {
                    Text("A page can have up to \(LayoutRules.maxRows) rows.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            if rows.count > 1 { reorderRowsSection }
            Section {
                Button(role: .destructive) {
                    confirmingReset = true
                } label: {
                    Text("Reset this page to QWERTY").frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
            } footer: {
                Text("Puts back the standard \(page.displayName.lowercased()) page. Your other pages are not changed.")
            }
        }
        .navigationTitle("Customize layout")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
        .sheet(item: $editing) { ref in
            KeyEditorView(page: page, ref: ref)
        }
        .sheet(item: $adding) { ref in
            AddKeyView(page: page, row: ref.row)
        }
        .confirmationDialog("Move this key to which row?", isPresented: Binding(
            get: { movingKey != nil }, set: { if !$0 { movingKey = nil } }), titleVisibility: .visible,
                            presenting: movingKey) { ref in
            ForEach(rows.indices.filter { $0 != ref.row }, id: \.self) { target in
                Button("Row \(target + 1), \(rows[target].count) keys") { moveKey(ref, toRow: target) }
            }
        }
        .confirmationDialog("Remove this row and its keys?", isPresented: Binding(
            get: { removingRow != nil }, set: { if !$0 { removingRow = nil } }), titleVisibility: .visible,
                            presenting: removingRow) { row in
            Button("Remove row \(row + 1)", role: .destructive) {
                change { LayoutEditing.removeRow(from: &$0, at: row) }
                announce("Row \(row + 1) removed.")
            }
        }
        .confirmationDialog("Reset the \(page.displayName.lowercased()) page to QWERTY?",
                            isPresented: $confirmingReset, titleVisibility: .visible) {
            Button("Reset this page", role: .destructive) {
                change { $0 = LayoutRules.standardRows(for: page) }
                announce("\(page.displayName) page reset.")
            }
        } message: {
            Text("Keys you added or moved on this page are lost.")
        }
        .onChange(of: issues.map(\.message)) { old, new in
            // Say new problems straight away, so a VoiceOver user doesn't have to look for them.
            let fresh = new.filter { !old.contains($0) }
            if !fresh.isEmpty { announce(fresh.joined(separator: " ")) }
        }
    }

    // MARK: Sections

    private var introSection: some View {
        Section {
            Picker("Page", selection: $page) {
                ForEach(LayoutRules.pages, id: \.self) { Text($0.displayName).tag($0) }
            }
            .pickerStyle(.menu)
            .frame(minHeight: 44)
            if model.settings.typing.arrangement == .custom {
                Label("The keyboard is using this layout.", systemImage: "checkmark.circle")
            } else {
                Text("The keyboard is not using this layout yet. The first change you make sets Letter layout to Custom.")
            }
        } footer: {
            Text("Each key is a row of the page, left to right. Open a key to change its text, spoken name or width. Turn on Edit, at the top, to drag keys, or use the actions on each key to move it.")
        }
    }

    private var previewSection: some View {
        Section {
            let lettersLayout = custom.layout(for: .letters) ?? .letters
            KeyPreview(theme: model.settings.activeTheme,
                       layout: custom.layout(for: page) ?? .letters, lettersLayout: lettersLayout,
                       spacing: model.settings.activeTheme.effectiveKeySpacing, showsNumberRow: false,
                       labelCase: model.settings.typing.labelCase, interactive: false)
                .frame(height: 170)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
        } header: {
            Text("Preview")
        } footer: {
            Text("This is the page as the keyboard draws it. The list below describes every key.")
        }
    }

    private var issuesSection: some View {
        Section {
            ForEach(issues) { issue in
                Label(issue.message, systemImage: "exclamationmark.triangle.fill")
                    .accessibilityLabel("Problem. \(issue.message)")
            }
            Button {
                change { $0 = LayoutRules.repair($0, page: page) }
                announce("Fixed.")
            } label: {
                Text("Fix these now").frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
        } header: {
            Text("Problems")
        } footer: {
            Text("The keyboard fixes these by itself if you leave them. Fixing them here lets you choose where the missing keys go afterwards.")
        }
    }

    private func rowSection(row: Int, keys: [Key]) -> some View {
        Section {
            ForEach(Array(keys.enumerated()), id: \.element.id) { index, key in
                keyRow(key, row: row, index: index, count: keys.count)
            }
            .onMove { source, destination in
                change { LayoutEditing.moveKeys(in: &$0, row: row, fromOffsets: source, toOffset: destination) }
            }
            .onDelete { offsets in
                change { rows in
                    for index in offsets.sorted(by: >) { LayoutEditing.removeKey(from: &rows, row: row, index: index) }
                }
                announce("Key removed from row \(row + 1).")
            }
            if keys.isEmpty {
                Text("No keys in this row.").foregroundStyle(.secondary)
            }
            Button {
                adding = RowRef(row: row)
            } label: {
                Label("Add a key to row \(row + 1)", systemImage: "plus")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
        } header: {
            HStack {
                Text("Row \(row + 1), \(keys.count) \(keys.count == 1 ? "key" : "keys")")
                Spacer()
                Menu {
                    Button("Move row up", systemImage: "arrow.up") { moveRow(row, by: -1) }
                        .disabled(row == 0)
                    Button("Move row down", systemImage: "arrow.down") { moveRow(row, by: 1) }
                        .disabled(row == rows.count - 1)
                    Button("Remove row", systemImage: "trash", role: .destructive) { removingRow = row }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel("Options for row \(row + 1)")
            }
            .textCase(nil)
        }
    }

    private func keyRow(_ key: Key, row: Int, index: Int, count: Int) -> some View {
        let ref = KeyRef(row: row, index: index)
        return Button {
            editing = ref
        } label: {
            HStack(spacing: 12) {
                Text(key.label)
                    .font(.title3.bold())
                    .frame(minWidth: 44, minHeight: 44)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.6), lineWidth: 1.5))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(keyName(key)).foregroundStyle(.primary)
                    Text("Width \(widthText(key.width)), position \(index + 1)")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Key \(keyName(key)), width \(widthText(key.width)), row \(row + 1), position \(index + 1)")
        .accessibilityHint("Opens the key to change it")
        .accessibilityAddTraits(.isButton)
        .accessibilityActions {
            if index > 0 { Button("Move up") { moveWithin(ref, by: -1) } }
            if index < count - 1 { Button("Move down") { moveWithin(ref, by: 1) } }
            if rows.count > 1 { Button("Move to row…") { movingKey = ref } }
            Button("Add a copy") { duplicate(ref) }
            Button("Delete key") {
                change { LayoutEditing.removeKey(from: &$0, row: row, index: index) }
                announce("Key \(keyName(key)) deleted.")
            }
        }
    }

    private var reorderRowsSection: some View {
        Section {
            ForEach(Array(rows.enumerated()), id: \.offset) { row, keys in
                let summary = keys.map(keyName).joined(separator: ", ")
                Text("Row \(row + 1): \(summary.isEmpty ? "empty" : summary)")
                    .frame(minHeight: 44, alignment: .leading)
                    .accessibilityActions {
                        if row > 0 { Button("Move up") { moveRow(row, by: -1) } }
                        if row < rows.count - 1 { Button("Move down") { moveRow(row, by: 1) } }
                    }
            }
            .onMove { source, destination in
                change { LayoutEditing.moveRows(in: &$0, fromOffsets: source, toOffset: destination) }
            }
        } header: {
            Text("Row order")
        } footer: {
            Text("Turn on Edit to drag rows. With VoiceOver, use the Move up and Move down actions.")
        }
    }

    // MARK: Changes

    /// Edits the page, and switches the keyboard to the Custom layout the first time.
    private func change(_ body: (inout [[Key]]) -> Void) {
        let page = page
        model.edit { settings in
            body(&settings.typing.customLayouts[page])
            if settings.typing.arrangement != .custom { settings.typing.arrangement = .custom }
        }
    }

    private func announce(_ message: String) {
        AccessibilityNotification.Announcement(message).post()
    }

    private func moveWithin(_ ref: KeyRef, by step: Int) {
        guard rows.indices.contains(ref.row), rows[ref.row].indices.contains(ref.index) else { return }
        let key = rows[ref.row][ref.index]
        let target = min(max(ref.index + step, 0), rows[ref.row].count - 1)
        change { LayoutEditing.moveKey(in: &$0, fromRow: ref.row, fromIndex: ref.index, toRow: ref.row, toIndex: target) }
        announce("Key \(keyName(key)) is now position \(target + 1) in row \(ref.row + 1).")
    }

    private func moveKey(_ ref: KeyRef, toRow target: Int) {
        guard rows.indices.contains(ref.row), rows[ref.row].indices.contains(ref.index),
              rows.indices.contains(target) else { return }
        let key = rows[ref.row][ref.index]
        let end = rows[target].count
        guard target == ref.row || end < LayoutRules.maxKeysPerRow else {
            announce("Row \(target + 1) is full. A row can have up to \(LayoutRules.maxKeysPerRow) keys.")
            return
        }
        change { LayoutEditing.moveKey(in: &$0, fromRow: ref.row, fromIndex: ref.index, toRow: target, toIndex: end) }
        announce("Key \(keyName(key)) moved to row \(target + 1), position \(end + 1).")
    }

    private func moveRow(_ row: Int, by step: Int) {
        let target = row + step
        guard rows.indices.contains(target) else { return }
        change { LayoutEditing.moveRow(in: &$0, from: row, to: target) }
        announce("Row moved to position \(target + 1).")
    }

    private func duplicate(_ ref: KeyRef) {
        guard rows.indices.contains(ref.row), rows[ref.row].indices.contains(ref.index) else { return }
        let key = rows[ref.row][ref.index]
        let page = page
        guard rows[ref.row].count < LayoutRules.maxKeysPerRow else {
            announce("Row \(ref.row + 1) is full. A row can have up to \(LayoutRules.maxKeysPerRow) keys.")
            return
        }
        change { LayoutEditing.addKey(.copy(of: key), to: &$0, page: page, row: ref.row, at: ref.index + 1) }
        announce("Copy of key \(keyName(key)) added after it.")
    }
}

// MARK: - One key

private struct KeyEditorView: View {
    let page: KeyboardPage
    let ref: KeyRef
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var label = ""
    @State private var spoken = ""
    @State private var width = 1.0
    @State private var loaded = false

    private var key: Key? {
        let rows = model.settings.typing.customLayouts[page]
        guard rows.indices.contains(ref.row), rows[ref.row].indices.contains(ref.index) else { return nil }
        return rows[ref.row][ref.index]
    }

    private var isCharacter: Bool {
        if case .character = key?.action { return true }
        return false
    }

    private var textProblem: String? {
        guard isCharacter else { return nil }
        return LayoutRules.characterKey(id: "x", text: text) == nil ? "Type one to four characters." : nil
    }

    var body: some View {
        NavigationStack {
            Form {
                if let key {
                    Section {
                        if isCharacter {
                            TextField("Text the key types", text: $text)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                                .frame(minHeight: 44)
                            if let textProblem {
                                Label(textProblem, systemImage: "exclamationmark.triangle.fill")
                            }
                        } else {
                            TextField("Label on the key", text: $label)
                                .frame(minHeight: 44)
                        }
                        TextField("Spoken name", text: $spoken)
                            .frame(minHeight: 44)
                    } header: {
                        Text("Key \(keyName(key))")
                    } footer: {
                        Text(isCharacter
                             ? "The key's id stays the same, so styles you set for it still apply. Changing the text also changes its group (vowel, consonant, number or punctuation)."
                             : "This key does the same job whatever its label says.")
                    }
                    Section {
                        Stepper(value: $width, in: LayoutRules.widthRange, step: 0.25) {
                            Text("Width \(widthText(width))")
                        }
                        .accessibilityValue("\(widthText(width)), a letter key is 1")
                        .frame(minHeight: 44)
                    } footer: {
                        Text("Relative to a letter key, which is 1. From 0.5 to 10.")
                    }
                    Section {
                        Button(role: .destructive) {
                            let position = ref
                            model.edit { LayoutEditing.removeKey(from: &$0.typing.customLayouts[page], row: position.row, index: position.index) }
                            AccessibilityNotification.Announcement("Key \(keyName(key)) deleted.").post()
                            dismiss()
                        } label: {
                            Text("Delete this key").frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        }
                    }
                } else {
                    Text("This key is gone.")
                }
            }
            .navigationTitle("Edit key")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .onAppear(perform: load)
            .onChange(of: text) { apply() }
            .onChange(of: label) { apply() }
            .onChange(of: spoken) { apply() }
            .onChange(of: width) { apply() }
        }
    }

    private func load() {
        guard !loaded, let key else { return }
        loaded = true
        if case .character(let value) = key.action { text = value }
        label = key.label
        spoken = key.spokenName
        width = key.width
    }

    private func apply() {
        guard loaded, let key else { return }
        var updated: Key
        if isCharacter {
            guard let made = key.changingText(to: text, spokenName: spoken.isEmpty ? nil : spoken) else { return }
            updated = made.changing(width: width)
        } else {
            updated = key.changing(label: label.isEmpty ? key.label : label,
                                   spokenName: spoken.isEmpty ? key.spokenName : spoken, width: width)
        }
        guard updated != key else { return }
        let position = ref
        model.edit { settings in
            LayoutEditing.replaceKey(in: &settings.typing.customLayouts[page], row: position.row,
                                     index: position.index, with: updated)
            if settings.typing.arrangement != .custom { settings.typing.arrangement = .custom }
        }
    }
}

// MARK: - Adding a key

private struct AddKeyView: View {
    enum Kind: String, CaseIterable, Identifiable {
        case character = "Character", action = "Action key", copy = "Copy of a key"
        var id: String { rawValue }
    }

    let page: KeyboardPage
    let row: Int
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var kind = Kind.character
    @State private var text = ""
    @State private var spoken = ""

    private var existing: [Key] { model.settings.typing.customLayouts[page].flatMap { $0 } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Kind of key", selection: $kind) {
                        ForEach(Kind.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .frame(minHeight: 44)
                } header: {
                    Text("Adding to row \(row + 1), at the end")
                }
                switch kind {
                case .character: characterSection
                case .action: actionSection
                case .copy: copySection
                }
            }
            .navigationTitle("Add a key")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private var characterSection: some View {
        Section {
            TextField("Text the key types", text: $text)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .frame(minHeight: 44)
            TextField("Spoken name (optional)", text: $spoken)
                .frame(minHeight: 44)
            Button {
                add(.character(text: text, spokenName: spoken))
            } label: {
                Text("Add key").frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .disabled(LayoutRules.characterKey(id: "x", text: text) == nil)
        } footer: {
            Text("One to four characters, such as a letter, a symbol or .com. Leave the spoken name empty to use the usual one.")
        }
    }

    private var actionSection: some View {
        Section {
            ForEach(BuiltInKey.allCases, id: \.self) { builtIn in
                Button {
                    add(.builtIn(builtIn))
                } label: {
                    Text(builtIn.title).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
            }
        } footer: {
            Text("Each one does the same job as on the standard keyboard. The saved text page also opens by holding 123.")
        }
    }

    private var copySection: some View {
        Section {
            ForEach(Array(existing.enumerated()), id: \.offset) { _, key in
                Button {
                    add(.copy(of: key))
                } label: {
                    Text("\(key.label), \(keyName(key)), width \(widthText(key.width))")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
            }
        } footer: {
            Text("Makes another key like one already on this page. It gets its own id.")
        }
    }

    private func add(_ kind: NewKeyKind) {
        let page = page, row = row
        var added: Key?
        model.edit { settings in
            added = LayoutEditing.addKey(kind, to: &settings.typing.customLayouts[page], page: page, row: row)
            if added != nil, settings.typing.arrangement != .custom { settings.typing.arrangement = .custom }
        }
        guard let added else {
            let pageRows = model.settings.typing.customLayouts[page]
            guard pageRows.indices.contains(row), pageRows[row].count >= LayoutRules.maxKeysPerRow else { return }
            AccessibilityNotification.Announcement("Row \(row + 1) is full. A row can have up to \(LayoutRules.maxKeysPerRow) keys.").post()
            return
        }
        AccessibilityNotification.Announcement("Key \(keyName(added)) added to row \(row + 1).").post()
        dismiss()
    }
}

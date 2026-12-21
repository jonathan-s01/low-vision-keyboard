import KeyboardCore
import SwiftUI
import UniformTypeIdentifiers

/// The person's own list of typo fixes. It is kept in the shared container and never leaves the phone
/// unless the person shares the file.
struct PersonalCorrectionsView: View {
    @Environment(AppModel.self) private var model
    @State private var list = PersonalCorrections()
    @State private var loaded = false
    @State private var choosingFile = false
    @State private var editing: EditTarget?
    @State private var confirmingClear = false
    @State private var message: String?
    @State private var search = ""
    @State private var canSave = true
    @State private var listNotice: String?

    struct EditTarget: Identifiable {
        let id = UUID()
        var original: String?
        var typo: String
        var intended: String
        var overrides: Bool
    }

    private var store: PersonalCorrectionsStore? { PersonalCorrectionsStore.shared() }

    private var shown: [PersonalCorrections.Pair] {
        let sorted = list.pairs.sorted { $0.typo < $1.typo }
        guard !search.isEmpty else { return sorted }
        return sorted.filter { $0.typo.localizedCaseInsensitiveContains(search)
            || $0.intended.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        Form {
            if let listNotice {
                Section {
                    NoticeRow(systemImage: "exclamationmark.triangle", title: "About this list", text: listNotice)
                }
            }
            Section {
                SettingToggle(title: "Use my own fixes",
                              detail: "Fixes the mistakes you make often, even when they are several letters wrong. Needs Fix spelling mistakes to be on, in Spelling and capitals. It does nothing while the list is empty.",
                              isOn: model.binding(\.typing.personalCorrections))
                NoticeRow(systemImage: "lock", title: "Kept on this phone",
                          text: "The list is kept in the keyboard's private storage on this phone. The app never sends it anywhere. Like your settings, it is part of an iCloud or computer backup of the phone, so it comes with you to a new phone. Your typing is never saved: only the pairs you add or import are.")
            }

            Section {
                Button { editing = EditTarget(original: nil, typo: "", intended: "", overrides: false) } label: {
                    Label("Add a fix", systemImage: "plus").frame(minHeight: 44)
                }
                Button { choosingFile = true } label: {
                    Label("Import a list from a file", systemImage: "square.and.arrow.down").frame(minHeight: 44)
                }
                if !list.isEmpty {
                    ShareLink(item: FileShare(name: "personal-corrections.json") { [list] in try list.exported() },
                              preview: SharePreview("My typo fixes")) {
                        Label("Save the list as a file", systemImage: "square.and.arrow.up").frame(minHeight: 44)
                    }
                    Button(role: .destructive) { confirmingClear = true } label: {
                        Label("Clear the whole list", systemImage: "trash").frame(minHeight: 44)
                    }
                }
            } header: {
                Text("Manage")
            } footer: {
                Text("A list file looks like {\"version\":1,\"pairs\":[{\"typo\":\"teh\",\"intended\":\"the\"}]}. Importing adds to your list and replaces pairs with the same typo.")
            }

            Section {
                if list.isEmpty {
                    Text("No fixes yet.").foregroundStyle(.secondary).frame(minHeight: 44)
                }
                ForEach(shown) { pair in
                    Button {
                        editing = EditTarget(original: pair.typo, typo: pair.typo, intended: pair.intended,
                                             overrides: pair.overridesDictionary)
                    } label: {
                        HStack {
                            Text(pair.typo).foregroundStyle(.primary)
                            Image(systemName: "arrow.right").accessibilityHidden(true)
                            Text(pair.intended).foregroundStyle(.primary)
                            Spacer()
                        }
                        .frame(minHeight: 44)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(pair.typo) becomes \(pair.intended)")
                    .accessibilityHint("Edit")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction(named: "Delete") { remove(pair.typo) }
                    .swipeActions {
                        Button(role: .destructive) { remove(pair.typo) } label: { Label("Delete", systemImage: "trash") }
                    }
                }
            } header: {
                Text(list.count == 1 ? "1 fix" : "\(list.count) fixes")
            }
        }
        .navigationTitle("My typo fixes")
        .searchable(text: $search, prompt: "Search the list")
        .onAppear {
            guard !loaded else { return }
            let opened = ListOpening.fixes(store)
            list = opened.value
            canSave = opened.canSave
            listNotice = opened.notice
            loaded = true
        }
        .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): importList(url)
            case .failure: message = "That file could not be opened. Nothing was imported."
            }
        }
        .sheet(item: $editing) { target in
            PersonalFixEditor(target: target, existing: list) { original, pair in
                if let original { _ = list.replace(typo: original, with: pair) } else { _ = list.add(pair) }
                save()
            }
        }
        .confirmationDialog("Clear the whole list?", isPresented: $confirmingClear, titleVisibility: .visible) {
            Button("Clear \(list.count) fixes", role: .destructive) {
                list.removeAll()
                save()
                message = "The list is empty."
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes every fix from this phone. Save the list as a file first if you want to keep it.")
        }
        .alert("My typo fixes", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    private func remove(_ typo: String) {
        list.remove(typo: typo)
        save()
    }

    private func save() {
        guard store != nil else { message = ListOpening.noStorage("My typo fixes"); return }
        guard canSave else {
            message = "Changes to this list are switched off, see the note at the top of the page. Nothing was saved."
            return
        }
        do { try store?.save(list) } catch { message = "The list could not be saved on this phone." }
    }

    private func importList(_ url: URL) {
        do {
            let result = try PersonalCorrections.parse(FileReading.read(url, limit: PersonalCorrections.maxBytes))
            var merged = list
            merged.merge(result.corrections)
            list = merged
            save()
            let added = result.corrections.count
            let skipped = result.skipped == 0 ? "" : " \(result.skipped) were not valid and were left out."
            message = "Added \(added) \(added == 1 ? "fix" : "fixes"). The list now has \(list.count).\(skipped)"
        } catch let problem as PersonalCorrections.Problem {
            message = problem.message
        } catch FileReading.Failure.tooLarge {
            message = PersonalCorrections.Problem.tooLarge.message
        } catch {
            message = "That file could not be opened. Nothing was imported."
        }
    }
}

/// Add or change one pair.
private struct PersonalFixEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var target: PersonalCorrectionsView.EditTarget
    let existing: PersonalCorrections
    let onSave: (String?, PersonalCorrections.Pair) -> Void

    init(target: PersonalCorrectionsView.EditTarget, existing: PersonalCorrections,
         onSave: @escaping (String?, PersonalCorrections.Pair) -> Void) {
        _target = State(initialValue: target)
        self.existing = existing
        self.onSave = onSave
    }

    private var pair: PersonalCorrections.Pair {
        .init(typo: target.typo, intended: target.intended, overridesDictionary: target.overrides)
    }

    private var isValid: Bool { PersonalCorrections.cleaned(pair) != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What you type, such as teh", text: $target.typo)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .frame(minHeight: 44)
                    TextField("What it should be, such as the", text: $target.intended)
                        .autocorrectionDisabled()
                        .frame(minHeight: 44)
                } footer: {
                    Text("The typed word uses letters and apostrophes only. Capitals are copied when you type the word: Teh gives The.")
                }
                Section {
                    SettingToggle(title: "Replace it even if it is a real word",
                                  detail: "Off by default, so a word you meant is never changed.",
                                  isOn: $target.overrides)
                }
                if !isValid && !(target.typo.isEmpty && target.intended.isEmpty) {
                    Text("The typed word needs 2 to 30 letters or apostrophes, and the fix must be different from it.")
                        .foregroundStyle(.secondary)
                }
                if target.original == nil, existing.pair(for: target.typo) != nil {
                    Text("This replaces the fix you already have for this word.").foregroundStyle(.secondary)
                }
            }
            .navigationTitle(target.original == nil ? "Add a fix" : "Edit fix")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(target.original, pair)
                        dismiss()
                    }
                    .disabled(!isValid)
                }
            }
        }
    }
}

import Contacts
import KeyboardCore
import SwiftUI
import UniformTypeIdentifiers

/// The person's own words, and names from their contacts, for swipe typing and autocorrect.
struct MyWordsView: View {
    @State private var words = CustomWords()
    @State private var loaded = false
    @State private var newWord = ""
    @State private var search = ""
    @State private var importing = false
    @State private var confirmingClear = false
    @State private var message: String?
    @State private var choosing: FoundNames?
    @State private var editing: EditedWord?
    @State private var canSave = true
    @State private var listNotice: String?
    @State private var edited = ""
    @State private var choosingFile = false

    private var store: CustomWordsStore? { CustomWordsStore.shared() }

    private struct EditedWord: Equatable {
        let word: String
        let source: CustomWords.Source
    }

    private func shown(_ list: [String]) -> [String] {
        let sorted = list.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        return search.isEmpty ? sorted : sorted.filter { $0.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        Form {
            if let listNotice {
                Section {
                    NoticeRow(systemImage: "exclamationmark.triangle", title: "About this list", text: listNotice)
                }
            }
            Section {
                TextField("New word", text: $newWord)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(add)
                    .frame(minHeight: 44)
                Button(action: add) {
                    Label("Add word", systemImage: "plus").frame(minHeight: 44)
                }
                .disabled(CustomWords.cleaned(newWord) == nil)
            } header: {
                Text("Add a word")
            } footer: {
                Text("Letters and apostrophes, 2 to 30 long. Type capitals the way you want them. A word already in the dictionary stays as the dictionary has it.")
            }

            Section {
                Button(action: importNames) {
                    Label(words.names.isEmpty ? "Add names from my contacts" : "Update names from my contacts",
                          systemImage: "person.crop.circle.badge.plus")
                        .frame(minHeight: 44)
                }
                .disabled(importing)
                if !words.names.isEmpty {
                    Button(role: .destructive) {
                        words.removeNames()
                        save()
                    } label: {
                        Label("Remove all contact names", systemImage: "person.crop.circle.badge.minus")
                            .frame(minHeight: 44)
                    }
                }
                NoticeRow(systemImage: "lock", title: "Only names, kept on this phone",
                          text: "First, middle and last names and nicknames are kept in the keyboard's private storage on this phone. Numbers, emails and everything else are not read, and the app sends nothing anywhere. Like your settings, the list is part of an iCloud or computer backup of the phone, so it comes with you to a new phone.")
            } header: {
                Text("Contacts")
            }

            Section {
                Button { choosingFile = true } label: {
                    Label("Import words from a file", systemImage: "square.and.arrow.down").frame(minHeight: 44)
                }
                if !words.isEmpty {
                    ShareLink(item: FileShare(name: "my-words.json") { [words] in try words.exported() },
                              preview: SharePreview("My words")) {
                        Label("Save my words as a file", systemImage: "square.and.arrow.up").frame(minHeight: 44)
                    }
                }
            } header: {
                Text("Files")
            } footer: {
                Text("A text file with one word on each line also works. A saved file includes contact names, so keep it private.")
            }

            wordSection("Added by me", words.added, source: .added)
            wordSection("From contacts", words.names, source: .name)

            if !words.isEmpty {
                Section {
                    Button(role: .destructive) { confirmingClear = true } label: {
                        Label("Remove all words and names", systemImage: "trash").frame(minHeight: 44)
                    }
                }
            }
        }
        .navigationTitle("My words and names")
        .searchable(text: $search, prompt: "Search my words")
        .onAppear {
            guard !loaded else { return }
            let opened = ListOpening.words(store)
            words = opened.value
            canSave = opened.canSave
            listNotice = opened.notice
            loaded = true
        }
        .sheet(item: $choosing) { found in
            ChooseNamesView(found: found.names, leftOut: Set(words.excluded)) { leftOut in
                words.setChosenNames(found.names, leftOut: leftOut)
                save()
                message = "Kept \(words.names.count) names. Open the keyboard again to use them."
            }
        }
        .alert("Edit word", isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })) {
            TextField("Word", text: $edited).autocorrectionDisabled()
            Button("Save") {
                if let old = editing {
                    if words.replace(old.word, with: edited, in: old.source) { save() } else { message = "That is not a word this list can hold." }
                }
                editing = nil
            }
            Button("Cancel", role: .cancel) { editing = nil }
        }
        .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.json, .plainText]) { result in
            guard case .success(let url) = result,
                  let data = try? FileReading.read(url, limit: CustomWords.maxBytes) else {
                message = "That file could not be opened, or it is too big. Nothing was imported."
                return
            }
            let outcome = words.importWords(data)
            guard outcome.recognised else {
                message = "That file isn't a list of words from this app, and it isn't plain text with one word on each line. Nothing was imported."
                return
            }
            save()
            message = "Added \(outcome.added) words."
                + (outcome.skipped == 0 ? "" : " \(outcome.skipped) were not valid.")
        }
        .confirmationDialog("Remove all words and names?", isPresented: $confirmingClear, titleVisibility: .visible) {
            Button("Remove all", role: .destructive) {
                words.removeAll()
                save()
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("My words", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    @ViewBuilder
    private func wordSection(_ title: String, _ list: [String], source: CustomWords.Source) -> some View {
        if !list.isEmpty {
            Section {
                ForEach(shown(list), id: \.self) { word in
                    Button { edited = word; editing = EditedWord(word: word, source: source) } label: {
                        Text(word).foregroundStyle(.primary).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                        .accessibilityHint("Edit")
                        .accessibilityAction(named: "Delete") { remove(word, from: source) }
                        .swipeActions {
                            Button(role: .destructive) { remove(word, from: source) } label: { Label("Delete", systemImage: "trash") }
                        }
                }
            } header: {
                Text("\(title): \(list.count)")
            } footer: {
                Text("Tap a word to change it. Swipe it to delete it.")
            }
        }
    }

    private func add() {
        guard words.add(newWord) else { return }
        newWord = ""
        save()
    }

    private func remove(_ word: String, from source: CustomWords.Source) {
        words.remove(word, from: source)
        save()
    }

    private func save() {
        guard store != nil else { message = ListOpening.noStorage("My words"); return }
        guard canSave else {
            message = "Changes to this list are switched off, see the note at the top of the page. Nothing was saved."
            return
        }
        do { try store?.save(words) } catch { message = "The words could not be saved on this device." }
    }

    private func importNames() {
        importing = true
        Task {
            defer { importing = false }
            do {
                let names = try await ContactNames.read()
                let found = CustomWords.nameWords(from: names)
                if found.isEmpty {
                    message = "No names were found in the contacts this app may see."
                } else {
                    choosing = FoundNames(names: found)
                }
            } catch {
                message = "Contacts could not be read. To allow it, open Settings, Apps, Accessible Keyboard, Contacts."
            }
        }
    }
}

/// Reads names only, away from the main thread.
private enum ContactNames {
    static func read() async throws -> [String] {
        let store = CNContactStore()
        guard try await store.requestAccess(for: .contacts) else { throw CocoaError(.userCancelled) }
        return try await Task.detached {
            let keys = [CNContactGivenNameKey, CNContactMiddleNameKey, CNContactFamilyNameKey, CNContactNicknameKey]
                as [CNKeyDescriptor]
            var names: [String] = []
            try CNContactStore().enumerateContacts(with: CNContactFetchRequest(keysToFetch: keys)) { contact, _ in
                names += [contact.givenName, contact.middleName, contact.familyName, contact.nickname]
            }
            return names
        }.value
    }
}

private struct FoundNames: Identifiable {
    let id = UUID()
    let names: [String]
}

/// Tick the names to keep. Nothing is saved until Done.
private struct ChooseNamesView: View {
    @Environment(\.dismiss) private var dismiss
    let found: [String]
    @State var leftOut: Set<String>
    let onDone: (Set<String>) -> Void
    @State private var search = ""

    init(found: [String], leftOut: Set<String>, onDone: @escaping (Set<String>) -> Void) {
        self.found = found
        _leftOut = State(initialValue: leftOut)
        self.onDone = onDone
    }

    /// The names the search leaves showing, or all of them when nothing is searched for.
    private var shown: [String] {
        search.isEmpty ? found : found.filter { $0.localizedCaseInsensitiveContains(search) }
    }

    private var shownKeys: Set<String> { Set(shown.map { $0.lowercased() }) }

    private var tickAllTitle: String { search.isEmpty ? "Tick all" : "Tick the \(shown.count) shown" }
    private var untickAllTitle: String { search.isEmpty ? "Untick all" : "Untick the \(shown.count) shown" }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button { leftOut.subtract(shownKeys) } label: { Text(tickAllTitle).frame(minHeight: 44) }
                    Button { leftOut.formUnion(shownKeys) } label: { Text(untickAllTitle).frame(minHeight: 44) }
                }
                Section("\(found.count) names found") {
                    ForEach(shown, id: \.self) { name in
                        Toggle(name, isOn: Binding(
                            get: { !leftOut.contains(name.lowercased()) },
                            set: { on in
                                if on { leftOut.remove(name.lowercased()) } else { leftOut.insert(name.lowercased()) }
                            }))
                            .frame(minHeight: 44)
                    }
                }
            }
            .navigationTitle("Choose names")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "Search names")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onDone(leftOut)
                        dismiss()
                    }
                }
            }
        }
    }
}

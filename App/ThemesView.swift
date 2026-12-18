import KeyboardCore
import SwiftUI
import UniformTypeIdentifiers

struct ThemesView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigator.self) private var navigator
    @State private var renamingID: UUID?
    @State private var renameText = ""
    @State private var deletingID: UUID?
    @State private var confirmingRestore = false
    @State private var importing = false
    @State private var importMessage: String?

    var body: some View {
        let themes = model.settings.themes
        List {
            Section {
                ForEach(themes) { theme in
                    ThemeRow(theme: theme,
                             arrangement: model.settings.typing.arrangement,
                             customLayouts: model.settings.typing.customLayouts,
                             isActive: theme.id == model.settings.activeThemeID,
                             isDark: model.settings.darkThemeID == theme.id,
                             canDelete: themes.count > 1,
                             onUse: { model.setActiveTheme(theme.id) },
                             onEdit: { navigator.path.append(.themeEditor(theme.id)) },
                             onDuplicate: { model.duplicateTheme(theme.id) },
                             onRename: {
                                 renameText = theme.name
                                 renamingID = theme.id
                             },
                             onDelete: { deletingID = theme.id })
                }
            } footer: {
                if themes.count == 1 {
                    Text("You can't delete your last theme.")
                }
            }
            darkModeSection(themes)
            Section {
                Button { importing = true } label: {
                    Label("Import a theme file", systemImage: "square.and.arrow.down").frame(minHeight: 44)
                }
                Button { confirmingRestore = true } label: {
                    Label("Restore starter themes", systemImage: "arrow.counterclockwise").frame(minHeight: 44)
                }
            } footer: {
                Text("Importing adds a new theme. It never replaces one you have. Restoring brings back starter themes you deleted and resets ones you changed. Themes you made yourself are not touched.")
            }
        }
        .navigationTitle("Themes")
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): importMessage = model.importTheme(from: url)
            case .failure: importMessage = "That file could not be opened. Nothing was imported."
            }
        }
        .alert("Theme file", isPresented: Binding(get: { importMessage != nil },
                                                  set: { if !$0 { importMessage = nil } })) {
            Button("OK") { importMessage = nil }
        } message: {
            Text(importMessage ?? "")
        }
        .alert("Rename theme", isPresented: Binding(get: { renamingID != nil },
                                                    set: { if !$0 { renamingID = nil } })) {
            TextField("Name", text: $renameText)
            Button("Save") {
                if let id = renamingID { model.renameTheme(id, to: renameText) }
                renamingID = nil
            }
            Button("Cancel", role: .cancel) { renamingID = nil }
        }
        .confirmationDialog(deletingName, isPresented: Binding(get: { deletingID != nil },
                                                               set: { if !$0 { deletingID = nil } }),
                            titleVisibility: .visible) {
            Button("Delete theme", role: .destructive) {
                if let id = deletingID { model.deleteTheme(id) }
                deletingID = nil
            }
            Button("Cancel", role: .cancel) { deletingID = nil }
        } message: {
            Text(deletingMessage)
        }
        .confirmationDialog("Restore starter themes?", isPresented: $confirmingRestore,
                            titleVisibility: .visible) {
            Button("Restore starter themes") { model.restoreStarterThemes() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Starter themes go back to how they came. Your own themes stay as they are.")
        }
    }

    private func darkModeSection(_ themes: [Theme]) -> some View {
        let usesDark = model.settings.darkThemeID != nil
        return Section {
            SettingToggle(title: "Use a different theme in dark mode",
                          isOn: Binding(get: { usesDark }, set: { model.setUsesDarkTheme($0) }))
            if usesDark {
                Picker("Theme for dark mode", selection: Binding(
                    get: { model.settings.darkThemeID ?? model.settings.activeThemeID },
                    set: { model.setDarkTheme($0) })) {
                    ForEach(themes) { Text($0.name).tag($0.id) }
                }
                .frame(minHeight: 44)
            }
        } header: {
            Text("Dark mode")
        } footer: {
            Text("The keyboard follows your phone's light or dark setting.")
        }
    }

    private var deletingName: String {
        guard let id = deletingID, let theme = model.theme(id) else { return "Delete this theme?" }
        return "Delete \(theme.name)?"
    }

    private var deletingMessage: String {
        if let id = deletingID, model.settings.darkThemeID == id {
            return "This theme is your dark mode theme. Deleting it turns off the separate dark mode theme. This can't be undone."
        }
        return "This can't be undone."
    }
}

struct ThemeRow: View {
    let theme: Theme
    let arrangement: LetterArrangement
    var customLayouts = CustomLayouts()
    let isActive: Bool
    let isDark: Bool
    let canDelete: Bool
    let onUse: () -> Void
    let onEdit: () -> Void
    let onDuplicate: () -> Void
    let onRename: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text(theme.name).font(.headline)
                if isActive {
                    Label("In use", systemImage: "checkmark.circle.fill").font(.subheadline)
                }
                if isDark {
                    Label("Used in dark mode", systemImage: "moon.fill").font(.subheadline)
                }
                ThemeThumbnail(theme: theme, arrangement: arrangement, customLayouts: customLayouts)
            }
            .accessibilityElement(children: .combine)
            ViewThatFits(in: .horizontal) {
                HStack { buttons }
                VStack(alignment: .leading) { buttons }
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder private var buttons: some View {
        if !isActive {
            Button(action: onUse) { Label("Use this theme", systemImage: "checkmark") }
        }
        Button(action: onEdit) { Label("Edit", systemImage: "slider.horizontal.3") }
        Menu {
            Button(action: onDuplicate) { Label("Duplicate", systemImage: "plus.square.on.square") }
            Button(action: onRename) { Label("Rename", systemImage: "pencil") }
            ShareLink(item: FileShare(name: ThemeFile.fileName(for: theme)) { try ThemeFile.export(theme) },
                      preview: SharePreview(theme.name)) {
                Label("Share as a file", systemImage: "square.and.arrow.up")
            }
            Button(role: .destructive, action: onDelete) { Label("Delete", systemImage: "trash") }
                .disabled(!canDelete)
        } label: {
            Label("More", systemImage: "ellipsis.circle")
        }
    }
}

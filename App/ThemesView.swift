import KeyboardCore
import SwiftUI
import UniformTypeIdentifiers

/// The list of themes. Each row opens that theme's page. Edit turns on reordering and deleting.
struct ThemesView: View {
    @Environment(AppModel.self) private var model
    @State private var deletingID: UUID?
    @State private var confirmingRestore = false
    @State private var importing = false
    @State private var importMessage: String?

    var body: some View {
        let themes = model.settings.themes
        List {
            Section {
                ForEach(Array(themes.enumerated()), id: \.element.id) { index, theme in
                    row(theme, index: index, count: themes.count)
                        .deleteDisabled(themes.count <= 1)
                }
                .onMove { model.moveTheme(from: $0, to: $1) }
                .onDelete { offsets in
                    if let index = offsets.first, themes.count > 1 { deletingID = themes[index].id }
                }
            } footer: {
                Text(themes.count == 1
                     ? "You can't delete your last theme."
                     : "Tap Edit to drag themes into a new order or to delete one. With VoiceOver, use Move up and Move down in the actions menu. The keyboard's own Themes list uses the same order.")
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
        .toolbar { EditButton() }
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
        .confirmationDialog(deletingName, isPresented: Binding(get: { deletingID != nil },
                                                               set: { if !$0 { deletingID = nil } }),
                            titleVisibility: .visible) {
            Button("Delete theme", role: .destructive) {
                if let id = deletingID {
                    let name = model.theme(id)?.name ?? "Theme"
                    model.deleteTheme(id)
                    announce("\(name) deleted.")
                }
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

    private func row(_ theme: Theme, index: Int, count: Int) -> some View {
        let isActive = theme.id == model.settings.activeThemeID
        return NavigationLink(value: Destination.themePage(theme.id)) {
            VStack(alignment: .leading, spacing: 6) {
                Text(theme.name).font(.headline)
                if isActive {
                    Label("In use", systemImage: "checkmark.circle.fill").font(.subheadline)
                }
                if model.settings.darkThemeID == theme.id {
                    Label("Used in dark mode", systemImage: "moon.fill").font(.subheadline)
                }
                ThemeThumbnail(theme: theme,
                               arrangement: model.settings.typing.arrangement,
                               customLayouts: model.settings.typing.customLayouts)
            }
            .frame(minHeight: 44, alignment: .leading)
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
        }
        .accessibilityActions {
            if !isActive {
                Button("Use this theme") {
                    model.setActiveTheme(theme.id)
                    announce("\(theme.name) is now in use.")
                }
            }
        }
        .moveActions(name: theme.name, index: index, count: count) { model.moveTheme(from: $0, to: $1) }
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

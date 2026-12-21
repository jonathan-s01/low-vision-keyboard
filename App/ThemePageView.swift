import KeyboardCore
import SwiftUI

/// One theme: its picture, then everything you can do with it, in full-width rows.
struct ThemePageView: View {
    let themeID: UUID
    @Environment(AppModel.self) private var model
    @Environment(Navigator.self) private var navigator
    @Environment(\.dismiss) private var dismiss
    @State private var renaming = false
    @State private var renameText = ""
    @State private var confirmingDelete = false

    var body: some View {
        if let theme = model.theme(themeID) {
            page(theme)
        } else {
            // The theme was deleted, so there is nothing left to show. Go back to the list.
            Text("This theme was deleted.")
                .padding()
                .onAppear { dismiss() }
        }
    }

    private func page(_ theme: Theme) -> some View {
        let isActive = theme.id == model.settings.activeThemeID
        let canDelete = model.settings.themes.count > 1
        return List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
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
                .accessibilityElement(children: .combine)
            }
            Section {
                if isActive {
                    Label("In use", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                } else {
                    Button {
                        model.setActiveTheme(theme.id)
                        announce("\(theme.name) is now in use.")
                    } label: {
                        rowLabel("Use this theme", "checkmark")
                    }
                }
                NavigationLink(value: Destination.themeEditor(theme.id)) {
                    rowLabel("Edit colours and keys", "slider.horizontal.3")
                }
                Button {
                    renameText = theme.name
                    renaming = true
                } label: {
                    rowLabel("Rename", "pencil")
                }
                Button { duplicate(theme) } label: {
                    rowLabel("Duplicate", "plus.square.on.square")
                }
                ShareLink(item: FileShare(name: ThemeFile.fileName(for: theme)) { try ThemeFile.export(theme) },
                          preview: SharePreview(theme.name)) {
                    rowLabel("Share as a file", "square.and.arrow.up")
                }
            }
            Section {
                Button(role: .destructive) { confirmingDelete = true } label: {
                    rowLabel("Delete", "trash")
                }
                .disabled(!canDelete)
            } footer: {
                if !canDelete { Text("You can't delete your last theme.") }
            }
        }
        .navigationTitle(theme.name)
        .navigationBarTitleDisplayMode(.inline)
        .alert("Rename theme", isPresented: $renaming) {
            TextField("Name", text: $renameText)
            Button("Save") { model.renameTheme(theme.id, to: renameText) }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete \(theme.name)?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete theme", role: .destructive) {
                let name = theme.name
                // The page notices its theme is gone and goes back to the list by itself.
                model.deleteTheme(theme.id)
                announce("\(name) deleted.")
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(model.settings.darkThemeID == theme.id
                 ? "This theme is your dark mode theme. Deleting it turns off the separate dark mode theme. This can't be undone."
                 : "This can't be undone.")
        }
    }

    private func rowLabel(_ title: String, _ symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
    }

    /// Makes the copy, then shows its page in place of this one, so Back goes to the list.
    private func duplicate(_ theme: Theme) {
        guard let copyID = model.duplicateTheme(theme.id), let copy = model.theme(copyID) else { return }
        if navigator.path.last == .themePage(theme.id) {
            navigator.path[navigator.path.count - 1] = .themePage(copyID)
        }
        let message = "Duplicated. This is the new theme, \(copy.name)."
        // Said a moment later, so it isn't cut off by the screen change.
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            announce(message)
        }
    }
}

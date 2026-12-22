import KeyboardCore
import SwiftUI

struct ThemeEditorView: View {
    let themeID: UUID
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var session = EditorSession()

    var body: some View {
        if let theme = model.theme(themeID) {
            editor(theme)
        } else {
            Text("This theme was deleted.")
                .padding()
                .onAppear { dismiss() }
        }
    }

    private func editor(_ theme: Theme) -> some View {
        let typing = model.settings.typing
        let context = KeyContext(typing)
        return GeometryReader { proxy in
            VStack(spacing: 0) {
                pinnedPreview(theme, typing: typing, context: context, height: proxy.size.height, width: proxy.size.width)
                Form {
                    Section {
                        Label("Changes save by themselves. Use Undo to take one back.", systemImage: "checkmark.circle")
                    }
                    ChooseKeysSection(session: session, context: context)
                    if let selector = session.selector {
                        GroupStyleSection(theme: theme, selector: selector,
                                          context: context)
                    }
                    BubbleSizeSection(theme: theme)
                    ReadabilitySection(theme: theme, context: context)
                    KeyboardBackgroundSection(theme: theme)
                    LinesSection(theme: theme, context: context)
                    Section {
                        NavigationLink(value: Destination.themeChanges(theme.id)) {
                            HStack {
                                Text("Changes")
                                Spacer()
                                Text("\(theme.rules.count)").foregroundStyle(.secondary)
                            }
                            .frame(minHeight: 44)
                            .accessibilityElement(children: .combine)
                        }
                    } footer: {
                        Text("Every change you made to keys, in order. Open it to reorder or delete changes.")
                    }
                }
            }
        }
        .navigationTitle(theme.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { model.undo() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                    .disabled(!model.canUndo)
                Button { model.redo() } label: { Label("Redo", systemImage: "arrow.uturn.forward") }
                    .disabled(!model.canRedo)
                Button("Done") {
                    model.saveNow()
                    dismiss()
                }
                .accessibilityHint("Goes back. Changes are already saved.")
            }
        }
        .onAppear { model.openEditor(for: themeID) }
    }

    /// The preview stays at about a third of the height, so there is always room to scroll.
    private func pinnedPreview(_ theme: Theme, typing: TypingSettings, context: KeyContext, height: Double, width: Double) -> some View {
        let previewHeight = max(96, min(height * 0.3, width * 0.5))
        let layout = KeyCatalog.layout(page: session.page, context: context) ?? .letters
        return VStack(spacing: 8) {
            pagePicker
            KeyPreview(theme: theme, layout: layout,
                       lettersLayout: KeyCatalog.layout(page: .letters, context: context) ?? .letters,
                       spacing: theme.effectiveKeySpacing,
                       showsNumberRow: typing.showsNumberRow, labelCase: typing.labelCase,
                       selectedIDs: session.selectedIDs(on: session.page, context: context),
                       onToggle: { session.toggle($0, context: context) })
                .frame(height: previewHeight)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    @ViewBuilder private var pagePicker: some View {
        let picker = Picker("Page", selection: $session.page) {
            ForEach(KeyCatalog.pages, id: \.self) { page in
                Text(page == .emoji ? "Emoji" : page.displayName)
                    .accessibilityLabel(page.displayName)
                    .tag(page)
            }
        }
        if typeSize.isAccessibilitySize {
            picker.pickerStyle(.menu)
        } else {
            picker.pickerStyle(.segmented)
        }
    }
}

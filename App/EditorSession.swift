import KeyboardCore
import Observation

/// What the person is looking at and has chosen in the theme editor.
@MainActor
@Observable
final class EditorSession {
    var page = KeyboardPage.letters
    var selector: KeySelector?
    /// The keys last chosen by tapping.
    var tapped: Set<String> = []

    func choose(_ selector: KeySelector?) {
        self.selector = selector
    }

    func chooseTapped() {
        if !tapped.isEmpty { selector = .keys(tapped) }
    }

    func selectedIDs(on page: KeyboardPage, context: KeyContext) -> Set<String> {
        guard let selector else { return [] }
        return Set(KeyCatalog.entries(page: page, context: context)
            .filter { selector.matches($0.key, at: $0.position) }
            .map(\.key.id))
    }

    func selectedCountOnAllPages(context: KeyContext) -> Int {
        guard let selector else { return 0 }
        return KeyCatalog.all(context: context)
            .filter { selector.matches($0.key, at: $0.position) }.count
    }

    /// Selects or deselects one key.
    func toggle(_ id: String, context: KeyContext) {
        var ids: Set<String>
        if case .keys(let chosen) = selector {
            ids = chosen
        } else {
            ids = selectedIDs(on: page, context: context)
        }
        if ids.contains(id) { ids.remove(id) } else { ids.insert(id) }
        tapped = ids
        selector = ids.isEmpty ? nil : .keys(ids)
    }
}

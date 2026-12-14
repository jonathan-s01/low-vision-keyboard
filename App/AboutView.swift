import SwiftUI

struct AboutView: View {
    var body: some View {
        List {
            Section {
                Text("The keyboard does not save what you type. It does not send it anywhere. This app and the keyboard have no network code and no tracking.")
                Text("Only your settings are saved, on this phone: themes, typing and speech choices, favourite emoji and saved text.")
            } header: {
                Text("Your privacy")
            }
            Section {
                credit("Word list",
                       "Built from the SymSpell frequency list by Wolf Garbe, MIT licence. SymSpell says its data comes from Google Books Ngrams (CC BY 3.0, credit: Google) and SCOWL, the Spell Checker Oriented Word Lists by Kevin Atkinson.")
                credit("Swipe typing",
                       "Follows the SHARK2 method by Kristensson and Zhai (2004). Starting settings come from FlorisBoard's glide typing (Apache-2.0). No FlorisBoard code is used.")
                credit("Emoji list",
                       "Built from Unicode's emoji data. Copyright 1991-2026 Unicode, Inc., under the Unicode License V3.")
            } header: {
                Text("Credits")
            }
            Section {
                ForEach(Licences.all) { licence in
                    NavigationLink(value: Destination.licence(licence.id)) {
                        Text(licence.title).frame(minHeight: 44, alignment: .leading)
                    }
                }
            } header: {
                Text("Licences")
            }
        }
        .navigationTitle("About")
    }

    private func credit(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline)
            Text(text)
        }
        .accessibilityElement(children: .combine)
    }
}

struct LicenceView: View {
    let id: String

    var body: some View {
        let licence = Licences.licence(id: id)
        ScrollView {
            Text(licence?.text ?? "This licence could not be found.")
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(licence?.title ?? "Licence")
        .navigationBarTitleDisplayMode(.inline)
    }
}

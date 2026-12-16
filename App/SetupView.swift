import SwiftUI

struct SetupView: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            Section {
                step(1, "Tap the button below to open this app's page in Settings.")
                step(2, "Tap Keyboards.")
                step(3, "Turn on Accessible Keyboard.")
                step(4, "Turn on Allow Full Access. The keyboard still types without it, but speech, sounds and vibration need it.")
                step(5, "Open any app where you type. Press and hold the globe key, then choose Accessible Keyboard. Or tap the globe key until it appears.")
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                } label: {
                    Label("Open this app's settings", systemImage: "gearshape").frame(minHeight: 44)
                }
            } header: {
                Text("Turn the keyboard on")
            }

            Section {
                step(1, "Open Settings, then General, Keyboard, Keyboards, Add New Keyboard.")
                step(2, "Under Third-Party Keyboards, choose Accessible Emoji.")
                step(3, "Tap Accessible Emoji in the list, then turn on Allow Full Access. Recent emoji, speech, sounds and vibration need it. Emoji still type without it.")
                step(4, "In a text field, press and hold the globe key and choose Accessible Emoji. The globe on the emoji keyboard takes you back.")
                Text("The main keyboard no longer has an emoji key. Accessible Emoji is a second keyboard, with your favourites, recent emoji, categories along the bottom and search. It uses the same look as your main keyboard.")
            } header: {
                Text("Add the emoji keyboard")
            }

            Section {
                Text("Full Access lets the keyboard speak aloud, play key sounds and vibrate. Without it, the keyboard still types.")
                Text("Nothing you type is saved or sent anywhere. This app and keyboard have no network code and no tracking.")
            } header: {
                Text("About Full Access")
            }

            Section {
                Text("Apple's microphone button for dictation belongs to iOS, not to this keyboard. This keyboard can't start dictation or use the microphone.")
                Text("On most iPhones, the button sits in the bar at the bottom of the screen when another keyboard is on. It may be missing on some devices. On iPhone Duo it is reported to go missing. We haven't confirmed it on iPads or on iPhones with a Home button.")
                Text("If you can't see it, tap the globe key to switch to Apple's keyboard. Use its microphone button, then switch back.")
            } header: {
                Text("Dictation")
            }

            Section {
                Text("iOS switches to Apple's keyboard in password fields and phone number pads. Some apps block other keyboards too.")
            } header: {
                Text("When Apple's keyboard appears")
            }
        }
        .navigationTitle("Setup")
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(number).").font(.headline)
            Text(text)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Step \(number). \(text)")
    }
}

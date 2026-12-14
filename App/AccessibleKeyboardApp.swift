import SwiftUI

@main
struct AccessibleKeyboardApp: App {
    @State private var text = ""

    var body: some Scene {
        WindowGroup {
            TextField("Try typing here", text: $text, axis: .vertical)
                .font(.largeTitle)
                .padding()
        }
    }
}

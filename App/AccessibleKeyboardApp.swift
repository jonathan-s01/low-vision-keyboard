import SwiftUI

@main
struct AccessibleKeyboardApp: App {
    @State private var model = AppModel()
    @State private var navigator = Navigator()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(model)
                .environment(navigator)
        }
        .onChange(of: scenePhase) { _, phase in
            // Save at once when the app is no longer in front.
            if phase == .active { model.reloadKeyboardChoices() } else { model.saveNow() }
        }
    }
}

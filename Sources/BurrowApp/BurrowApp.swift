import SwiftUI

@main
struct BurrowApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup("Burrow") {
            RootView()
                .environment(model)
                .frame(minWidth: 880, minHeight: 580)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1000, height: 660)
    }
}

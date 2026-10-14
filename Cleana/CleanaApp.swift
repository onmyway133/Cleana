import SwiftUI

@main
struct CleanaApp: App {
    @State private var store = CleanStore.shared

    var body: some Scene {
        Window("Cleana", id: "main") {
            MainView()
                .environment(store)
                .frame(minWidth: 860, minHeight: 600)
                .task { await AppSetup.run() }
        }
        .defaultSize(width: 1080, height: 720)
        .windowToolbarStyle(.unified)
        .commands { CleanaCommands(store: store) }

        Window("Welcome", id: WindowOpener.onboardingID) {
            OnboardingView()
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
        .restorationBehavior(.disabled)
        .defaultLaunchBehavior(.suppressed)

        #if STANDALONE
        Window("Cleana Pro", id: WindowOpener.paywallID) {
            PaywallView()
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
        .restorationBehavior(.disabled)
        .defaultLaunchBehavior(.suppressed)
        #endif
    }
}

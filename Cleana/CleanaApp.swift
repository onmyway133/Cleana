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

        SwiftUI.Settings {
            SettingsView()
        }
    }
}

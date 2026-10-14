import SwiftUI

@main
struct CleanaApp: App {
    var body: some Scene {
        Window("Cleana", id: "main") {
            MainView()
                .task { await AppSetup.run() }
        }
        .defaultSize(width: 1040, height: 680)
        .windowToolbarStyle(.unified)

        Settings {
            SettingsView()
        }
    }
}

import SwiftUI

/// Menu bar commands and their keyboard shortcuts.
struct CleanaCommands: Commands {
    let store: CleanStore
    @FocusedValue(\.mainActions) private var actions

    var body: some Commands {
        #if STANDALONE
        CommandGroup(after: .appInfo) {
            Button("Check for Updates…") { SparkleService.shared.checkForUpdates() }
        }
        #endif

        CommandGroup(replacing: .newItem) {}

        CommandGroup(replacing: .appSettings) {
            Button("Settings…") {
                if let actions { actions.route.wrappedValue = .settings(.general) } else { WindowOpener.shared.showMain() }
            }
            .keyboardShortcut(",")
        }

        CommandMenu("Clean") {
            Button("Scan") { store.scan(actions?.route.wrappedValue?.category) }
                .keyboardShortcut("r")
                .disabled(store.phase.isBusy)
            Button("Clean Selected…") { actions?.requestClean() }
                .keyboardShortcut(.delete)
                .disabled(store.selectedItems.isEmpty || store.phase.isBusy || actions == nil)
            Button("Stop") { store.cancel() }
                .keyboardShortcut(".")
                .disabled(!store.phase.isBusy)
        }

        CommandGroup(before: .sidebar) {
            Button("Smart Scan") { actions?.route.wrappedValue = .scan }
                .keyboardShortcut("0")
            ForEach(Array(store.visibleCategories.prefix(9).enumerated()), id: \.element) { index, category in
                Button(category.title) { actions?.route.wrappedValue = .category(category) }
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")))
            }
            Divider()
        }
    }
}

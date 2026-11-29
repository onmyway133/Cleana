import Foundation
import KeyboardShortcuts
import ReuseAcross

/// One-time launch work: install tracking, updater, global shortcuts.
@MainActor
enum AppSetup {
    private static var didRun = false

    static func run() async {
        guard !didRun else { return }
        didRun = true

        KeyboardShortcuts.onKeyDown(for: .showMainWindow) {
            WindowOpener.shared.showMain()
        }

        VersionManager.shared.track()

        #if STANDALONE
        SparkleService.shared.setup()
        #endif

        #if DEBUG
        if UserDefaults.standard.bool(forKey: "debug.autoScan") { CleanStore.shared.scan() }
        #endif
    }
}

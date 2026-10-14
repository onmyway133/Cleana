import Foundation
import KeyboardShortcuts
import ReuseAcross

/// One-time launch work: install tracking, license, updater, global shortcuts.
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
        LicenseService.shared.setup()
        await LicenseService.shared.validate()
        #endif

        #if DEBUG
        if UserDefaults.standard.bool(forKey: "debug.autoScan") { CleanStore.shared.scan() }
        #endif
    }
}

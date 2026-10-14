import Foundation

/// One-time launch work: updater, global shortcuts.
@MainActor
enum AppSetup {
    private static var didRun = false

    static func run() async {
        guard !didRun else { return }
        didRun = true

        #if STANDALONE
        SparkleService.shared.setup()
        #endif
    }
}

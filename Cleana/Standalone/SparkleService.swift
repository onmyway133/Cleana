import Foundation
import Sparkle
import SwiftUI

@MainActor
final class SparkleService: NSObject {
    static let shared = SparkleService()

    private(set) lazy var controller = SPUStandardUpdaterController(
        startingUpdater: false,
        updaterDelegate: self,
        userDriverDelegate: nil
    )

    var automaticallyChecksForUpdates: Binding<Bool> {
        Binding(
            get: { self.controller.updater.automaticallyChecksForUpdates },
            set: { self.controller.updater.automaticallyChecksForUpdates = $0 }
        )
    }

    func setup() {
        controller.startUpdater()
    }

    func checkForUpdates() {
        controller.checkForUpdates(nil)
    }
}

extension SparkleService: SPUUpdaterDelegate {
    nonisolated func feedURLString(for updater: SPUUpdater) -> String? {
        "https://raw.githubusercontent.com/onmyway133/archives/master/Cleana.xml"
    }
}

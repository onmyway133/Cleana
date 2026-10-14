import AppKit
import SwiftUI

/// Brings the main window back from anywhere, like the global shortcut.
@MainActor
final class WindowOpener {
    static let shared = WindowOpener()
    static let onboardingID = "onboarding"
    static let paywallID = "paywall"

    var openWindow: OpenWindowAction?

    func showMain() {
        NSApp.activate()
        if let window = NSApp.windows.first(where: { $0.identifier?.rawValue == "main" || $0.title == "Cleana" }) {
            window.makeKeyAndOrderFront(nil)
        } else {
            openWindow?(id: "main")
        }
    }

    /// Opens or focuses a single-instance window such as the paywall.
    func show(id: String) {
        NSApp.activate()
        openWindow?(id: id)
    }
}

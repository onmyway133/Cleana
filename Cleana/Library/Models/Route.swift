import Foundation

/// Sidebar destinations of the main window.
enum Route: Hashable {
    case scan
    case category(CleanCategory)
    case settings(SettingsPane)
}

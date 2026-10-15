import Foundation

/// Sidebar destinations of the main window.
enum Route: Hashable {
    case scan
    case uninstaller
    case storage
    case spaceMap
    case category(CleanCategory)
    case settings(SettingsPane)
}

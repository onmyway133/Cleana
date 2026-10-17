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

extension Route {
    /// The tool this route shows, so Scan can refresh just that one.
    var category: CleanCategory? {
        if case let .category(category) = self { category } else { nil }
    }
}

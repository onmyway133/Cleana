import Foundation

/// Sidebar destinations of the main window.
enum Route: Hashable {
    case scan
    case uninstaller
    case storage
    case spaceMap
    /// A group of tools, like Languages, shown as cards to drill into.
    case group(CleanCategory.Group)
    /// One tool, opened from its group, Smart Scan or a shortcut.
    case category(CleanCategory)
    /// Every app's cache folder, to review and pick from.
    case appCaches
    /// Big files in the user's own folders, to review and pick from.
    case largeFiles
    /// Git worktrees, to review and remove the merged ones.
    case worktrees
    case settings(SettingsPane)
}

extension Route {
    /// The tool this route shows.
    var category: CleanCategory? {
        if case let .category(category) = self { category } else { nil }
    }

    /// What Scan refreshes on this route: one tool, one group's tools, or everything when nil.
    var scanScope: [CleanCategory]? {
        switch self {
        case let .category(category): [category]
        case let .group(group): group.categories
        default: nil
        }
    }

    /// The sidebar row to highlight. A tool keeps its group selected, like a folder in Space Map.
    var sidebarRoute: Route {
        if case let .category(category) = self { .group(category.group) } else { self }
    }
}

extension Route {
    /// Pages under Review, which bring their own Scan and Move to Trash.
    var isReview: Bool {
        switch self {
        case .appCaches, .largeFiles, .worktrees: true
        default: false
        }
    }
}

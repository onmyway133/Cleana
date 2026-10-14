import Foundation

/// A file or folder an app leaves behind outside its bundle.
nonisolated struct Leftover: Identifiable, Hashable, Sendable {
    var id: URL { url }
    let url: URL
    let kind: Kind
    let reason: Reason
    var size: Int64
    /// Lives in a folder only an administrator can change, like `/Library` or a root-owned app.
    let needsAdmin: Bool
    /// Protected app data that's only readable with Full Disk Access.
    var needsFullDiskAccess: Bool

    enum Reason: String, Sendable {
        case app, bundleID, appGroup, name

        var title: String {
            switch self {
            case .app: "App"
            case .bundleID: "Matches bundle id"
            case .appGroup: "App group"
            case .name: "Matches app name"
            }
        }

        /// Name matches are exact folder names of distinctive app names, so they start selected too.
        var isSelectedByDefault: Bool { true }
    }

    enum Kind: String, CaseIterable, Sendable {
        case app, support, caches, preferences, containers, groupContainers, webData, savedState, logs, launchItems, helpers, temporary, scripts

        var title: String {
            switch self {
            case .app: "Application"
            case .support: "Application Support"
            case .caches: "Caches"
            case .preferences: "Preferences"
            case .containers: "Containers"
            case .groupContainers: "Group Containers"
            case .webData: "Cookies and Web Data"
            case .savedState: "Saved State"
            case .logs: "Logs"
            case .launchItems: "Launch Agents and Daemons"
            case .helpers: "Privileged Helpers"
            case .temporary: "Temporary Files"
            case .scripts: "App Scripts"
            }
        }
    }
}

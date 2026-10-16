import Foundation

/// Finds an app's leftovers with exact rules: bundle ids on dot boundaries, app groups from the
/// code signature, and the app name only when it's distinctive. No fuzzy matching.
nonisolated struct LeftoverFinder: Sendable {
    let home: URL
    /// System folders searched too; their items need an administrator password.
    var systemLibrary: URL? = URL(filePath: "/Library")
    var darwinFolders: [URL] = LeftoverFinder.darwinUserFolders()
    var hasFullDiskAccess = false

    struct Root: Sendable {
        let path: String
        let kind: Leftover.Kind
        /// Folders searched by app name as well as by bundle id.
        var matchesName = false
        var needsFullDiskAccess = false
    }

    static let userRoots: [Root] = [
        Root(path: "Library/Application Support", kind: .support, matchesName: true),
        Root(path: "Library/Caches", kind: .caches, matchesName: true),
        Root(path: "Library/Logs", kind: .logs, matchesName: true),
        Root(path: "Library/Preferences", kind: .preferences),
        Root(path: "Library/Preferences/ByHost", kind: .preferences),
        Root(path: "Library/Containers", kind: .containers, needsFullDiskAccess: true),
        Root(path: "Library/Application Scripts", kind: .scripts),
        Root(path: "Library/Saved Application State", kind: .savedState),
        Root(path: "Library/HTTPStorages", kind: .webData),
        Root(path: "Library/WebKit", kind: .webData),
        Root(path: "Library/Cookies", kind: .webData, needsFullDiskAccess: true),
        Root(path: "Library/Autosave Information", kind: .support),
        Root(path: "Library/LaunchAgents", kind: .launchItems),
    ]

    static let systemRoots: [Root] = [
        Root(path: "Application Support", kind: .support, matchesName: true),
        Root(path: "Caches", kind: .caches),
        Root(path: "Logs", kind: .logs),
        Root(path: "Preferences", kind: .preferences),
        Root(path: "LaunchAgents", kind: .launchItems),
        Root(path: "LaunchDaemons", kind: .launchItems),
        Root(path: "PrivilegedHelperTools", kind: .helpers),
    ]

    /// Names too generic to match by app name alone.
    static let commonNames: Set<String> = [
        "notes", "music", "photos", "mail", "calendar", "helper", "agent", "sync", "cloud", "update", "updater",
        "settings", "preferences", "cache", "data", "files", "app", "apps", "browser", "editor", "player", "viewer",
        "claude", "codex", "gemini", "cursor", "code", "terminal", "shell", "google", "microsoft", "adobe",
    ]

    func find(_ app: InstalledApp, otherApps: [InstalledApp]) -> [Leftover] {
        let allOtherIDs = Set(otherApps.flatMap(\.allIDs).map { $0.lowercased() })
        // Another copy with the same id, like Xcode next to Xcode-beta, still uses that id's data.
        let ids = app.allIDs.filter(Self.isReverseDNS).map { $0.lowercased() }.filter { !allOtherIDs.contains($0) }
        let otherIDs = allOtherIDs.subtracting(ids)
        let name = Self.matchableName(app.name).flatMap { name in
            otherApps.contains { Self.matchableName($0.name) == name } ? nil : name
        }
        var found: [URL: Leftover] = [:]

        func add(_ url: URL, _ root: Root, _ reason: Leftover.Reason, admin: Bool) {
            guard found[url] == nil else { return }
            found[url] = Leftover(
                url: url, kind: root.kind, reason: reason, size: 0,
                needsAdmin: admin, needsFullDiskAccess: root.needsFullDiskAccess && !hasFullDiskAccess
            )
        }

        func search(_ base: URL, _ root: Root, admin: Bool) {
            for child in Self.children(of: base.appending(path: root.path)) {
                let stem = Self.stem(child.lastPathComponent).lowercased()
                if ids.contains(where: { Self.matches(stem, id: $0) }), !Self.belongsToOther(stem, otherIDs: otherIDs, ids: ids) {
                    add(child, root, .bundleID, admin: admin)
                } else if root.matchesName, let name, stem == name {
                    add(child, root, .name, admin: admin)
                }
            }
        }

        for root in Self.userRoots { search(home, root, admin: false) }
        if let systemLibrary { for root in Self.systemRoots { search(systemLibrary, root, admin: true) } }
        for folder in darwinFolders {
            search(folder, Root(path: "", kind: .temporary), admin: false)
        }
        for url in groupContainers(app, otherApps: otherApps) {
            add(url, Root(path: "", kind: .groupContainers, needsFullDiskAccess: true), .appGroup, admin: false)
        }
        return found.values.sorted { ($0.kind.title, $0.url.path()) < ($1.kind.title, $1.url.path()) }
    }

    /// The folders leftovers can live in, so removal can refuse anything else.
    var allowedFolders: [URL] {
        Self.userRoots.map { home.appending(path: $0.path) }
            + (systemLibrary.map { base in Self.systemRoots.map { base.appending(path: $0.path) } } ?? [])
            + darwinFolders
            + [home.appending(path: "Library/Group Containers")]
    }

    // MARK: - Group containers

    func groupContainers(_ app: InstalledApp, otherApps: [InstalledApp]) -> [URL] {
        let folder = home.appending(path: "Library/Group Containers")
        let names = Self.children(of: folder).map(\.lastPathComponent)
        let shared = Set(otherApps.flatMap(\.appGroups))
        var matches = app.appGroups.filter { names.contains($0) && !shared.contains($0) }
        let sharesBundleID = otherApps.contains { $0.bundleID.lowercased() == app.bundleID.lowercased() }
        if app.appGroups.isEmpty, let team = app.teamID, !sharesBundleID {
            let id = app.bundleID.lowercased()
            matches = names.filter { name in
                guard name.hasPrefix(team + ".") else { return false }
                return Self.matches(String(name.dropFirst(team.count + 1)).lowercased(), id: id)
            }
        }
        return matches.map { folder.appending(path: $0) }
    }

    // MARK: - Matching rules

    /// `com.example.App`: at least two parts, letters, digits and dashes only.
    static func isReverseDNS(_ id: String) -> Bool {
        let parts = id.split(separator: ".", omittingEmptySubsequences: false)
        return parts.count >= 2 && parts.allSatisfy { part in
            !part.isEmpty && part.first != "-" && part.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
        }
    }

    /// `name` is the id itself, or the id followed or preceded by a dot, so `com.foo` never matches `com.foobar`.
    static func matches(_ name: String, id: String) -> Bool {
        name == id || name.hasPrefix(id + ".") || name.hasSuffix("." + id) || name.contains("." + id + ".")
    }

    /// `com.google.chrome.canary` belongs to Chrome Canary, not Chrome, when Canary is installed.
    static func belongsToOther(_ name: String, otherIDs: Set<String>, ids: [String]) -> Bool {
        otherIDs.contains { other in
            matches(name, id: other) && ids.allSatisfy { other.count > $0.count }
        }
    }

    /// File name without the extensions leftovers use, like `.plist` or `.savedState`.
    static func stem(_ name: String) -> String {
        for suffix in [".plist", ".savedState", ".binarycookies", ".sfl2", ".sfl3", ".sfl4"] where name.hasSuffix(suffix) {
            return String(name.dropLast(suffix.count))
        }
        return name
    }

    /// The app name in lowercase if it's distinctive enough to match folders by.
    static func matchableName(_ name: String) -> String? {
        let lower = name.lowercased()
        return lower.count >= 4 && !commonNames.contains(lower) ? lower : nil
    }

    static func children(of folder: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: [])) ?? []
    }

    /// The per-user cache and temp folders under `/var/folders`.
    static func darwinUserFolders() -> [URL] {
        [_CS_DARWIN_USER_CACHE_DIR, _CS_DARWIN_USER_TEMP_DIR].compactMap { name in
            let length = confstr(name, nil, 0)
            guard length > 0 else { return nil }
            var buffer = [CChar](repeating: 0, count: length)
            guard confstr(name, &buffer, length) > 0 else { return nil }
            return URL(filePath: String(cString: buffer), directoryHint: .isDirectory)
        }
    }
}

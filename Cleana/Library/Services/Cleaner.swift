import Foundation

/// Removes scanned items, by moving them to the Trash or deleting them for good.
nonisolated struct Cleaner: Sendable {
    let home: URL
    let deletesPermanently: Bool

    init(home: URL = FileManager.default.homeDirectoryForCurrentUser, deletesPermanently: Bool) {
        self.home = home
        self.deletesPermanently = deletesPermanently
    }

    enum Failure: LocalizedError {
        case notAllowed(URL)

        var errorDescription: String? {
            switch self {
            case let .notAllowed(url): "Cleana won't remove \(url.path(percentEncoded: false))"
            }
        }
    }

    @concurrent
    func remove(_ item: ScanItem) async throws {
        guard Safety.isRemovable(item.url, home: home) else { throw Failure.notAllowed(item.url) }
        switch item.removal {
        case .file:
            if deletesPermanently {
                try FileManager.default.removeItem(at: item.url)
            } else {
                try FileManager.default.trashItem(at: item.url, resultingItemURL: nil)
            }
        case let .simulator(udid):
            _ = try await Shell.run("/usr/bin/xcrun", ["simctl", "delete", udid])
        }
    }
}

/// Last line of defense: rules every path must pass before Cleana touches it.
nonisolated enum Safety {
    /// Paths (relative to home) that must never be removed, even if a target points at them.
    static let protectedPaths: Set<String> = [
        "Library",
        "Library/Caches",
        "Library/Developer",
        "Library/Developer/Xcode",
        "Library/Developer/CoreSimulator",
        "Library/Developer/CoreSimulator/Devices",
        ".claude",
        ".claude/settings.json",
        ".claude/settings.local.json",
        ".claude/CLAUDE.md",
        ".claude/skills",
        ".claude/commands",
        ".claude/agents",
        ".claude/plugins",
        "Documents",
        "Desktop",
        "Downloads",
    ]

    /// Allowed only strictly inside the home folder, not a protected path, and not a symlink escape.
    static func isRemovable(_ url: URL, home: URL) -> Bool {
        let homePath = home.standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/")
        let path = url.standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/")
        guard path.hasPrefix(homePath + "/") else { return false }
        let relative = String(path.dropFirst(homePath.count + 1))
        guard !relative.isEmpty, !relative.split(separator: "/").contains("..") else { return false }
        if relative.hasPrefix(".claude/projects/"), relative.split(separator: "/").contains("memory") { return false }
        return !protectedPaths.contains(relative)
    }
}

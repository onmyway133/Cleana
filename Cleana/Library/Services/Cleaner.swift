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
        case stillThere(URL)

        var errorDescription: String? {
            switch self {
            case let .notAllowed(url): "Cleana won't remove \(url.path(percentEncoded: false))"
            case .stillThere: "Still there after removing it"
            }
        }
    }

    @concurrent
    func remove(_ item: ScanItem) async throws {
        if case let .worktree(gitDir, head, derivedData) = item.removal {
            try await WorktreeRemover(home: home).remove(item.url, gitDir: gitDir, head: head, derivedData: derivedData)
            return
        }
        guard Safety.isRemovable(item.url, home: home) else { throw Failure.notAllowed(item.url) }
        switch item.removal {
        case .file:
            if deletesPermanently {
                try FileManager.default.removeItem(at: item.url)
            } else {
                try FileManager.default.trashItem(at: item.url, resultingItemURL: nil)
            }
        case .forceDelete:
            try Self.makeWritable(item.url)
            try FileManager.default.removeItem(at: item.url)
        case let .simulator(udid):
            _ = try await Shell.run("/usr/bin/xcrun", ["simctl", "delete", udid])
        case .worktree:
            break
        }
        // Only count space that really left, in case a removal reported success but the item stayed.
        try Self.ensureGone(item.url)
    }

    /// Throws if anything, even a dangling symlink, is still at `url`.
    static func ensureGone(_ url: URL) throws {
        if (try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))) != nil {
            throw Failure.stillThere(url)
        }
    }
}

extension Cleaner {
    /// Adds owner write permission to every folder in the tree so it can be deleted. Never follows symlinks.
    nonisolated static func makeWritable(_ url: URL) throws {
        let fm = FileManager.default
        func addWrite(_ url: URL) {
            guard let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
                  values.isDirectory == true, values.isSymbolicLink != true,
                  let attributes = try? fm.attributesOfItem(atPath: url.path(percentEncoded: false)),
                  let mode = attributes[.posixPermissions] as? NSNumber else { return }
            try? fm.setAttributes([.posixPermissions: NSNumber(value: mode.uint16Value | 0o700)], ofItemAtPath: url.path(percentEncoded: false))
        }
        addWrite(url)
        guard let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey], options: [], errorHandler: { _, _ in true }) else { return }
        for case let child as URL in enumerator {
            addWrite(child)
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
        "Library/Application Support",
        "Library/Containers",
        "Library/Group Containers",
        "Library/Preferences",
        "Documents",
        "Desktop",
        "Downloads",
        "Pictures",
        "Movies",
        "Music",
    ]

    /// Personal data Cleana never reaches into, at any depth.
    static let protectedPrefixes: [String] = [
        "Library/Keychains",
        "Library/Mail",
        "Library/Messages",
        "Library/Calendars",
        "Library/Accounts",
        "Library/Application Support/AddressBook",
        "Library/Mobile Documents",
        "Library/CloudStorage",
        "Library/Autosave Information",
        // AI agent sign-ins, settings and conversations, which have no copy elsewhere.
        ".claude.json",
        ".claude/.credentials.json",
        ".claude/agent-memory",
        ".claude/jobs",
        ".claude/history.jsonl",
        ".codex/auth.json",
        ".codex/config.toml",
        ".codex/history.jsonl",
        ".codex/memories",
        ".codex/worktrees",
        ".gemini/oauth_creds.json",
        ".gemini/google_accounts.json",
        ".gemini/settings.json",
        ".gemini/extensions",
        ".gemini/history",
        ".copilot/session-state",
        ".copilot/config.json",
        ".cursor/projects",
        ".codeium",
        ".local/share/opencode",
        "Library/Application Support/Claude/local-agent-mode-sessions",
        "Library/Application Support/Claude/claude-code-sessions",
        "Library/Application Support/Claude/vm_bundles",
        "Library/Application Support/Zed/db",
        "Library/Application Support/Zed/threads",
    ]

    /// Allowed only strictly inside the home folder and not a protected path,
    /// both as written and after resolving symlinks in its parent folders.
    /// The item itself may be a symlink: removing it removes only the link.
    static func isRemovable(_ url: URL, home: URL) -> Bool {
        isAllowed(url, home: home) && isAllowed(resolvingParent(url), home: home.resolvingSymlinksInPath())
    }

    /// The same URL with symlinks resolved in every folder above it, so a linked parent can't lead outside home.
    static func resolvingParent(_ url: URL) -> URL {
        let url = url.standardizedFileURL
        return url.deletingLastPathComponent().resolvingSymlinksInPath().appending(path: url.lastPathComponent)
    }

    private static func isAllowed(_ url: URL, home: URL) -> Bool {
        let homePath = home.standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/")
        let path = url.standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/")
        guard path.hasPrefix(homePath + "/") else { return false }
        let relative = String(path.dropFirst(homePath.count + 1))
        guard !relative.isEmpty, !relative.split(separator: "/").contains("..") else { return false }
        if relative.hasPrefix(".claude/projects/"), relative.split(separator: "/").contains("memory") { return false }
        if protectedPrefixes.contains(where: { relative == $0 || relative.hasPrefix($0 + "/") }) { return false }
        return !protectedPaths.contains(relative)
    }
}

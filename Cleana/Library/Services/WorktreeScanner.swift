import Foundation
import Synchronization

/// A linked git worktree, like one Claude Code made in `.claude/worktrees`, and the space it takes.
nonisolated struct Worktree: Hashable, Sendable {
    let url: URL
    /// The repository's git folder, shared by all its worktrees, like `App/.git`.
    let commonDir: URL
    /// The branch checked out, without `refs/heads/`. Nil when the worktree is on a detached HEAD.
    let branch: String?
    let head: String?
    let isLocked: Bool
    let lockReason: String?
    /// Git's record is left but the folder is gone.
    let isPrunable: Bool
    var agent: Agent?
    var size: Int64 = 0
    /// Derived Data folders Xcode built for a project inside this worktree.
    var derivedData: [URL] = []
    var derivedDataSize: Int64 = 0
    var lastModified: Date?

    var totalSize: Int64 { size + derivedDataSize }

    /// The main worktree, the folder holding `.git`. Nil for a bare repository.
    var repo: URL? {
        commonDir.lastPathComponent == ".git" ? commonDir.deletingLastPathComponent() : nil
    }

    /// The tool that made a worktree, told by where it lives or how its branch is named.
    enum Agent: String, Hashable, Sendable {
        case claude = "Claude Code"
        case codex = "Codex"
        case conductor = "Conductor"
        case paradev = "Paradev"
        case cursor = "Cursor"

        init?(path: String, branch: String?) {
            let branch = branch ?? ""
            if path.contains("/.claude/worktrees/") || path.contains("/.claude-worktrees/") || branch.hasPrefix("worktree-") || branch.hasPrefix("claude/") {
                self = .claude
            } else if path.contains("/.codex/worktrees/") || branch.hasPrefix("codex/") {
                self = .codex
            } else if path.contains("/conductor/workspaces/") {
                self = .conductor
            } else if path.contains("/.paradev/worktrees/") || path.contains("/.superset/") {
                self = .paradev
            } else if path.contains("/.cursor/worktrees/") || path.contains("/.grok/worktrees/") {
                self = .cursor
            } else {
                return nil
            }
        }
    }
}

/// Finds every linked git worktree in the user's project folders and the folders AI agents keep theirs in,
/// by asking git (`git worktree list`) in each repository found.
nonisolated enum WorktreeScanner {
    static let git = "/usr/bin/git"

    /// Folders, relative to home, where agents put worktrees outside the repository.
    static let agentRoots = [
        ".codex/worktrees", "conductor/workspaces", ".paradev/worktrees", ".cursor/worktrees", ".grok/worktrees", ".claude-worktrees",
    ]

    /// Whether a real git can run. Without Xcode or the Command Line Tools, `/usr/bin/git` is a stub that
    /// shows an install dialog, so nothing calls it then.
    @concurrent
    static func isGitAvailable() async -> Bool {
        guard let output = try? await Shell.execute("/usr/bin/xcode-select", ["-p"], timeout: .seconds(10)) else { return false }
        return output.status == 0 && FileManager.default.fileExists(atPath: output.text)
    }

    /// Every linked worktree, measured, with the Derived Data Xcode built for it. The main worktrees aren't included.
    @concurrent
    static func find(roots: [URL], home: URL) async -> [Worktree] {
        let searchRoots = roots + agentRoots.map { home.appending(path: $0) }
        let gitDirs = repositories(in: searchRoots)
        var worktrees: [Worktree] = []
        await withTaskGroup(of: [Worktree].self) { group in
            var pending = gitDirs.makeIterator()
            func addNext() {
                guard let gitDir = pending.next() else { return }
                group.addTask { await linkedWorktrees(of: gitDir) }
            }
            for _ in 0..<8 { addNext() }
            for await found in group {
                worktrees += found
                addNext()
            }
        }
        return measure(worktrees, derivedData: derivedDataFolders(home: home))
    }

    /// The linked worktrees git records for the repository whose git folder is `gitDir`.
    @concurrent
    static func linkedWorktrees(of gitDir: URL) async -> [Worktree] {
        guard let output = try? await Shell.run(git, ["--git-dir", gitDir.path(percentEncoded: false), "worktree", "list", "--porcelain"], timeout: .seconds(20)) else { return [] }
        return parse(String(decoding: output, as: UTF8.self)).dropFirst().compactMap { entry in
            guard !entry.isBare else { return nil }
            let url = URL(filePath: entry.path, directoryHint: .isDirectory)
            return Worktree(
                url: url, commonDir: gitDir, branch: entry.branch, head: entry.head,
                isLocked: entry.isLocked, lockReason: entry.lockReason, isPrunable: entry.isPrunable,
                agent: Worktree.Agent(path: entry.path, branch: entry.branch)
            )
        }
    }

    // MARK: - Porcelain

    /// One block of `git worktree list --porcelain`.
    struct Entry: Equatable, Sendable {
        var path: String
        var head: String?
        var branch: String?
        var isBare = false
        var isLocked = false
        var lockReason: String?
        var isPrunable = false
    }

    /// Parses `git worktree list --porcelain`. The first entry is always the main worktree.
    static func parse(_ text: String) -> [Entry] {
        var entries: [Entry] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let (key, value) = split(line)
            if key == "worktree" {
                entries.append(Entry(path: value ?? ""))
                continue
            }
            guard !entries.isEmpty else { continue }
            switch key {
            case "HEAD": entries[entries.count - 1].head = value
            case "branch": entries[entries.count - 1].branch = value.map { $0.hasPrefix("refs/heads/") ? String($0.dropFirst(11)) : $0 }
            case "bare": entries[entries.count - 1].isBare = true
            case "locked":
                entries[entries.count - 1].isLocked = true
                entries[entries.count - 1].lockReason = value
            case "prunable": entries[entries.count - 1].isPrunable = true
            default: break
            }
        }
        return entries
    }

    private static func split(_ line: Substring) -> (String, String?) {
        guard let space = line.firstIndex(of: " ") else { return (String(line), nil) }
        return (String(line[..<space]), String(line[line.index(after: space)...]))
    }

    // MARK: - Repositories

    /// Git folders of the repositories under `roots`, each once. A worktree found on its own, like one in
    /// `~/.codex/worktrees`, leads to the repository it belongs to.
    static func repositories(in roots: [URL]) -> [URL] {
        var found: [URL] = []
        var seen = Set<String>()
        var visited = Set<String>()
        func add(_ gitDir: URL) {
            if seen.insert(gitDir.standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/")).inserted {
                found.append(gitDir.standardizedFileURL)
            }
        }
        func walk(_ folder: URL, depth: Int) {
            guard depth <= ProjectIndex.maxDepth, !Task.isCancelled else { return }
            guard visited.insert(folder.standardizedFileURL.path(percentEncoded: false)).inserted else { return }
            let dotGit = folder.appending(path: ".git")
            if let values = try? dotGit.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey]) {
                if values.isDirectory == true {
                    add(dotGit)
                } else if values.isRegularFile == true, let gitDir = commonDir(fromGitFile: dotGit) {
                    add(gitDir)
                }
                // Repositories inside a repository are rare, and walking a big one is slow.
                return
            }
            guard let children = try? FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey], options: []
            ) else { return }
            for child in children {
                let name = child.lastPathComponent
                guard !name.hasPrefix("."), !ProjectIndex.skippedFolderNames.contains(name) else { continue }
                let values = try? child.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey])
                guard values?.isDirectory == true, values?.isSymbolicLink != true, values?.isPackage != true else { continue }
                walk(child, depth: depth + 1)
            }
        }
        for root in roots { walk(root, depth: 0) }
        return found
    }

    /// The shared git folder a linked worktree's `.git` file leads to, through `gitdir:` and the `commondir` file in it.
    static func commonDir(fromGitFile file: URL) -> URL? {
        guard let text = try? String(contentsOf: file, encoding: .utf8),
              let line = text.split(separator: "\n").first(where: { $0.hasPrefix("gitdir:") }) else { return nil }
        let path = line.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespaces)
        let gitDir = path.hasPrefix("/")
            ? URL(filePath: path, directoryHint: .isDirectory)
            : file.deletingLastPathComponent().appending(path: path, directoryHint: .isDirectory)
        if let common = try? String(contentsOf: gitDir.appending(path: "commondir"), encoding: .utf8) {
            let relative = common.trimmingCharacters(in: .whitespacesAndNewlines)
            let url = relative.hasPrefix("/") ? URL(filePath: relative) : gitDir.appending(path: relative, directoryHint: .isDirectory)
            return url.standardizedFileURL
        }
        // A worktree's git folder sits in `<common>/worktrees/<name>`. Anything else, like a submodule, is its own repository.
        let parent = gitDir.deletingLastPathComponent()
        return parent.lastPathComponent == "worktrees" ? parent.deletingLastPathComponent().standardizedFileURL : gitDir.standardizedFileURL
    }

    // MARK: - Derived Data

    /// Derived Data folders with the workspace path Xcode recorded in each, from the default and a custom absolute location.
    static func derivedDataFolders(home: URL) -> [(folder: URL, workspace: URL)] {
        var folders = [home.appending(path: XcodeDerivedData.defaultPath)]
        if case let .absolute(custom) = XcodeDerivedData.location { folders.append(custom) }
        return folders.flatMap { folder in
            let children = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
            return children.compactMap { child in XcodeDerivedData.workspace(of: child).map { (child, $0) } }
        }
    }

    /// Whether `path` is `folder` or inside it, without `/a/wt` matching `/a/wt2`.
    static func isInside(_ path: URL, _ folder: URL) -> Bool {
        let folder = folder.standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/")
        let path = path.standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/")
        return path == folder || path.hasPrefix(folder + "/")
    }

    /// Whether two paths name the same folder, even when one goes through `/private` or a symlink, or no longer exists.
    static func isSame(_ lhs: URL, _ rhs: URL) -> Bool {
        // A folder that's gone can't be resolved, so its parent is, and `/private/var` is written as `/var` either way.
        func resolved(_ url: URL) -> String {
            let path = Safety.resolvingParent(url).path(percentEncoded: false).trimmingSuffix("/")
            for prefix in ["/private/var/", "/private/tmp/", "/private/etc/"] where path.hasPrefix(prefix) {
                return String(path.dropFirst("/private".count))
            }
            return path
        }
        return resolved(lhs) == resolved(rhs)
    }

    /// Sizes and dates for every worktree, plus the Derived Data built inside each one.
    private static func measure(_ worktrees: [Worktree], derivedData: [(folder: URL, workspace: URL)]) -> [Worktree] {
        var result = worktrees
        for index in result.indices {
            result[index].derivedData = derivedData.filter { isInside($0.workspace, result[index].url) }.map(\.folder)
        }
        // Measuring is blocking file system work, so it runs on GCD threads rather than the Swift task pool.
        let snapshot = result
        let sizes = Mutex([(worktree: Int64, derivedData: Int64, lastModified: Date?)](repeating: (0, 0, nil), count: snapshot.count))
        DispatchQueue.concurrentPerform(iterations: snapshot.count) { index in
            let measurement = DiskUsage.measure(snapshot[index].url)
            let derived = snapshot[index].derivedData.map(DiskUsage.measure)
            let lastModified = ([measurement.lastModified] + derived.map(\.lastModified)).compactMap(\.self).max()
            sizes.withLock { $0[index] = (measurement.size, derived.reduce(0) { $0 + $1.size }, lastModified) }
        }
        let measured = sizes.withLock { $0 }
        for index in result.indices {
            result[index].size = measured[index].worktree
            result[index].derivedDataSize = measured[index].derivedData
            result[index].lastModified = measured[index].lastModified
        }
        return result
    }
}

import Darwin
import Foundation

/// Whether a worktree can go: merged and clean, or holding work that only lives there.
nonisolated enum WorktreeStatus: Hashable, Sendable {
    /// Its commits are on the base branch, by merge, rebase or squash, or a GitHub pull request with its exact tip merged.
    case merged(pullRequest: Int?)
    /// It never got a commit of its own, like an agent worktree that was opened and left.
    case nothingNew
    /// Pushed commits that aren't on the base branch yet, like an open pull request.
    case notMerged
    /// Commits that are on no remote.
    case unpushed(Int)
    /// Uncommitted or untracked files.
    case changes
    case locked(reason: String?)
    /// Git still records it, but the folder is gone.
    case missing
    /// Git couldn't read it.
    case unknown

    var title: String {
        switch self {
        case let .merged(pullRequest): pullRequest.map { "#\($0) merged" } ?? "Merged"
        case .nothingNew: "No new commits"
        case .notMerged: "Not merged"
        case let .unpushed(count): count == 1 ? "1 unpushed commit" : "\(count) unpushed commits"
        case .changes: "Uncommitted changes"
        case .locked: "Locked"
        case .missing: "Folder gone"
        case .unknown: "Unreadable"
        }
    }

    /// Selected after a scan: nothing in it is lost by removing it.
    var isPreselected: Bool {
        switch self {
        case .merged, .nothingNew, .missing: true
        default: false
        }
    }

    /// Why it can't be selected, or nil when it can.
    var blockedReason: String? {
        switch self {
        case .changes: "Has uncommitted changes"
        case let .unpushed(count): count == 1 ? "Has a commit that isn't pushed" : "Has \(count) commits that aren't pushed"
        case let .locked(reason): reason.map { "Locked: \($0)" } ?? "Locked by git"
        case .unknown: "Git couldn't read it"
        default: nil
        }
    }
}

nonisolated extension Worktree {
    /// Locked by a process that has ended, like `claude session x (pid 123)` after the session quit.
    /// Claude Code releases these itself on its next sweep, so they don't count as locked.
    var hasStaleLock: Bool {
        guard isLocked, let reason = lockReason,
              let match = reason.firstMatch(of: /pid (\d+)/), let pid = pid_t(match.1) else { return false }
        return kill(pid, 0) != 0 && errno == ESRCH
    }
}

/// Reads worktree statuses with git, and with the GitHub CLI when it's installed and signed in.
/// Status is as of each repository's last fetch, since fetching would need the network and change remote refs.
nonisolated struct WorktreeChecker: Sendable {
    /// The `gh` program, when it's installed and signed in.
    let gh: String?

    static let ghPaths = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh"]

    static let gitEnvironment = [
        // `commit-tree` in the squash check needs a name, and no prompt or index lock may come from Cleana.
        "GIT_AUTHOR_NAME": "Cleana", "GIT_AUTHOR_EMAIL": "cleana@localhost",
        "GIT_COMMITTER_NAME": "Cleana", "GIT_COMMITTER_EMAIL": "cleana@localhost",
        "GIT_TERMINAL_PROMPT": "0", "GIT_OPTIONAL_LOCKS": "0",
    ]

    @concurrent
    static func make(usesGitHub: Bool = true) async -> WorktreeChecker {
        guard usesGitHub, let path = ghPaths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            return WorktreeChecker(gh: nil)
        }
        let output = try? await Shell.execute(path, ["auth", "status", "--hostname", "github.com"], environment: ghEnvironment, timeout: .seconds(15))
        return WorktreeChecker(gh: output?.status == 0 ? path : nil)
    }

    static let ghEnvironment = ["GH_PROMPT_DISABLED": "1", "GH_NO_UPDATE_NOTIFIER": "1", "NO_COLOR": "1"]

    /// What every worktree of one repository is compared against.
    struct Base: Sendable {
        /// Like `origin/main`, or the main worktree's branch when there's no remote.
        let ref: String
        /// Commits on the base's first-parent line, to tell a branch with no commits from a merged one.
        let firstParent: Set<String>
        let isGitHub: Bool
    }

    /// Every worktree with its status, a few at a time.
    @concurrent
    func statuses(of worktrees: [Worktree]) async -> [(Worktree, WorktreeStatus)] {
        var bases: [URL: Base?] = [:]
        for commonDir in Set(worktrees.map(\.commonDir)) {
            bases[commonDir] = await base(of: commonDir)
        }
        let found = await withTaskGroup(of: (Int, WorktreeStatus).self) { group in
            var pending = worktrees.enumerated().makeIterator()
            func addNext() {
                guard let (index, worktree) = pending.next() else { return }
                let base = bases[worktree.commonDir] ?? nil
                group.addTask { (index, await status(of: worktree, base: base)) }
            }
            for _ in 0..<6 { addNext() }
            var result: [Int: WorktreeStatus] = [:]
            for await (index, status) in group {
                result[index] = status
                addNext()
            }
            return result
        }
        return worktrees.enumerated().map { ($0.element, found[$0.offset] ?? .unknown) }
    }

    /// The remote's default branch, falling back to `origin/main`, `origin/master`, then the main worktree's branch.
    @concurrent
    func base(of commonDir: URL) async -> Base? {
        var ref: String?
        if let head = await git(commonDir, ["symbolic-ref", "--short", "refs/remotes/origin/HEAD"]), head.status == 0, !head.text.isEmpty {
            ref = head.text
        } else {
            for candidate in ["origin/main", "origin/master"] {
                if let check = await git(commonDir, ["rev-parse", "--verify", "--quiet", candidate]), check.status == 0 {
                    ref = candidate
                    break
                }
            }
        }
        if ref == nil, let head = await git(commonDir, ["symbolic-ref", "--short", "HEAD"]), head.status == 0, !head.text.isEmpty {
            ref = head.text
        }
        guard let ref else { return nil }
        let line = await git(commonDir, ["rev-list", "--first-parent", "--max-count=5000", ref])
        let url = await git(commonDir, ["config", "--get", "remote.origin.url"])
        return Base(ref: ref, firstParent: Set(line?.lines ?? []), isGitHub: url?.text.contains("github.com") == true)
    }

    @concurrent
    func status(of worktree: Worktree, base: Base?) async -> WorktreeStatus {
        if worktree.isPrunable || !FileManager.default.fileExists(atPath: worktree.url.path(percentEncoded: false)) {
            return .missing
        }
        if worktree.isLocked, !worktree.hasStaleLock {
            return .locked(reason: worktree.lockReason)
        }
        guard let changes = await git(worktree.url, ["status", "--porcelain"], inWorktree: true), changes.status == 0 else { return .unknown }
        if !changes.text.isEmpty { return .changes }
        guard let head = worktree.head, let base else { return .unknown }
        let dir = worktree.commonDir

        let pullRequest = await mergedPullRequest(of: worktree, base: base)
        if await isAncestor(head, of: base.ref, in: dir) {
            if let pullRequest { return .merged(pullRequest: pullRequest) }
            return base.firstParent.contains(head) ? .nothingNew : .merged(pullRequest: nil)
        }
        if let pullRequest { return .merged(pullRequest: pullRequest) }
        if await isCherryPicked(head, onto: base.ref, in: dir) { return .merged(pullRequest: nil) }
        if await isSquashMerged(head, into: base.ref, in: dir) { return .merged(pullRequest: nil) }

        // Not merged: commits only here count as unpushed. A detached worktree's would be left unreachable.
        if worktree.branch != nil, let ahead = await git(worktree.url, ["rev-list", "--count", "@{upstream}..HEAD"], inWorktree: true), ahead.status == 0 {
            let count = Int(ahead.text) ?? 0
            return count > 0 ? .unpushed(count) : .notMerged
        }
        let count = Int(await git(dir, ["rev-list", "--count", "\(base.ref)..\(head)"])?.text ?? "") ?? 0
        return .unpushed(max(count, 1))
    }

    // MARK: - Checks

    /// A merge commit or fast-forward put the commit on the base.
    func isAncestor(_ commit: String, of base: String, in dir: URL) async -> Bool {
        await git(dir, ["merge-base", "--is-ancestor", commit, base])?.status == 0
    }

    /// Every commit has a copy with the same diff on the base, like after a rebase merge.
    func isCherryPicked(_ commit: String, onto base: String, in dir: URL) async -> Bool {
        guard let output = await git(dir, ["cherry", base, commit]), output.status == 0 else { return false }
        let lines = output.lines
        return !lines.isEmpty && lines.allSatisfy { $0.hasPrefix("-") }
    }

    /// The branch's whole diff, as one commit, is on the base, like after a squash merge.
    func isSquashMerged(_ commit: String, into base: String, in dir: URL) async -> Bool {
        guard let mergeBase = await git(dir, ["merge-base", base, commit]), mergeBase.status == 0, !mergeBase.text.isEmpty,
              let squashed = await git(dir, ["commit-tree", "\(commit)^{tree}", "-p", mergeBase.text, "-m", "Cleana squash check"]),
              squashed.status == 0, !squashed.text.isEmpty else { return false }
        return await isCherryPicked(squashed.text, onto: base, in: dir)
    }

    /// A merged GitHub pull request whose head is exactly this worktree's tip, so later commits aren't hidden.
    func mergedPullRequest(of worktree: Worktree, base: Base) async -> Int? {
        guard let gh, base.isGitHub, let branch = worktree.branch, let head = worktree.head, let repo = worktree.repo else { return nil }
        guard let output = try? await Shell.execute(
            gh, ["pr", "list", "--head", branch, "--state", "merged", "--json", "number,headRefOid", "--limit", "10"],
            environment: Self.ghEnvironment, directory: repo, timeout: .seconds(20)
        ), output.status == 0 else { return nil }
        struct PullRequest: Decodable {
            let number: Int
            let headRefOid: String
        }
        let pulls = (try? JSONDecoder().decode([PullRequest].self, from: output.data)) ?? []
        return pulls.first { $0.headRefOid == head }?.number
    }

    /// Runs git on a repository's shared git folder, or inside a worktree for its own state, like `status`.
    func git(_ folder: URL, _ arguments: [String], inWorktree: Bool = false) async -> Shell.Output? {
        let location = inWorktree ? ["-C", folder.path(percentEncoded: false)] : ["--git-dir", folder.path(percentEncoded: false)]
        return try? await Shell.execute(WorktreeScanner.git, location + arguments, environment: Self.gitEnvironment, timeout: .seconds(30))
    }
}

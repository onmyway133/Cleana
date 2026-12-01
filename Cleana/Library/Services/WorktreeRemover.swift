import Foundation

/// Removes a linked worktree: checks it again, moves its folder and Derived Data to the Trash, then has git forget it.
/// The branch is kept, so its commits stay reachable.
nonisolated struct WorktreeRemover: Sendable {
    let home: URL

    enum Failure: LocalizedError {
        case notAWorktree
        case moved
        case blocked(String)
        case pruneFailed

        var errorDescription: String? {
            switch self {
            case .notAWorktree: "Git no longer records it as a worktree"
            case .moved: "Skipped, it got new commits since the scan"
            case let .blocked(reason): "Skipped, \(reason.prefix(1).lowercased() + reason.dropFirst())"
            case .pruneFailed: "Moved to the Trash, but git couldn't forget it. Run git worktree prune in the repository."
            }
        }
    }

    @concurrent
    func remove(_ url: URL, gitDir: URL, head: String?, derivedData: [URL]) async throws {
        let checker = WorktreeChecker(gh: nil)
        let current = await WorktreeScanner.linkedWorktrees(of: gitDir)
        guard let worktree = current.first(where: { WorktreeScanner.isSame($0.url, url) }) else {
            throw Failure.notAWorktree
        }
        let exists = FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
        if exists {
            guard worktree.head == head else { throw Failure.moved }
            // Only what can change between scan and clean blocks here: new files, or a session locking it.
            // Merge status needs no second look, since the commit is the same.
            if worktree.isLocked, !worktree.hasStaleLock {
                throw Failure.blocked(WorktreeStatus.locked(reason: worktree.lockReason).blockedReason ?? "Locked")
            }
            guard let changes = await checker.git(url, ["status", "--porcelain"], inWorktree: true), changes.status == 0 else {
                throw Failure.blocked(WorktreeStatus.unknown.blockedReason ?? "")
            }
            if !changes.text.isEmpty {
                throw Failure.blocked(WorktreeStatus.changes.blockedReason ?? "")
            }
            guard Safety.isRemovable(url, home: home) else { throw Cleaner.Failure.notAllowed(url) }
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            try Cleaner.ensureGone(url)
            for folder in derivedData where Safety.isRemovable(folder, home: home) {
                // Best effort: the worktree is what was asked for, and Derived Data may already be gone.
                try? FileManager.default.trashItem(at: folder, resultingItemURL: nil)
            }
        }
        if worktree.isLocked, worktree.hasStaleLock {
            _ = await checker.git(gitDir, ["worktree", "unlock", url.path(percentEncoded: false)])
        }
        guard let pruned = await checker.git(gitDir, ["worktree", "prune"]), pruned.status == 0 else { throw Failure.pruneFailed }
    }
}

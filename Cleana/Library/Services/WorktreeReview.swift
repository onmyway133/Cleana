import Foundation

/// The Worktrees review page's scan: every linked worktree as a row with its status, merged ones selected.
nonisolated enum WorktreeReview {
    @concurrent
    static func scan() async -> ReviewScan {
        guard await WorktreeScanner.isGitAvailable() else {
            return ReviewScan(items: [], unavailable: "Worktrees need git. Install Xcode or the Command Line Tools, then scan again.")
        }
        let roots = await MainActor.run { Settings.shared.projectRoots }
        let home = FileManager.default.homeDirectoryForCurrentUser
        let worktrees = await WorktreeScanner.find(roots: roots, home: home)
        let checker = await WorktreeChecker.make()
        let statuses = await checker.statuses(of: worktrees)
        return reviewScan(statuses, home: home)
    }

    static func reviewScan(_ statuses: [(Worktree, WorktreeStatus)], home: URL) -> ReviewScan {
        var scan = ReviewScan(items: [])
        let sorted = statuses.sorted { lhs, rhs in
            if lhs.1.isPreselected != rhs.1.isPreselected { return lhs.1.isPreselected }
            return lhs.0.totalSize > rhs.0.totalSize
        }
        for (worktree, status) in sorted {
            let item = item(for: worktree, status: status, home: home)
            scan.items.append(item)
            if let repo = worktree.repo { scan.icons[item.url] = repo }
            if status.isPreselected { scan.preselected.insert(item.url) }
            if let reason = status.blockedReason { scan.blocked[item.url] = reason }
            scan.badges[item.url] = ReviewBadge(text: status.title, tone: tone(of: status))
        }
        return scan
    }

    static func item(for worktree: Worktree, status: WorktreeStatus, home: URL) -> ScanItem {
        var parts: [String] = []
        let repoName = (worktree.repo ?? worktree.commonDir).lastPathComponent
        parts.append(repoName)
        if let agent = worktree.agent { parts.append(agent.rawValue) }
        if worktree.branch == nil, let head = worktree.head { parts.append("Detached at \(head.prefix(7))") }
        if status == .missing {
            parts.append("Only git's record is left")
        } else if worktree.derivedDataSize > 0 {
            parts.append("incl. \(worktree.derivedDataSize.byteText) Derived Data")
        }
        return ScanItem(
            url: worktree.url,
            name: worktree.branch ?? worktree.url.lastPathComponent,
            detail: parts.joined(separator: " · "),
            size: worktree.totalSize,
            lastModified: worktree.lastModified,
            removal: .worktree(gitDir: worktree.commonDir, head: worktree.head, derivedData: worktree.derivedData)
        )
    }

    static func tone(of status: WorktreeStatus) -> ReviewBadge.Tone {
        if status.isPreselected { return .good }
        return status.blockedReason == nil ? .neutral : .warning
    }

    /// Checked right before each worktree is removed: a terminal, agent session or app working in it keeps it.
    @MainActor
    static func inUseReason(_ item: ScanItem) -> String? {
        let running = RunningApps.processFolders()
        let isUsed = running.contains { WorktreeScanner.isInside(URL(filePath: $0), item.url) }
        return isUsed ? "Skipped while a program is open in it" : nil
    }
}

import Foundation

/// One deletable thing found during a scan: a folder, a file, or a simulator.
nonisolated struct ScanItem: Identifiable, Hashable, Sendable {
    var id: URL { url }
    let url: URL
    let name: String
    /// Extra context, like the project a `node_modules` folder belongs to.
    let detail: String?
    let size: Int64
    let lastModified: Date?
    let removal: Removal

    init(url: URL, name: String? = nil, detail: String? = nil, size: Int64, lastModified: Date?, removal: Removal = .file) {
        self.url = url
        self.name = name ?? url.lastPathComponent
        self.detail = detail
        self.size = size
        self.lastModified = lastModified
        self.removal = removal
    }

    enum Removal: Hashable, Sendable {
        case file
        /// Read-only trees like the Go module cache: made writable, then deleted without the Trash.
        case forceDelete
        case simulator(udid: String)
        /// A linked git worktree: its folder and Derived Data go to the Trash, then git forgets it.
        /// `head` is the commit it was on when scanned, so one that moved on is left alone.
        case worktree(gitDir: URL, head: String?, derivedData: [URL])
    }

    func with(removal: Removal) -> ScanItem {
        ScanItem(url: url, name: name, detail: detail, size: size, lastModified: lastModified, removal: removal)
    }

    /// Whether the item hasn't been touched for `days` days. Unknown dates count as stale.
    func isStale(afterDays days: Int, now: Date) -> Bool {
        guard let lastModified else { return true }
        return now.timeIntervalSince(lastModified) >= TimeInterval(days) * 86_400
    }
}

/// What a scan found for one target.
nonisolated struct TargetResult: Sendable {
    let target: CleanTarget
    let items: [ScanItem]

    var totalSize: Int64 { items.reduce(0) { $0 + $1.size } }
}

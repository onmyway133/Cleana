import Foundation
import SFSafeSymbols

/// One kind of junk Cleana knows how to find, like "Derived Data".
nonisolated struct CleanTarget: Identifiable, Hashable, Sendable {
    let id: String
    let category: CleanCategory
    let title: String
    let subtitle: String
    let symbol: SFSymbol
    let source: Source
    /// Which found items start out selected after a scan.
    let preselect: Preselect
    /// How found items are removed.
    let removal: ScanItem.Removal
    /// What uses these items, so cleaning skips them while it's running.
    let inUse: [InUse]

    init(
        id: String,
        category: CleanCategory,
        title: String,
        subtitle: String,
        symbol: SFSymbol,
        source: Source,
        preselect: Preselect = .all,
        removal: ScanItem.Removal = .file,
        inUse: [InUse] = []
    ) {
        self.id = id
        self.category = category
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self.source = source
        self.preselect = preselect
        self.removal = removal
        self.inUse = inUse
    }

    enum Source: Hashable, Sendable {
        /// Every direct child of these folders (relative to home) is one item, except `excluding` names.
        case contents([String], excluding: Set<String> = [])
        /// Every child of every child of these folders is one item, like sessions inside project folders.
        case grandchildren([String], excluding: Set<String> = [])
        /// Each of these paths (relative to home) is one item if it exists.
        case paths([String])
        /// Version folders or files inside these folders (relative to home), except the newest and the one
        /// `current` names. When `current` is set but can't be read, nothing is offered.
        case versions([String], current: CurrentVersion? = nil)
        /// Build output and dependency folders inside projects under the user's project folders.
        case projectArtifacts([ProjectRule])
        /// Xcode Derived Data, wherever Xcode's Locations setting puts it.
        case xcodeDerivedData
        /// Simulators from `simctl`, either the ones the installed Xcode no longer supports or the usable ones.
        case simulators(available: Bool)
    }

    /// Where a tool records which of its versions is the active one, relative to home.
    enum CurrentVersion: Hashable, Sendable {
        /// A symlink like `.local/bin/claude` pointing at a version or a file inside one.
        case link(String)
        /// A text file holding the version name, like Claude's `.sdk-version`.
        case file(String)
    }

    enum InUse: Hashable, Sendable {
        /// The app called `name` uses the items, or only those inside `folder` (relative to home) when set.
        case app(name: String, bundleIDs: [String] = [], processes: [String] = [], folder: String? = nil)
        /// Items written to within this many minutes are still being used, like an open session transcript.
        case recentlyWritten(minutes: Int)
        /// Items holding the program of a running process, like the Claude Code build an open session runs.
        case runningExecutable

        static let xcode = InUse.app(name: "Xcode", bundleIDs: ["com.apple.dt.Xcode"], processes: ["xcodebuild", "XCBBuildService"])
        static let claudeApp = InUse.app(name: "Claude", bundleIDs: ["com.anthropic.claudefordesktop"])
        static let codexApp = InUse.app(name: "Codex", bundleIDs: ["com.openai.codex"])
        static let zed = InUse.app(name: "Zed", bundleIDs: ["dev.zed.Zed"], processes: ["zed"])
    }

    /// Why `item` shouldn't be removed right now, or nil when nothing is using it.
    /// `modified` reads the item's latest change at clean time, since the scan may be old.
    func inUseReason(
        for item: ScanItem, running: RunningApps, home: URL, now: Date,
        modified: (URL) -> Date? = { DiskUsage.measure($0).lastModified }
    ) -> String? {
        for rule in inUse {
            switch rule {
            case let .app(name, bundleIDs, processes, folder):
                if let folder {
                    let base = home.appending(path: folder).standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/")
                    let path = item.url.standardizedFileURL.path(percentEncoded: false)
                    guard path == base || path.hasPrefix(base + "/") else { continue }
                }
                if bundleIDs.contains(where: running.bundleIDs.contains) || processes.contains(where: running.processNames.contains) {
                    return "Skipped while \(name) is open"
                }
            case let .recentlyWritten(minutes):
                if let date = modified(item.url), now.timeIntervalSince(date) < TimeInterval(minutes) * 60 {
                    return "Skipped, changed in the last \(minutes) minutes"
                }
            case .runningExecutable:
                let path = item.url.standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/")
                if running.executablePaths.contains(where: { $0 == path || $0.hasPrefix(path + "/") }) {
                    return "Skipped while a running program uses it"
                }
            }
        }
        return nil
    }

    enum Preselect: Hashable, Sendable {
        case all
        case none
        /// Items untouched for at least this many days.
        case staleAfter(days: Int)
        /// Everything except the most recently modified item, like older device support versions.
        case allButNewest
    }

    /// The items of `items` this target selects after a scan.
    func preselected(_ items: [ScanItem], now: Date) -> Set<URL> {
        switch preselect {
        case .all:
            return Set(items.map(\.url))
        case .none:
            return []
        case let .staleAfter(days):
            return Set(items.filter { $0.isStale(afterDays: days, now: now) }.map(\.url))
        case .allButNewest:
            let newest = items.max { ($0.lastModified ?? .distantPast) < ($1.lastModified ?? .distantPast) }
            return Set(items.filter { $0.url != newest?.url }.map(\.url))
        }
    }
}

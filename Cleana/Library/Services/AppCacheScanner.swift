import AppKit
import Synchronization

/// Every app's folder in `~/Library/Caches`, except the ones a dev tool target already cleans.
nonisolated enum AppCacheScanner {
    /// Folders smaller than this aren't worth a row.
    static let minimumSize: Int64 = 1_000_000

    /// Squirrel keeps an app's downloaded updates in `<bundle id>.ShipIt`.
    static let updateSuffix = ".ShipIt"

    @concurrent
    static func scan() async -> ReviewScan {
        await scan(home: FileManager.default.homeDirectoryForCurrentUser)
    }

    @concurrent
    static func scan(home: URL) async -> ReviewScan {
        let caches = home.appending(path: "Library/Caches")
        let covered = coveredPatterns()
        let children = (try? FileManager.default.contentsOfDirectory(
            at: caches, includingPropertiesForKeys: [.isSymbolicLinkKey], options: [.skipsHiddenFiles]
        )) ?? []
        let folders = children.filter { url in
            let name = url.lastPathComponent
            guard name != Bundle.main.bundleIdentifier, !isCovered(name, by: covered) else { return false }
            return (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink != true
        }

        // Measuring is blocking file system work, so it runs on GCD threads rather than the Swift task pool.
        let measured = Mutex([DiskUsage.Measurement?](repeating: nil, count: folders.count))
        DispatchQueue.concurrentPerform(iterations: folders.count) { index in
            let measurement = DiskUsage.measure(folders[index])
            measured.withLock { $0[index] = measurement }
        }
        let measurements = measured.withLock { $0 }

        var items: [ScanItem] = []
        var icons: [URL: URL] = [:]
        for (folder, measurement) in zip(folders, measurements) {
            guard let measurement, measurement.size >= minimumSize else { continue }
            let label = label(for: folder.lastPathComponent)
            if let app = label.app { icons[folder] = app }
            items.append(ScanItem(url: folder, name: label.name, detail: label.detail, size: measurement.size, lastModified: measurement.lastModified))
        }
        return ReviewScan(items: items.sorted { $0.size > $1.size }, icons: icons)
    }

    /// Patterns for the folder names right under `Library/Caches` that some catalog target points into.
    /// A target inside a folder, like `Google/AndroidStudio*`, covers the whole folder, so nothing shows twice.
    static func coveredPatterns(targets: [CleanTarget] = Catalog.targets) -> [String] {
        let prefix = "Library/Caches/"
        let paths = targets.flatMap { target -> [String] in
            switch target.source {
            case let .paths(paths), let .contents(paths, _), let .grandchildren(paths, _), let .versions(paths, _): paths
            default: []
            }
        }
        return Array(Set(paths.compactMap { path in
            guard path.hasPrefix(prefix) else { return nil }
            return path.dropFirst(prefix.count).split(separator: "/").first.map(String.init)
        }))
    }

    static func isCovered(_ name: String, by patterns: [String]) -> Bool {
        patterns.contains { fnmatch($0, name, 0) == 0 }
    }

    /// The installed app's name when the folder is named after its bundle id, otherwise the folder name.
    private static func label(for folder: String) -> (name: String, detail: String?, app: URL?) {
        let isUpdates = folder.hasSuffix(updateSuffix)
        let bundleID = isUpdates ? String(folder.dropLast(updateSuffix.count)) : folder
        guard bundleID.contains("."), let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            return (folder, isUpdates ? "Downloaded updates" : nil, nil)
        }
        let info = Bundle(url: app)?.infoDictionary ?? [:]
        let name = (info["CFBundleDisplayName"] as? String)
            ?? (info["CFBundleName"] as? String)
            ?? app.deletingPathExtension().lastPathComponent
        return (isUpdates ? "\(name) Updates" : name, folder, app)
    }

    /// Why a cache folder can't go right now: its app is open. Matched by bundle id or app name.
    @MainActor
    static func inUseReason(_ item: ScanItem) -> String? {
        let folder = item.url.lastPathComponent.lowercased()
        for app in NSWorkspace.shared.runningApplications {
            let id = app.bundleIdentifier?.lowercased()
            let name = app.localizedName?.lowercased()
            if let id, folder == id || folder.hasPrefix(id + ".") {
                return "Skipped while \(app.localizedName ?? id) is open"
            }
            if let name, folder == name {
                return "Skipped while \(app.localizedName ?? name) is open"
            }
        }
        return nil
    }
}

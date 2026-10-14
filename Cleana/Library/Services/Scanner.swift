import Foundation

/// Finds the items for each cleaning target. Runs off the main actor.
nonisolated struct Scanner: Sendable {
    let home: URL
    let projectRoots: [URL]

    init(home: URL = FileManager.default.homeDirectoryForCurrentUser, projectRoots: [URL]) {
        self.home = home
        self.projectRoots = projectRoots
    }

    @concurrent
    func scan(_ target: CleanTarget) async -> TargetResult {
        let items: [ScanItem]
        switch target.source {
        case let .contents(paths, excluding):
            let urls = paths.flatMap { children(of: home.appending(path: $0)) }
            items = await measure(urls.filter { !excluding.contains($0.lastPathComponent) })
        case let .grandchildren(path, excluding):
            let urls = children(of: home.appending(path: path))
                .flatMap { parent in children(of: parent).map { (parent, $0) } }
                .filter { !excluding.contains($0.1.lastPathComponent) }
            items = await measure(urls.map(\.1), detail: { $0.deletingLastPathComponent().lastPathComponent })
        case let .paths(paths):
            let urls = paths.map { home.appending(path: $0) }.filter(exists)
            items = await measure(urls)
        case let .projectFolders(names):
            items = await measure(findFolders(named: Set(names)), detail: { $0.deletingLastPathComponent().path(percentEncoded: false).abbreviatingHome(home) })
        case .unavailableSimulators:
            items = await unavailableSimulators()
        }
        return TargetResult(target: target, items: items.filter { $0.size > 0 }.sorted { $0.size > $1.size })
    }

    // MARK: - Measuring

    private func measure(_ urls: [URL], detail: (@Sendable (URL) -> String?)? = nil) async -> [ScanItem] {
        await withTaskGroup(of: ScanItem?.self) { group in
            for url in urls {
                group.addTask {
                    guard !Task.isCancelled else { return nil }
                    let m = DiskUsage.measure(url)
                    return ScanItem(url: url, detail: detail?(url), size: m.size, lastModified: m.lastModified)
                }
            }
            var items: [ScanItem] = []
            for await item in group { if let item { items.append(item) } }
            return items
        }
    }

    private func children(of folder: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: nil,
            options: []
        ))?.filter { $0.lastPathComponent != ".DS_Store" } ?? []
    }

    private func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }

    // MARK: - Project folders

    /// Folders to never descend into while looking for `node_modules` and friends.
    static let skippedFolderNames: Set<String> = [".git", ".Trash", "Library", "Applications", "Pictures", "Music", "Movies"]

    /// Walks the project roots and returns the top-most folders matching `names`, skipping nested ones.
    func findFolders(named names: Set<String>) -> [URL] {
        var found: [URL] = []
        var seen = Set<String>()
        for root in projectRoots where exists(root) {
            guard let enumerator = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey],
                options: [.skipsPackageDescendants],
                errorHandler: { _, _ in true }
            ) else { continue }

            for case let url as URL in enumerator {
                if Task.isCancelled { return found }
                let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
                guard values?.isDirectory == true, values?.isSymbolicLink != true else { continue }
                let name = url.lastPathComponent
                if names.contains(name) {
                    let path = url.standardizedFileURL.path(percentEncoded: false)
                    if seen.insert(path).inserted { found.append(url) }
                    enumerator.skipDescendants()
                } else if Self.skippedFolderNames.contains(name) || enumerator.level > 8 {
                    enumerator.skipDescendants()
                }
            }
        }
        return found
    }

    // MARK: - Simulators

    private func unavailableSimulators() async -> [ScanItem] {
        guard let data = try? await Shell.run("/usr/bin/xcrun", ["simctl", "list", "devices", "unavailable", "-j"]) else { return [] }
        let devices = SimulatorList.unavailableDevices(from: data)
        let folder = home.appending(path: "Library/Developer/CoreSimulator/Devices")
        return devices.compactMap { device in
            let url = folder.appending(path: device.udid)
            guard exists(url) else { return nil }
            let m = DiskUsage.measure(url)
            return ScanItem(url: url, name: device.name, detail: device.runtime, size: m.size, lastModified: m.lastModified, removal: .simulator(udid: device.udid))
        }
    }
}

extension String {
    /// Replaces the home folder prefix with `~`.
    nonisolated func abbreviatingHome(_ home: URL) -> String {
        let homePath = home.path(percentEncoded: false).trimmingSuffix("/")
        return hasPrefix(homePath) ? "~" + dropFirst(homePath.count) : self
    }

    nonisolated func trimmingSuffix(_ suffix: String) -> String {
        hasSuffix(suffix) ? String(dropLast(suffix.count)) : self
    }
}

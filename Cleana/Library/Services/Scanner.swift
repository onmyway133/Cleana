import Foundation

/// Finds the items for each cleaning target. Runs off the main actor.
nonisolated struct Scanner: Sendable {
    let home: URL
    /// Shared walk over the project folders, started once per scan.
    let projects: Task<ProjectIndex, Never>

    init(home: URL = FileManager.default.homeDirectoryForCurrentUser, projects: Task<ProjectIndex, Never>) {
        self.home = home
        self.projects = projects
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
        case let .projectArtifacts(rules):
            let urls = await projects.value.artifacts(for: rules)
            let home = home
            items = await measure(urls, detail: { $0.deletingLastPathComponent().path(percentEncoded: false).abbreviatingHome(home) })
        case let .simulators(available):
            items = await simulators(available: available)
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

    // MARK: - Simulators

    private func simulators(available: Bool) async -> [ScanItem] {
        guard let data = try? await Shell.run("/usr/bin/xcrun", ["simctl", "list", "devices", "-j"]) else { return [] }
        let folder = home.appending(path: "Library/Developer/CoreSimulator/Devices")
        return await withTaskGroup(of: ScanItem?.self) { group in
            for device in SimulatorList.devices(from: data) where device.isAvailable == available {
                group.addTask {
                    let url = folder.appending(path: device.udid)
                    guard !Task.isCancelled, exists(url) else { return nil }
                    let size = device.size ?? DiskUsage.measure(url).size
                    return ScanItem(url: url, name: device.name, detail: device.runtime, size: size, lastModified: device.lastUsed, removal: .simulator(udid: device.udid))
                }
            }
            var items: [ScanItem] = []
            for await item in group { if let item { items.append(item) } }
            return items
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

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
        case let .grandchildren(paths, excluding):
            let urls = paths.flatMap { children(of: home.appending(path: $0)) }
                .flatMap { parent in children(of: parent).map { (parent, $0) } }
                .filter { !excluding.contains($0.1.lastPathComponent) }
            items = await measure(urls.map(\.1), detail: { $0.deletingLastPathComponent().lastPathComponent })
        case let .paths(paths):
            let urls = paths.flatMap(expand).filter(exists)
            items = await measure(urls)
        case let .versions(paths, current):
            items = await measure(paths.flatMap { oldVersions(in: home.appending(path: $0), current: current) })
        case let .projectArtifacts(rules):
            let urls = await Self.withoutRealWork(projects.value.artifacts(for: rules))
            let home = home
            items = await measure(urls, detail: { $0.deletingLastPathComponent().path(percentEncoded: false).abbreviatingHome(home) })
        case .xcodeDerivedData:
            items = await derivedData()
        case let .simulators(available):
            items = await simulators(available: available)
        }
        let found = items.filter { $0.size > 0 }.map { item in
            item.removal == .file ? item.with(removal: target.removal) : item
        }
        return TargetResult(target: target, items: found.sorted { $0.size > $1.size })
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

    /// Expands a trailing `*` in the last path component, like `Library/Caches/Google/AndroidStudio*`.
    func expand(_ path: String) -> [URL] {
        let url = home.appending(path: path)
        let pattern = url.lastPathComponent
        guard let star = pattern.firstIndex(of: "*") else { return [url] }
        let prefix = pattern[..<star]
        let suffix = pattern[pattern.index(after: star)...]
        return children(of: url.deletingLastPathComponent()).filter {
            let name = $0.lastPathComponent
            return name.hasPrefix(prefix) && name.hasSuffix(suffix) && name.count >= prefix.count + suffix.count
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

    // MARK: - Versions

    /// Versions in `folder` other than the newest and the current one. The newest is kept too because
    /// tools like Claude Code download the next version before switching their launcher to it.
    func oldVersions(in folder: URL, current: CleanTarget.CurrentVersion?) -> [URL] {
        let versions = children(of: folder).filter { $0.lastPathComponent.first?.isNumber == true }
        guard let newest = versions.max(by: { $0.lastPathComponent.compare($1.lastPathComponent, options: .numeric) == .orderedAscending }) else { return [] }
        var keep = [newest.lastPathComponent]
        if let current {
            // Any version could be the one in use, so offer none.
            guard let name = currentVersion(current, in: folder) else { return [] }
            keep.append(name)
        }
        return versions.filter { !keep.contains($0.lastPathComponent) }
    }

    /// The name of the version `current` points at inside `folder`, or nil when it can't be read.
    func currentVersion(_ current: CleanTarget.CurrentVersion, in folder: URL) -> String? {
        switch current {
        case let .link(path):
            let target = home.appending(path: path).resolvingSymlinksInPath()
            guard exists(target) else { return nil }
            let base = folder.resolvingSymlinksInPath().path(percentEncoded: false).trimmingSuffix("/") + "/"
            let resolved = target.path(percentEncoded: false)
            guard resolved.hasPrefix(base) else { return nil }
            return resolved.dropFirst(base.count).split(separator: "/").first.map(String.init)
        case let .file(path):
            guard let text = try? String(contentsOf: home.appending(path: path), encoding: .utf8) else { return nil }
            let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard name.first?.isNumber == true, !name.contains("/") else { return nil }
            return name
        }
    }

    // MARK: - Real work

    /// Drops project folders that hold real work, a few git checks at a time.
    static func withoutRealWork(_ urls: [URL]) async -> [URL] {
        await withTaskGroup(of: (URL, Bool).self) { group in
            var pending = urls[...]
            var kept: [URL] = []
            for _ in 0..<8 {
                guard let url = pending.popFirst() else { break }
                group.addTask { (url, await holdsRealWork(url)) }
            }
            for await (url, holdsWork) in group {
                if !holdsWork { kept.append(url) }
                if let next = pending.popFirst() { group.addTask { (next, await holdsRealWork(next)) } }
            }
            // Keep the walk's order so results stay stable between scans.
            let keep = Set(kept)
            return urls.filter(keep.contains)
        }
    }

    /// A folder with its own `.git`, or with files git tracks, like a committed `vendor` or `build`.
    /// When git can't answer (not a repo, no developer tools, too slow), it counts as build output.
    static func holdsRealWork(_ url: URL) async -> Bool {
        if FileManager.default.fileExists(atPath: url.appending(path: ".git").path(percentEncoded: false)) { return true }
        let project = url.deletingLastPathComponent().path(percentEncoded: false)
        guard let output = try? await Shell.run(
            "/usr/bin/xcrun", ["git", "-C", project, "ls-files", "--", url.lastPathComponent], timeout: .seconds(10)
        ) else { return false }
        return !output.isEmpty
    }

    // MARK: - Derived Data

    /// Derived Data in the default location plus wherever Xcode's settings put it now,
    /// named after the workspace each folder was built for.
    private func derivedData() async -> [ScanItem] {
        var urls = children(of: home.appending(path: XcodeDerivedData.defaultPath))
        let location = XcodeDerivedData.location
        switch location {
        case .standard:
            break
        case let .absolute(folder):
            urls += children(of: folder)
        case .relative:
            if let rule = location.projectRule {
                urls += await Self.withoutRealWork(projects.value.artifacts(for: [rule]))
            }
        }
        var seen = Set<String>()
        urls = urls.filter { seen.insert($0.standardizedFileURL.path(percentEncoded: false)).inserted }

        let home = home
        let items = await measure(urls)
        return items.map { item in
            guard let workspace = XcodeDerivedData.workspace(of: item.url) else { return item }
            let folder = workspace.deletingLastPathComponent().path(percentEncoded: false).abbreviatingHome(home)
            let exists = FileManager.default.fileExists(atPath: workspace.path(percentEncoded: false))
            return ScanItem(
                url: item.url,
                name: workspace.deletingPathExtension().lastPathComponent,
                detail: exists ? folder : "Project removed · \(folder)",
                size: item.size,
                lastModified: item.lastModified,
                removal: item.removal
            )
        }
    }

    // MARK: - Simulators

    private func simulators(available: Bool) async -> [ScanItem] {
        guard let data = try? await Shell.run("/usr/bin/xcrun", ["simctl", "list", "devices", "-j"]) else { return [] }
        let folder = home.appending(path: "Library/Developer/CoreSimulator/Devices")
        // A running simulator is never offered.
        return await withTaskGroup(of: ScanItem?.self) { group in
            for device in SimulatorList.devices(from: data) where device.isAvailable == available && !device.isBooted {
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

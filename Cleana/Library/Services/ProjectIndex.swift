import Foundation

/// Build output and dependency folders that belong to a project, found next to a marker file.
/// For example `target` next to `Cargo.toml`, or `node_modules` next to `package.json`.
nonisolated struct ProjectRule: Hashable, Sendable {
    /// File names that identify the project. `*.csproj` matches by extension.
    let markers: [String]
    /// Folder names inside the project that are safe to remove.
    let folders: [String]
    /// Names of which at least one must exist inside the folder, like `pyvenv.cfg` for a virtual environment. Empty means none needed.
    var requiredInside: [String] = []

    func matches(_ names: Set<String>) -> Bool {
        markers.contains { marker in
            if marker.hasPrefix("*") {
                let suffix = marker.dropFirst()
                return names.contains { $0.hasSuffix(suffix) }
            }
            return names.contains(marker)
        }
    }
}

/// One walk over the project folders that finds artifacts for every rule at once.
nonisolated struct ProjectIndex: Sendable {
    private(set) var artifacts: [ProjectRule: [URL]] = [:]

    func artifacts(for rules: [ProjectRule]) -> [URL] {
        var seen = Set<URL>()
        return rules.flatMap { artifacts[$0] ?? [] }.filter { seen.insert($0).inserted }
    }

    /// Folders never descended into while looking for projects.
    static let skippedFolderNames: Set<String> = [
        "Library", "Applications", "Pictures", "Music", "Movies", "node_modules",
        "build", "DerivedData", "SourcePackages", "Pods", "Carthage", "vendor", "target", "__pycache__", "venv",
    ]

    static let maxDepth = 8

    @concurrent
    static func build(roots: [URL], rules: [ProjectRule]) async -> ProjectIndex {
        var index = ProjectIndex()
        var visited = Set<String>()
        var branches: [URL] = []
        for root in roots where visited.insert(root.standardizedFileURL.path(percentEncoded: false)).inserted {
            branches += index.visit(root, rules: rules)
        }
        // Each folder under a root, usually one project, is walked in parallel, so one big tree doesn't hold up the rest.
        await withTaskGroup(of: ProjectIndex.self) { group in
            for branch in branches {
                group.addTask {
                    var branchIndex = ProjectIndex()
                    var branchVisited = Set<String>()
                    branchIndex.walk(branch, depth: 1, rules: rules, visited: &branchVisited)
                    return branchIndex
                }
            }
            for await branchIndex in group {
                index.merge(branchIndex)
            }
        }
        // Branches finish in any order, and overlapping roots can find a folder twice.
        for (rule, urls) in index.artifacts {
            index.artifacts[rule] = Array(Set(urls)).sorted { $0.path(percentEncoded: false) < $1.path(percentEncoded: false) }
        }
        return index
    }

    private mutating func merge(_ other: ProjectIndex) {
        artifacts.merge(other.artifacts, uniquingKeysWith: +)
    }

    private mutating func walk(_ folder: URL, depth: Int, rules: [ProjectRule], visited: inout Set<String>) {
        guard depth <= Self.maxDepth, !Task.isCancelled else { return }
        guard visited.insert(folder.standardizedFileURL.path(percentEncoded: false)).inserted else { return }
        for child in visit(folder, rules: rules) {
            walk(child, depth: depth + 1, rules: rules, visited: &visited)
        }
    }

    /// Records the artifacts directly inside `folder` and returns the subfolders to look in next.
    private mutating func visit(_ folder: URL, rules: [ProjectRule]) -> [URL] {
        guard !Task.isCancelled, let children = try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey],
            options: []
        ) else { return [] }

        let names = Set(children.map(\.lastPathComponent))
        var claimed = Set<String>()
        for rule in rules where rule.matches(names) {
            for name in rule.folders where names.contains(name) || (name.contains("/") && names.contains(String(name.prefix { $0 != "/" }))) {
                let url = folder.appending(path: name)
                let isConfirmed = rule.requiredInside.isEmpty || rule.requiredInside.contains {
                    FileManager.default.fileExists(atPath: url.appending(path: $0).path(percentEncoded: false))
                }
                if isConfirmed, Self.isRealFolder(url) {
                    artifacts[rule, default: []].append(url)
                    claimed.insert(name)
                }
            }
        }

        return children.filter { child in
            let name = child.lastPathComponent
            guard !claimed.contains(name), !name.hasPrefix("."), !Self.skippedFolderNames.contains(name) else { return false }
            let values = try? child.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey])
            return values?.isDirectory == true && values?.isSymbolicLink != true && values?.isPackage != true
        }
    }

    private static func isRealFolder(_ url: URL) -> Bool {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        return values?.isDirectory == true && values?.isSymbolicLink != true
    }
}

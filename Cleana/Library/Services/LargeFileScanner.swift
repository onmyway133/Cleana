import Foundation
import Synchronization
import UniformTypeIdentifiers

/// Big files in the user's own folders, like videos, installers and virtual machines.
nonisolated enum LargeFileScanner {
    static let minimumSize: Int64 = 100_000_000

    /// Folders searched, relative to home.
    static let roots = ["Documents", "Desktop", "Downloads", "Movies", "Music", "Pictures"]

    /// Build and dependency folders, never entered: deleting one file inside only breaks the build,
    /// and the dev tool pages remove them a folder at a time.
    static let skippedFolders: Set<String> = ["node_modules", "DerivedData", ".build", "build", "target", "Pods", ".gradle", "dist"]

    /// Virtual machine bundles, listed as one item with their whole size.
    static let virtualMachineExtensions: Set<String> = ["pvm", "utm", "vmwarevm"]

    enum Kind: String, Sendable {
        case restoreImage = "Restore image"
        case virtualMachine = "Virtual machine"
        case installer = "Installer"
        case archive = "Archive"
        case video = "Video"
        case audio = "Audio"
        case image = "Image"
        case other = "File"
    }

    static func kind(of url: URL) -> Kind {
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "ipsw": return .restoreImage
        case "dmg", "pkg", "xip": return .installer
        case "zip", "tar", "gz", "tgz", "7z", "rar", "bz2", "xz": return .archive
        default: break
        }
        if virtualMachineExtensions.contains(ext) { return .virtualMachine }
        guard let type = UTType(filenameExtension: ext) else { return .other }
        if type.conforms(to: .movie) { return .video }
        if type.conforms(to: .audio) { return .audio }
        if type.conforms(to: .image) { return .image }
        return .other
    }

    @concurrent
    static func scan() async -> ReviewScan {
        await scan(home: FileManager.default.homeDirectoryForCurrentUser)
    }

    @concurrent
    static func scan(home: URL, minimumSize: Int64 = minimumSize) async -> ReviewScan {
        let folders = roots.map { home.appending(path: $0) }
        // Walking is blocking file system work, so it runs on GCD threads rather than the Swift task pool.
        let found = Mutex([ScanItem]())
        DispatchQueue.concurrentPerform(iterations: folders.count) { index in
            let items = walk(folders[index], home: home, minimumSize: minimumSize)
            found.withLock { $0 += items }
        }
        return ReviewScan(items: found.withLock { $0 }.sorted { $0.size > $1.size })
    }

    private static let keys: [URLResourceKey] = [
        .isRegularFileKey, .isDirectoryKey, .isPackageKey, .isSymbolicLinkKey,
        .totalFileAllocatedSizeKey, .fileSizeKey, .contentModificationDateKey,
    ]

    /// Files and VM bundles at least `minimumSize` big under `root`. Never follows symlinks or enters packages.
    static func walk(_ root: URL, home: URL, minimumSize: Int64) -> [ScanItem] {
        guard let enumerator = FileManager.default.enumerator(
            at: root, includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants],
            errorHandler: { _, _ in true }
        ) else { return [] }
        var items: [ScanItem] = []
        while true {
            // Big walks keep autoreleased URLs around, so drain them as it goes.
            let next: URL? = autoreleasepool {
                guard let url = enumerator.nextObject() as? URL else { return nil }
                guard let values = try? url.resourceValues(forKeys: Set(keys)), values.isSymbolicLink != true else { return url }
                let ext = url.pathExtension.lowercased()
                if values.isDirectory == true {
                    if skippedFolders.contains(url.lastPathComponent) {
                        enumerator.skipDescendants()
                    } else if virtualMachineExtensions.contains(ext) {
                        // Without the VM app installed the bundle isn't a package, so don't list its disk files too.
                        enumerator.skipDescendants()
                        let measurement = DiskUsage.measure(url)
                        if measurement.size >= minimumSize {
                            items.append(item(url, size: measurement.size, modified: measurement.lastModified, home: home))
                        }
                    }
                } else if values.isRegularFile == true {
                    let size = Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0)
                    if size >= minimumSize {
                        items.append(item(url, size: size, modified: values.contentModificationDate, home: home))
                    }
                }
                return url
            }
            if next == nil { break }
        }
        return items
    }

    private static func item(_ url: URL, size: Int64, modified: Date?, home: URL) -> ScanItem {
        let folder = url.deletingLastPathComponent().path(percentEncoded: false).trimmingSuffix("/")
        // The walk may spell home with symlinks resolved, like /private/var for /var.
        // Foundation's resolvingSymlinksInPath drops /private, so ask realpath.
        let homePath = home.path(percentEncoded: false).trimmingSuffix("/")
        let realHome = realpath(homePath, nil).map { pointer in defer { free(pointer) }; return String(cString: pointer) }
        let homes = [homePath] + (realHome.map { [$0] } ?? [])
        let shown = homes.first { folder.hasPrefix($0 + "/") }.map { String(folder.dropFirst($0.count + 1)) } ?? folder
        return ScanItem(url: url, detail: "\(kind(of: url).rawValue) · \(shown)", size: size, lastModified: modified)
    }
}

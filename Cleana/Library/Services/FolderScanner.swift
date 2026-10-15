import Darwin
import Foundation
import Synchronization

/// Walks a folder once and builds a `FolderNode` tree of sizes and modification dates.
/// Doesn't follow symlinks, doesn't cross into other volumes and counts hard-linked files once.
nonisolated final class FolderScanner: Sendable {
    struct Progress: Sendable, Equatable {
        var items = 0
        var bytes: Int64 = 0
    }

    let maxChildren: Int
    let minFraction: Double
    /// Folders left out entirely, such as other apps' containers when Full Disk Access is off.
    let skipped: Set<String>

    private let state = Mutex(State())

    private struct State {
        var progress = Progress()
        var hadUnreadable = false
        var seenHardLinks = Set<HardLink>()
        var isCancelled = false
    }

    private struct HardLink: Hashable {
        let device: dev_t
        let inode: ino_t
    }

    private static let keys: [URLResourceKey] = [
        .isDirectoryKey,
        .isSymbolicLinkKey,
        .isVolumeKey,
        .totalFileAllocatedSizeKey,
        .fileAllocatedSizeKey,
        .contentModificationDateKey,
        .linkCountKey,
    ]

    /// Folders scanned in parallel down to this depth; deeper ones run on their parent's thread.
    private static let parallelDepth = 2

    init(skipped: Set<URL> = [], maxChildren: Int = 200, minFraction: Double = 0.001) {
        self.skipped = Set(skipped.map { $0.standardizedFileURL.path(percentEncoded: false) })
        self.maxChildren = maxChildren
        self.minFraction = minFraction
    }

    var progress: Progress { state.withLock { $0.progress } }
    /// Whether some folder couldn't be read, usually because Full Disk Access is off.
    var hadUnreadable: Bool { state.withLock { $0.hadUnreadable } }

    /// Walks on GCD threads, not the Swift concurrency pool: the walk blocks on file I/O for minutes,
    /// which would starve every other task waiting on that small pool, including progress updates.
    func scan(_ root: URL) async -> FolderNode {
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    let modified = try? root.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
                    continuation.resume(returning: self.scanDirectory(root, lastModified: modified, depth: 0))
                }
            }
        } onCancel: {
            state.withLock { $0.isCancelled = true }
        }
    }

    private var isCancelled: Bool { state.withLock { $0.isCancelled } }

    private func scanDirectory(_ url: URL, lastModified: Date?, depth: Int) -> FolderNode {
        guard !isCancelled else { return .directory(url, lastModified: lastModified, children: []) }
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: Self.keys,
            options: []
        ) else {
            state.withLock { $0.hadUnreadable = true }
            return .directory(url, lastModified: lastModified, children: [])
        }

        var children: [FolderNode] = []
        var folders: [(URL, Date?)] = []
        var bytes: Int64 = 0
        for child in contents {
            guard let values = try? child.resourceValues(forKeys: Set(Self.keys)),
                  values.isSymbolicLink != true, values.isVolume != true else { continue }
            if values.isDirectory == true {
                if !skipped.contains(child.standardizedFileURL.path(percentEncoded: false)) {
                    folders.append((child, values.contentModificationDate))
                }
                continue
            }
            if (values.linkCount ?? 1) > 1, !isFirstLink(child) { continue }
            let size = Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0)
            bytes += size
            children.append(.file(child, size: size, lastModified: values.contentModificationDate))
        }
        let itemCount = children.count + folders.count
        state.withLock {
            $0.progress.items += itemCount
            $0.progress.bytes += bytes
        }

        if depth < Self.parallelDepth {
            let results = Mutex([FolderNode?](repeating: nil, count: folders.count))
            DispatchQueue.concurrentPerform(iterations: folders.count) { i in
                let node = scanDirectory(folders[i].0, lastModified: folders[i].1, depth: depth + 1)
                results.withLock { $0[i] = node }
            }
            children += results.withLock { $0.compactMap(\.self) }
        } else {
            for (folder, date) in folders {
                children.append(scanDirectory(folder, lastModified: date, depth: depth + 1))
            }
        }

        return .directory(url, lastModified: lastModified, children: children, maxChildren: maxChildren, minFraction: minFraction)
    }

    /// True the first time a hard-linked file is seen, so its space is counted once.
    private func isFirstLink(_ url: URL) -> Bool {
        var info = stat()
        guard lstat(url.path(percentEncoded: false), &info) == 0 else { return true }
        let link = HardLink(device: info.st_dev, inode: info.st_ino)
        return state.withLock { $0.seenHardLinks.insert(link).inserted }
    }
}

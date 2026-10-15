import Foundation

/// A file or folder in the Space Map, with its allocated size and the newest modification inside it.
nonisolated struct FolderNode: Sendable, Hashable, Identifiable {
    let url: URL
    let name: String
    var size: Int64
    var lastModified: Date?
    var isDirectory: Bool
    /// How many small items this node stands for when it's the merged "Other" tile, otherwise 0.
    var otherCount = 0
    var children: [FolderNode] = []

    var id: String { url.path(percentEncoded: false) + (isOther ? "#other" : "") }
    var isOther: Bool { otherCount > 0 }
    var canOpen: Bool { isDirectory && !isOther && !children.isEmpty }

    static func file(_ url: URL, size: Int64, lastModified: Date?) -> FolderNode {
        FolderNode(url: url, name: url.lastPathComponent, size: size, lastModified: lastModified, isDirectory: false)
    }

    /// A folder whose size and date roll up from its children. Keeps the biggest children and
    /// merges the rest into one "Other" node, so the tree stays small enough to keep in memory.
    static func directory(
        _ url: URL,
        lastModified: Date?,
        children: [FolderNode],
        maxChildren: Int = 200,
        minFraction: Double = 0.001
    ) -> FolderNode {
        let size = children.reduce(0) { $0 + $1.size }
        let newest = children.compactMap(\.lastModified).max()
        var node = FolderNode(
            url: url,
            name: url.lastPathComponent,
            size: size,
            lastModified: [lastModified, newest].compactMap(\.self).max(),
            isDirectory: true
        )

        let sorted = children.filter { $0.size > 0 }.sorted { $0.size > $1.size }
        let minSize = Int64(Double(size) * minFraction)
        var kept = Array(sorted.prefix(maxChildren).prefix { $0.size >= minSize })
        let rest = sorted.dropFirst(kept.count)
        if rest.count == 1 {
            kept.append(rest[rest.startIndex])
        } else if !rest.isEmpty {
            kept.append(FolderNode(
                url: url,
                name: "\(rest.count) smaller items",
                size: rest.reduce(0) { $0 + $1.size },
                lastModified: rest.compactMap(\.lastModified).max(),
                isDirectory: false,
                otherCount: rest.count
            ))
        }
        node.children = kept
        return node
    }
}

import Foundation

/// Measures allocated size and the most recent modification date of a file or folder tree.
nonisolated enum DiskUsage {
    struct Measurement: Sendable {
        var size: Int64 = 0
        var lastModified: Date?
    }

    private static let keys: [URLResourceKey] = [
        .isDirectoryKey,
        .isSymbolicLinkKey,
        .totalFileAllocatedSizeKey,
        .fileAllocatedSizeKey,
        .contentModificationDateKey,
    ]

    static func measure(_ url: URL) -> Measurement {
        var result = Measurement()
        guard let values = try? url.resourceValues(forKeys: Set(keys)) else { return result }
        add(values, to: &result)

        guard values.isDirectory == true, values.isSymbolicLink != true else { return result }
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: keys,
            options: [],
            errorHandler: { _, _ in true }
        ) else { return result }

        for case let child as URL in enumerator {
            if Task.isCancelled { break }
            guard let values = try? child.resourceValues(forKeys: Set(keys)) else { continue }
            add(values, to: &result)
        }
        return result
    }

    private static func add(_ values: URLResourceValues, to result: inout Measurement) {
        result.size += Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0)
        if let date = values.contentModificationDate, date > (result.lastModified ?? .distantPast) {
            result.lastModified = date
        }
    }
}

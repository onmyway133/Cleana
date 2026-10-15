import Foundation

/// Reads capacity of every visible mounted volume. Instant, since nothing is scanned.
nonisolated enum VolumeList {
    private static let keys: [URLResourceKey] = [
        .volumeLocalizedNameKey,
        .volumeTotalCapacityKey,
        .volumeAvailableCapacityKey,
        .volumeAvailableCapacityForImportantUsageKey,
        .volumeIsRootFileSystemKey,
        .volumeIsInternalKey,
        .volumeIsEjectableKey,
        .volumeIsBrowsableKey,
    ]

    static func load() -> [StorageVolume] {
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: .skipHiddenVolumes) ?? []
        return urls.compactMap(volume).sorted { lhs, rhs in
            if lhs.isStartup != rhs.isStartup { return lhs.isStartup }
            if lhs.isInternal != rhs.isInternal { return lhs.isInternal }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    private static func volume(at url: URL) -> StorageVolume? {
        guard let values = try? url.resourceValues(forKeys: Set(keys)),
              values.volumeIsBrowsable != false,
              let total = values.volumeTotalCapacity, total > 0
        else { return nil }
        return StorageVolume(
            url: url,
            name: values.volumeLocalizedName ?? url.lastPathComponent,
            total: Int64(total),
            availableForImportantUsage: values.volumeAvailableCapacityForImportantUsage ?? 0,
            availableNow: Int64(values.volumeAvailableCapacity ?? 0),
            isStartup: values.volumeIsRootFileSystem == true,
            isInternal: values.volumeIsInternal == true,
            isEjectable: values.volumeIsEjectable == true
        )
    }
}

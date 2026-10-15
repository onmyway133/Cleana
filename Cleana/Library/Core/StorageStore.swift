import AppKit
import Observation

/// Mounted volumes and their capacity, kept fresh as disks mount, unmount or get cleaned.
@MainActor @Observable
final class StorageStore {
    static let shared = StorageStore()

    private(set) var volumes: [StorageVolume] = []
    private(set) var hasLoaded = false
    private var loadTask: Task<Void, Never>?

    var startup: StorageVolume? { volumes.first(where: \.isStartup) }

    private init() {
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification, NSWorkspace.didRenameVolumeNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { StorageStore.shared.refresh() }
            }
        }
        refresh()
    }

    func refresh() {
        loadTask?.cancel()
        loadTask = Task {
            // mountedVolumeURLs can block on slow or network disks, so read off the main actor.
            let volumes = await Task.detached { VolumeList.load() }.value
            guard !Task.isCancelled else { return }
            self.volumes = volumes
            hasLoaded = true
        }
    }

    func eject(_ volume: StorageVolume) throws {
        try NSWorkspace.shared.unmountAndEjectDevice(at: volume.url)
        refresh()
    }
}

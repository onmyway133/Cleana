import Foundation
import Observation

/// Scans the Home folder for the Space Map and remembers which folder the user drilled into.
@MainActor @Observable
final class SpaceMapStore {
    static let shared = SpaceMapStore()

    enum Phase: Equatable {
        case idle
        case scanning
        case done
    }

    private(set) var phase = Phase.idle
    private(set) var root: FolderNode?
    private(set) var progress = FolderScanner.Progress()
    private(set) var hadUnreadable = false
    private(set) var scannedAt: Date?
    /// Folders opened below the root, outermost first.
    private(set) var path: [FolderNode] = []
    private var scanTask: Task<Void, Never>?

    let home = FileManager.default.homeDirectoryForCurrentUser

    var current: FolderNode? { path.last ?? root }
    /// Root first, then each opened folder, for the breadcrumbs.
    var trail: [FolderNode] { (root.map { [$0] } ?? []) + path }

    func scan() {
        guard phase != .scanning else { return }
        // Reading other apps' containers without Full Disk Access asks for permission per app.
        let skipped: Set<URL> = FullDiskAccess.isGranted(home: home) ? [] : [
            home.appending(path: "Library/Containers"),
            home.appending(path: "Library/Group Containers"),
        ]
        let scanner = FolderScanner(skipped: skipped)
        let home = home
        phase = .scanning
        progress = .init()
        scanTask = Task {
            let ticker = Task {
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(150))
                    progress = scanner.progress
                }
            }
            let result = await scanner.scan(home)
            ticker.cancel()
            guard !Task.isCancelled else { return }
            root = result
            hadUnreadable = scanner.hadUnreadable || !skipped.isEmpty
            scannedAt = .now
            path = []
            phase = .done
        }
    }

    func cancel() {
        scanTask?.cancel()
        scanTask = nil
        phase = root == nil ? .idle : .done
    }

    func open(_ node: FolderNode) {
        guard node.canOpen else { return }
        path.append(node)
    }

    /// Goes back to the folder at this index of `trail`.
    func goBack(to index: Int) {
        path = Array(path.prefix(max(index, 0)))
    }
}

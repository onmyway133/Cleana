import Observation
import SwiftUI

/// What a review page's scan found: the items, and for some an app whose icon to show instead of the folder's.
nonisolated struct ReviewScan: Sendable {
    var items: [ScanItem]
    var icons: [URL: URL] = [:]
}

/// A Review page's items, like App Caches. Scanned on demand, nothing preselected, and only ever moved to the Trash.
@MainActor @Observable
final class ReviewStore {
    static let appCaches = ReviewStore(scanner: { await AppCacheScanner.scan() }, inUseReason: AppCacheScanner.inUseReason)
    static let largeFiles = ReviewStore(scanner: { await LargeFileScanner.scan() }, inUseReason: { _ in nil })

    private let scanner: @concurrent @Sendable () async -> ReviewScan
    private let inUseReason: @MainActor (ScanItem) -> String?

    private(set) var items: [ScanItem] = []
    private(set) var icons: [URL: URL] = [:]
    private(set) var hasScanned = false
    private(set) var isScanning = false
    var selection: Set<URL> = []
    private(set) var cleaning: Cleaning?
    private(set) var outcome: Outcome?
    private var work: Task<Void, Never>?

    struct Cleaning {
        let total: Int
        let totalSize: Int64
        var done = 0
        var freed: Int64 = 0
        var current: ScanItem?
        var wasStopped = false

        var fraction: Double { total == 0 ? 1 : Double(done) / Double(total) }
    }

    struct Outcome {
        let freed: Int64
        let failures: [String]
        let wasStopped: Bool
    }

    init(scanner: @escaping @concurrent @Sendable () async -> ReviewScan, inUseReason: @escaping @MainActor (ScanItem) -> String?) {
        self.scanner = scanner
        self.inUseReason = inUseReason
    }

    var totalSize: Int64 { items.reduce(0) { $0 + $1.size } }
    var selectedItems: [ScanItem] { items.filter { selection.contains($0.url) } }
    var selectedSize: Int64 { selectedItems.reduce(0) { $0 + $1.size } }
    var isBusy: Bool { isScanning || cleaning != nil }

    // MARK: - Scan

    func scanIfNeeded() {
        if !hasScanned { scan() }
    }

    func scan() {
        guard !isBusy else { return }
        isScanning = true
        outcome = nil
        Task {
            let found = await scanner()
            items = found.items
            icons = found.icons
            selection.formIntersection(found.items.map(\.url))
            hasScanned = true
            isScanning = false
        }
    }

    // MARK: - Selection

    func isSelected(_ item: ScanItem) -> Bool { selection.contains(item.url) }

    func toggle(_ item: ScanItem) {
        if selection.contains(item.url) { selection.remove(item.url) } else { selection.insert(item.url) }
    }

    /// True when all are selected, false when none, nil when some.
    var selectionState: Bool? {
        if selection.isEmpty { return false }
        return selection.count == items.count ? true : nil
    }

    func setAllSelected(_ isOn: Bool) {
        selection = isOn ? Set(items.map(\.url)) : []
    }

    // MARK: - Clean

    func clean() {
        let selected = selectedItems
        guard !selected.isEmpty, !isBusy else { return }
        outcome = nil
        cleaning = Cleaning(total: selected.count, totalSize: selected.reduce(0) { $0 + $1.size })
        // Review pages hold the user's own things, so they always go to the Trash, whatever Settings says.
        let cleaner = Cleaner(deletesPermanently: false)
        work = Task {
            var failures: [String] = []
            for item in selected {
                if Task.isCancelled { break }
                cleaning?.current = item
                // Checked right before each item, since an app can open while the clean runs.
                if let reason = inUseReason(item) {
                    failures.append("\(item.name): \(reason)")
                } else {
                    do {
                        try await cleaner.remove(item)
                        cleaning?.freed += item.size
                        withAnimation(.smooth) {
                            items.removeAll { $0.url == item.url }
                            selection.remove(item.url)
                        }
                    } catch {
                        failures.append("\(item.name): \(error.localizedDescription)")
                    }
                }
                cleaning?.done += 1
            }
            outcome = Outcome(freed: cleaning?.freed ?? 0, failures: failures, wasStopped: cleaning?.wasStopped ?? false)
            cleaning = nil
            work = nil
        }
    }

    /// Stops before the next item.
    func stop() {
        guard cleaning != nil else { return }
        cleaning?.wasStopped = true
        work?.cancel()
    }

    func dismissOutcome() { outcome = nil }
}

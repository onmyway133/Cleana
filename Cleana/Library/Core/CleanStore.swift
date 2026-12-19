import Foundation
import Observation
import SwiftUI

/// Owns scan results, selection, and the scan/clean lifecycle.
@MainActor @Observable
final class CleanStore {
    static let shared = CleanStore()

    private(set) var phase: Phase = .idle
    private(set) var progress: Double = 0
    private(set) var statusText = ""
    private(set) var results: [CleanTarget.ID: TargetResult] = [:]
    var selection: Set<URL> = []
    private(set) var lastScanDate: Date?
    /// Targets the running scan hasn't finished yet, so only their pages show it.
    private(set) var scanningIDs: Set<CleanTarget.ID> = []
    /// What the running or last scan covered: some tools, or every tool when nil.
    private(set) var scanScope: [CleanCategory]?
    /// Counts and bytes for the clean in progress, kept until the result is dismissed.
    private(set) var cleaning: CleanProgress?
    private var work: Task<Void, Never>?
    private var projectsWork: Task<ProjectIndex, Never>?

    enum Phase: Equatable {
        case idle
        case scanning
        case scanned
        case cleaning
        case finished(freed: Int64, failures: [String])

        var isBusy: Bool { self == .scanning || self == .cleaning }
    }

    struct CleanProgress: Equatable {
        let total: Int
        let totalSize: Int64
        var done = 0
        var freed: Int64 = 0
        /// The item being removed right now.
        var current: ScanItem?
        var wasStopped = false

        var fraction: Double { total == 0 ? 0 : Double(done) / Double(total) }
    }

    // MARK: - Queries

    func result(for target: CleanTarget) -> TargetResult? { results[target.id] }

    func items(in category: CleanCategory) -> [ScanItem] {
        Catalog.targets(in: category).flatMap { results[$0.id]?.items ?? [] }
    }

    func totalSize(_ category: CleanCategory) -> Int64 { items(in: category).reduce(0) { $0 + $1.size } }

    func selectedSize(_ items: [ScanItem]) -> Int64 {
        items.filter { selection.contains($0.url) }.reduce(0) { $0 + $1.size }
    }

    func selectedSize(_ category: CleanCategory) -> Int64 { selectedSize(items(in: category)) }

    /// Every category before a scan; afterwards the ones with something found, biggest first,
    /// then the ones not scanned yet.
    var visibleCategories: [CleanCategory] {
        guard hasResults else { return CleanCategory.allCases }
        // Sorted by the size the sidebar shows (selected), then by everything found.
        let sizes = Dictionary(uniqueKeysWithValues: CleanCategory.allCases.map { ($0, (selectedSize($0), totalSize($0))) })
        let found = CleanCategory.allCases
            .filter { sizes[$0]!.1 > 0 }
            .sorted { sizes[$0]! > sizes[$1]! }
        return found + CleanCategory.allCases.filter { !isScanned($0) && !found.contains($0) }
    }

    /// Whether every target of `category` has been scanned, by a full scan or the category's own.
    func isScanned(_ category: CleanCategory) -> Bool {
        Catalog.targets(in: category).allSatisfy { results[$0.id] != nil }
    }

    func visibleCategories(in group: CleanCategory.Group) -> [CleanCategory] {
        visibleCategories.filter { $0.group == group }
    }

    /// Every tool of `group`, biggest first after a scan, including ones with nothing found.
    func categories(in group: CleanCategory.Group) -> [CleanCategory] {
        let visible = visibleCategories(in: group)
        return visible + group.categories.filter { !visible.contains($0) }
    }

    func isScanned(_ group: CleanCategory.Group) -> Bool { group.categories.contains(where: isScanned) }

    func isScanning(_ target: CleanTarget) -> Bool { scanningIDs.contains(target.id) }
    func isScanning(_ category: CleanCategory) -> Bool { Catalog.targets(in: category).contains(where: isScanning) }
    func isScanning(_ group: CleanCategory.Group) -> Bool { group.categories.contains(where: isScanning) }
    func selectedSize(_ group: CleanCategory.Group) -> Int64 { group.categories.reduce(0) { $0 + selectedSize($1) } }
    func totalSize(_ group: CleanCategory.Group) -> Int64 { group.categories.reduce(0) { $0 + totalSize($1) } }

    var allItems: [ScanItem] { results.values.flatMap(\.items) }
    var totalSize: Int64 { allItems.reduce(0) { $0 + $1.size } }
    var selectedItems: [ScanItem] { allItems.filter { selection.contains($0.url) } }
    var selectedSize: Int64 { selectedSize(allItems) }
    var hasResults: Bool { !results.isEmpty }

    // MARK: - Selection

    func isSelected(_ item: ScanItem) -> Bool { selection.contains(item.url) }

    func toggle(_ item: ScanItem) {
        if selection.contains(item.url) { selection.remove(item.url) } else { selection.insert(item.url) }
    }

    /// `true` when all, `false` when none, `nil` when some items of `items` are selected.
    func selectionState(_ items: [ScanItem]) -> Bool? {
        let count = items.count { selection.contains($0.url) }
        if count == 0 { return false }
        return count == items.count ? true : nil
    }

    func setSelected(_ items: [ScanItem], _ isOn: Bool) {
        let urls = items.map(\.url)
        if isOn { selection.formUnion(urls) } else { selection.subtract(urls) }
    }

    // MARK: - Scan

    /// Scans one tool while keeping the other results.
    func scan(_ category: CleanCategory) { scan([category]) }

    /// Scans every target, or only those of `categories` while keeping the other results.
    func scan(_ categories: [CleanCategory]? = nil) {
        guard !phase.isBusy else { return }
        work?.cancel()
        let targets = categories.map { $0.flatMap(Catalog.targets(in:)) } ?? Catalog.targets
        let ids = Set(targets.map(\.id))
        for id in ids {
            selection.subtract(results[id]?.items.map(\.url) ?? [])
            results[id] = nil
        }
        phase = .scanning
        scanningIDs = ids
        scanScope = categories
        cleaning = nil
        progress = 0
        let roots = Settings.shared.projectRoots
        let rules = Catalog.projectRules(for: targets)
        let projects = Task { rules.isEmpty ? ProjectIndex() : await ProjectIndex.build(roots: roots, rules: rules) }
        projectsWork = projects
        let scanner = Scanner(projects: projects)
        // Folders other categories already list stay theirs.
        let kept = Set(results.values.flatMap { $0.items.map(\.url) })

        work = Task {
            await withTaskGroup(of: TargetResult.self) { group in
                for target in targets {
                    group.addTask { await scanner.scan(target) }
                }
                var done = 0
                var claimed = kept
                for await found in group {
                    done += 1
                    // A folder matched by two targets (like `build` for Gradle and CMake) is listed once.
                    let result = TargetResult(target: found.target, items: found.items.filter { claimed.insert($0.url).inserted })
                    results[result.target.id] = result
                    scanningIDs.remove(result.target.id)
                    selection.formUnion(result.target.preselected(result.items, now: .now))
                    progress = Double(done) / Double(targets.count)
                    statusText = "Checked \(done) of \(targets.count) · \(result.target.title)"
                }
            }
            guard !Task.isCancelled else { return }
            lastScanDate = .now
            scanningIDs = []
            statusText = ""
            phase = .scanned
        }
    }

    func cancel() {
        // The clean loop stops after the current item and reports what it removed.
        if phase == .cleaning {
            cleaning?.wasStopped = true
            work?.cancel()
            return
        }
        work?.cancel()
        projectsWork?.cancel()
        work = nil
        scanningIDs = []
        statusText = ""
        phase = hasResults ? .scanned : .idle
    }

    // MARK: - Clean

    func clean() {
        guard !phase.isBusy else { return }
        let items = selectedItems
        guard !items.isEmpty else { return }
        phase = .cleaning
        progress = 0
        cleaning = CleanProgress(total: items.count, totalSize: items.reduce(0) { $0 + $1.size })
        let cleaner = Cleaner(deletesPermanently: Settings.shared.deletesPermanently)
        let targets = Dictionary(results.values.flatMap { result in result.items.map { ($0.url, result.target) } }, uniquingKeysWith: { first, _ in first })
        let home = FileManager.default.homeDirectoryForCurrentUser

        work = Task {
            var failures: [String] = []
            var running: (apps: RunningApps, taken: ContinuousClock.Instant)?
            for item in items {
                if Task.isCancelled { break }
                statusText = item.name
                cleaning?.current = item
                // Checked right before each item, since an app can open while the clean runs.
                // A snapshot takes about 10 ms, so one is reused for a second.
                if let target = targets[item.url], !target.inUse.isEmpty {
                    let snapshot: RunningApps
                    if let running, running.taken.duration(to: .now) < .seconds(1) {
                        snapshot = running.apps
                    } else {
                        snapshot = .current()
                        running = (snapshot, .now)
                    }
                    if let reason = target.inUseReason(for: item, running: snapshot, home: home, now: .now) {
                        failures.append("\(item.name): \(reason)")
                        cleaning?.done += 1
                        progress = cleaning?.fraction ?? 1
                        continue
                    }
                }
                do {
                    try await cleaner.remove(item)
                    cleaning?.freed += item.size
                    // Drop it right away so the row leaves while the rest are still going.
                    withAnimation(.smooth) { prune([item.url]) }
                } catch {
                    failures.append("\(item.name): \(error.localizedDescription)")
                }
                cleaning?.done += 1
                progress = cleaning?.fraction ?? 1
            }
            cleaning?.current = nil
            statusText = ""
            phase = .finished(freed: cleaning?.freed ?? 0, failures: failures)
        }
    }

    /// Drops removed items from the results so the cards reflect what's left.
    private func prune(_ removed: Set<URL>) {
        for (id, result) in results where result.items.contains(where: { removed.contains($0.url) }) {
            results[id] = TargetResult(target: result.target, items: result.items.filter { !removed.contains($0.url) })
        }
        selection.subtract(removed)
    }

    func dismissFinished() {
        guard case .finished = phase else { return }
        cleaning = nil
        phase = hasResults ? .scanned : .idle
    }
}

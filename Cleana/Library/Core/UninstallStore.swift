import AppKit
import Observation
import SwiftUI

/// Installed apps, the leftovers of the selected one, and the uninstall lifecycle.
@MainActor @Observable
final class UninstallStore {
    static let shared = UninstallStore()

    private(set) var apps: [InstalledApp] = []
    private(set) var isLoadingApps = false
    private var isScanningApps = false
    private(set) var appSizes: [URL: Int64] = [:]
    var search = ""

    var selectedAppID: URL? {
        didSet {
            guard oldValue != selectedAppID else { return }
            // Picking another app replaces the last uninstall result. Uninstall itself clears the selection, which keeps it.
            if selectedAppID != nil { lastOutcome = nil }
            loadLeftovers()
        }
    }
    private(set) var leftovers: [Leftover] = []
    private(set) var isLoadingLeftovers = false
    var selection: Set<URL> = []

    private(set) var isUninstalling = false
    /// The step the uninstall is on and how much it has freed, for the progress banner.
    private(set) var stage: AppUninstaller.Stage?
    private(set) var freedSoFar: Int64 = 0
    private(set) var isStopping = false
    private var uninstallTask: Task<Void, Never>?
    private(set) var lastOutcome: Outcome?
    private(set) var hasFullDiskAccess = FullDiskAccess.isGranted()
    private var leftoversTask: Task<Void, Never>?

    struct Outcome {
        let appName: String
        let freed: Int64
        let failures: [AppUninstaller.Failure]
        var wasStopped = false
    }

    var selectedApp: InstalledApp? { apps.first { $0.id == selectedAppID } }

    var filteredApps: [InstalledApp] {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return apps }
        return apps.filter { $0.name.localizedStandardContains(query) || $0.bundleID.localizedStandardContains(query) }
    }

    var selectedLeftovers: [Leftover] { leftovers.filter { selection.contains($0.url) } }
    var selectedSize: Int64 { selectedLeftovers.reduce(0) { $0 + $1.size } }

    func leftovers(of kind: Leftover.Kind) -> [Leftover] { leftovers.filter { $0.kind == kind } }

    // MARK: - Loading

    /// Scans on every visit to catch new or removed apps, but only shows the spinner while the list is still empty.
    func loadApps() {
        guard !isScanningApps, !isUninstalling else { return }
        isScanningApps = true
        isLoadingApps = apps.isEmpty
        Task {
            let loaded = await AppLibrary.load()
            if loaded != apps { apps = loaded }
            isScanningApps = false
            isLoadingApps = false
            #if DEBUG
            if let id = UserDefaults.standard.string(forKey: "debug.uninstall") {
                selectedAppID = apps.first { $0.bundleID == id }?.id
            }
            #endif
            await measureApps()
        }
    }

    func refreshAccess() {
        let granted = FullDiskAccess.isGranted()
        guard granted != hasFullDiskAccess else { return }
        hasFullDiskAccess = granted
        loadLeftovers()
    }

    private func measureApps() async {
        let urls = apps.map(\.url).filter { appSizes[$0] == nil }
        await withTaskGroup(of: (URL, Int64).self) { group in
            var iterator = urls.makeIterator()
            for _ in 0..<4 { if let url = iterator.next() { group.addTask { await Self.size(of: url) } } }
            for await (url, size) in group {
                appSizes[url] = size
                if let next = iterator.next() { group.addTask { await Self.size(of: next) } }
            }
        }
    }

    @concurrent
    private nonisolated static func size(of url: URL) async -> (URL, Int64) {
        (url, DiskUsage.measure(url).size)
    }

    private func loadLeftovers() {
        leftoversTask?.cancel()
        leftovers = []
        selection = []
        guard let app = selectedApp else { return }
        isLoadingLeftovers = true
        let others = apps.filter { $0.id != app.id }
        let finder = LeftoverFinder(home: FileManager.default.homeDirectoryForCurrentUser, hasFullDiskAccess: hasFullDiskAccess)
        leftoversTask = Task {
            let found = await Self.find(app, others: others, finder: finder)
            guard !Task.isCancelled else { return }
            leftovers = found
            selection = Set(found.filter(\.reason.isSelectedByDefault).map(\.url))
            isLoadingLeftovers = false
        }
    }

    @concurrent
    private nonisolated static func find(_ app: InstalledApp, others: [InstalledApp], finder: LeftoverFinder) async -> [Leftover] {
        let bundle = Leftover(
            url: app.url, kind: .app, reason: .app, size: DiskUsage.measure(app.url).size,
            needsAdmin: app.isRootOwned, needsFullDiskAccess: false
        )
        let found = finder.find(app, otherApps: others).map { item in
            var item = item
            // Measuring protected app data would trigger a privacy prompt, so leave it unknown.
            guard !item.needsFullDiskAccess else { return item }
            if Self.isUnreadableFolder(item.url) {
                item.needsFullDiskAccess = true
            } else {
                item.size = DiskUsage.measure(item.url).size
            }
            return item
        }
        return [bundle] + found
    }

    /// A folder macOS won't let Cleana list, like another app's protected data.
    private nonisolated static func isUnreadableFolder(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false), isDirectory: &isDirectory), isDirectory.boolValue else { return false }
        return (try? FileManager.default.contentsOfDirectory(atPath: url.path(percentEncoded: false))) == nil
    }

    // MARK: - Selection

    func toggle(_ item: Leftover) {
        if selection.contains(item.url) { selection.remove(item.url) } else { selection.insert(item.url) }
    }

    // MARK: - Uninstall

    func uninstall() {
        guard let app = selectedApp, !isUninstalling else { return }
        let items = selectedLeftovers
        guard !items.isEmpty else { return }
        isUninstalling = true
        isStopping = false
        freedSoFar = 0
        let finder = LeftoverFinder(home: FileManager.default.homeDirectoryForCurrentUser)
        uninstallTask = Task {
            let outcome = await AppUninstaller().uninstall(
                app, items: items, allowedFolders: finder.allowedFolders,
                report: { stage = $0 },
                removed: { item in
                    freedSoFar += item.size
                    withAnimation(.smooth) {
                        leftovers.removeAll { $0.url == item.url }
                        selection.remove(item.url)
                    }
                }
            )
            lastOutcome = Outcome(appName: app.name, freed: outcome.freed, failures: outcome.failures, wasStopped: outcome.wasStopped)
            stage = nil
            uninstallTask = nil
            isUninstalling = false
            if !FileManager.default.fileExists(atPath: app.url.path(percentEncoded: false)) {
                apps.removeAll { $0.id == app.id }
                selectedAppID = nil
            } else {
                loadLeftovers()
            }
        }
    }

    /// Stops before the next item. Not offered once the password prompt is up.
    func stopUninstall() {
        guard isUninstalling, !isStopping else { return }
        if case .waitingForAdmin = stage { return }
        isStopping = true
        uninstallTask?.cancel()
    }

    func dismissOutcome() { lastOutcome = nil }
}

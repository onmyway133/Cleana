import Foundation

/// Lists the apps a user can uninstall.
nonisolated enum AppLibrary {
    /// Folders searched for apps, including one level of subfolders like `Utilities` or `Setapp`.
    static func folders(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [URL] {
        [URL(filePath: "/Applications"), home.appending(path: "Applications")]
    }

    @concurrent
    static func load(home: URL = FileManager.default.homeDirectoryForCurrentUser) async -> [InstalledApp] {
        var apps: [InstalledApp] = []
        var seen = Set<String>()
        for folder in folders(home: home) {
            for url in appBundles(in: folder, depth: 1) {
                guard let app = app(at: url), seen.insert(app.url.path(percentEncoded: false)).inserted else { continue }
                apps.append(app)
            }
        }
        return apps.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private static func appBundles(in folder: URL, depth: Int) -> [URL] {
        let children = (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        return children.flatMap { url -> [URL] in
            if url.pathExtension == "app" { return [url] }
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            guard depth > 0, values?.isDirectory == true, values?.isSymbolicLink != true else { return [] }
            return appBundles(in: url, depth: depth - 1)
        }
    }

    static func app(at url: URL) -> InstalledApp? {
        guard let bundle = Bundle(url: url), let bundleID = bundle.bundleIdentifier else { return nil }
        guard !isProtected(bundleID: bundleID, url: url) else { return nil }
        let info = bundle.infoDictionary ?? [:]
        let name = (info["CFBundleDisplayName"] as? String)
            ?? (info["CFBundleName"] as? String)
            ?? url.deletingPathExtension().lastPathComponent
        let receipt = url.appending(path: "Contents/_MASReceipt/receipt")
        let lastUsed = (try? url.resourceValues(forKeys: [.contentAccessDateKey]))?.contentAccessDate
        return InstalledApp(
            url: url,
            name: name,
            bundleID: bundleID,
            version: info["CFBundleShortVersionString"] as? String,
            isAppStore: FileManager.default.fileExists(atPath: receipt.path(percentEncoded: false)),
            size: nil,
            lastUsed: lastUsed
        )
    }

    /// Apple's own apps and Cleana itself are never offered for removal.
    static func isProtected(bundleID: String, url: URL) -> Bool {
        bundleID.hasPrefix("com.apple.")
            || bundleID == Bundle.main.bundleIdentifier
            || url.path(percentEncoded: false).hasPrefix("/System/")
    }
}

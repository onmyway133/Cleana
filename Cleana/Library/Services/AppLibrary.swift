import Foundation
import Security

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
        let owner = (try? FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false)))?[.ownerAccountID] as? NSNumber
        let signing = signingInfo(url)
        return InstalledApp(
            url: url,
            name: name,
            bundleID: bundleID,
            version: info["CFBundleShortVersionString"] as? String,
            isAppStore: FileManager.default.fileExists(atPath: receipt.path(percentEncoded: false)),
            isRootOwned: owner?.intValue == 0,
            teamID: signing.teamID,
            appGroups: signing.appGroups,
            embeddedIDs: embeddedIDs(url),
            lastUsed: lastUsed
        )
    }

    /// Team id and app groups from the code signature. `kSecCSSigningInformation` returns both (checked on signed apps).
    static func signingInfo(_ url: URL) -> (teamID: String?, appGroups: [String]) {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code else { return (nil, []) }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let dict = info as? [String: Any] else { return (nil, []) }
        let entitlements = dict[kSecCodeInfoEntitlementsDict as String] as? [String: Any]
        let groups = entitlements?["com.apple.security.application-groups"] as? [String] ?? []
        return (dict[kSecCodeInfoTeamIdentifier as String] as? String, groups)
    }

    /// Bundle ids of app extensions, XPC services, and login items, skipping the shared Sparkle updater.
    static func embeddedIDs(_ url: URL) -> [String] {
        let folders = ["Contents/PlugIns", "Contents/XPCServices", "Contents/Library/LoginItems", "Contents/Library/LaunchServices"]
        let ids = folders.flatMap { folder -> [String] in
            let children = (try? FileManager.default.contentsOfDirectory(at: url.appending(path: folder), includingPropertiesForKeys: nil)) ?? []
            return children.compactMap { Bundle(url: $0)?.bundleIdentifier }
        }
        return Array(Set(ids.filter { !$0.hasPrefix("org.sparkle-project.") })).sorted()
    }

    /// Apple apps people install themselves, from the App Store or developer.apple.com. Other Apple apps ship with macOS.
    static let removableApplePrefixes = [
        "com.apple.dt.",            // Xcode, Instruments, FileMerge
        "com.apple.iWork.",         // Pages, Numbers, Keynote
        "com.apple.FinalCut", "com.apple.Motion", "com.apple.Compressor", "com.apple.logic", "com.apple.MainStage",
        "com.apple.garageband", "com.apple.iMovie", "com.apple.Playgrounds",
        "com.apple.IconComposer", "com.apple.SFSymbols", "com.apple.TestFlight", "com.apple.TransporterApp",
    ]

    /// Apple's built-in apps, anything in /System, and Cleana itself are never offered for removal.
    static func isProtected(bundleID: String, url: URL) -> Bool {
        if url.path(percentEncoded: false).hasPrefix("/System/") || bundleID == Bundle.main.bundleIdentifier { return true }
        guard bundleID.hasPrefix("com.apple.") else { return false }
        return !removableApplePrefixes.contains { bundleID.hasPrefix($0) }
    }
}

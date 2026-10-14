import Foundation

/// An app bundle found in an Applications folder.
nonisolated struct InstalledApp: Identifiable, Hashable, Sendable {
    var id: URL { url }
    let url: URL
    let name: String
    let bundleID: String
    let version: String?
    let isAppStore: Bool
    /// Owned by root, like App Store apps, so moving it needs an administrator password.
    let isRootOwned: Bool
    let teamID: String?
    /// App group ids from the code signature, the exact names of its group containers.
    let appGroups: [String]
    /// Bundle ids of extensions, XPC services and login items inside the app.
    let embeddedIDs: [String]
    var lastUsed: Date?

    /// The app's own id plus its embedded ones, which also leave data behind.
    var allIDs: [String] { [bundleID] + embeddedIDs }
}

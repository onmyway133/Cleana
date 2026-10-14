import Foundation

/// An app bundle found in an Applications folder.
nonisolated struct InstalledApp: Identifiable, Hashable, Sendable {
    var id: URL { url }
    let url: URL
    let name: String
    let bundleID: String
    let version: String?
    let isAppStore: Bool
    var size: Int64?
    var lastUsed: Date?
}

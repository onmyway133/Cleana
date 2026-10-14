import AppKit

/// Detects Full Disk Access by reading folders only it unlocks. Never touches other apps' containers,
/// since that would trigger the "access data from other apps" prompt.
enum FullDiskAccess {
    nonisolated static func isGranted(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> Bool {
        for path in ["Library/Safari", "Library/Mail", "Library/Cookies"] {
            let url = home.appending(path: path)
            guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else { continue }
            return (try? FileManager.default.contentsOfDirectory(atPath: url.path(percentEncoded: false))) != nil
        }
        return false
    }

    static func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }
}

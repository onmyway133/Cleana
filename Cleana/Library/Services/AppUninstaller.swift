import AppKit

/// Removes an app and its leftovers: quits it, moves what it can to the Trash, and asks for an
/// administrator password once for anything it can't move itself.
@MainActor
struct AppUninstaller {
    let home: URL = FileManager.default.homeDirectoryForCurrentUser

    struct Outcome {
        var removed: [Leftover] = []
        var failures: [String] = []
        var freed: Int64 { removed.reduce(0) { $0 + $1.size } }
    }

    func uninstall(_ app: InstalledApp, items: [Leftover], allowedFolders: [URL]) async -> Outcome {
        var outcome = Outcome()
        let safe = items.filter { UninstallSafety.isRemovable($0.url, app: app, allowedFolders: allowedFolders) }
        outcome.failures += items.filter { !safe.contains($0) }.map { "\($0.url.lastPathComponent): not in a known app data folder" }

        await quit(app)

        var needsAdmin: [Leftover] = []
        for item in safe {
            if item.needsAdmin { needsAdmin.append(item); continue }
            do {
                if item.kind == .launchItems { await unloadUserAgent(item.url) }
                try FileManager.default.trashItem(at: item.url, resultingItemURL: nil)
                outcome.removed.append(item)
            } catch {
                needsAdmin.append(item)
            }
        }

        if !needsAdmin.isEmpty {
            var message = "Couldn't move it"
            do { try AdminBatch.moveToTrash(needsAdmin.map(\.url), label: app.name, home: home) } catch { message = error.localizedDescription }
            // Judge each item by whether it's gone, since the batch keeps going past failures.
            for item in needsAdmin {
                if FileManager.default.fileExists(atPath: item.url.path(percentEncoded: false)) {
                    outcome.failures.append("\(item.url.lastPathComponent): \(message)")
                } else {
                    outcome.removed.append(item)
                }
            }
        }
        return outcome
    }

    /// Asks the app and its helpers to quit, then forces them after a few seconds.
    func quit(_ app: InstalledApp) async {
        let running = app.allIDs.flatMap { NSRunningApplication.runningApplications(withBundleIdentifier: $0) }
        guard !running.isEmpty else { return }
        running.forEach { $0.terminate() }
        for _ in 0..<25 where running.contains(where: { !$0.isTerminated }) {
            try? await Task.sleep(for: .milliseconds(200))
        }
        running.filter { !$0.isTerminated }.forEach { $0.forceTerminate() }
    }

    private func unloadUserAgent(_ plist: URL) async {
        _ = try? await Shell.run("/bin/launchctl", ["bootout", "gui/\(getuid())", plist.path(percentEncoded: false)])
    }
}

/// Moves root-owned items into the user's Trash with one administrator prompt.
enum AdminBatch {
    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    static func moveToTrash(_ urls: [URL], label: String, home: URL) throws {
        let stamp = Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)).replacing(":", with: ".")
        let trash = home.appending(path: ".Trash/\(label) \(stamp)").path(percentEncoded: false)
        var lines = ["status=0", "mkdir -p \(quote(trash))"]
        for (index, url) in urls.enumerated() {
            let path = url.path(percentEncoded: false)
            if path.hasPrefix("/Library/LaunchDaemons/") || path.hasPrefix("/Library/LaunchAgents/") {
                lines.append("launchctl bootout system \(quote(path)) 2>/dev/null")
            }
            lines.append("mv -f \(quote(path)) \(quote("\(trash)/\(index + 1) \(url.lastPathComponent)")) || status=1")
        }
        lines.append("chown -R \(getuid()) \(quote(trash))")
        lines.append("exit $status")
        try run(lines.joined(separator: "; "))
    }

    /// Single-quotes a path for the shell, so spaces, quotes and `$` stay literal.
    static func quote(_ value: String) -> String {
        "'" + value.replacing("'", with: "'\\''") + "'"
    }

    private static func run(_ command: String) throws {
        let escaped = command.replacing("\\", with: "\\\\").replacing("\"", with: "\\\"")
        let source = "do shell script \"\(escaped)\" with administrator privileges"
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error {
            throw Failure(message: error[NSAppleScript.errorMessage] as? String ?? "Administrator access was not granted")
        }
    }
}

/// Every uninstall path must be the app itself or a direct child of a known app data folder.
nonisolated enum UninstallSafety {
    static func isRemovable(_ url: URL, app: InstalledApp, allowedFolders: [URL]) -> Bool {
        let path = url.standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/")
        if path == app.url.standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/") {
            return path.hasSuffix(".app") && !path.hasPrefix("/System/")
        }
        let parent = url.standardizedFileURL.deletingLastPathComponent().path(percentEncoded: false).trimmingSuffix("/")
        return allowedFolders.contains { $0.standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/") == parent }
    }
}

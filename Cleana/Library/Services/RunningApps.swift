import AppKit
import Darwin

/// The apps and processes running right now, to tell whether a cache is in use.
nonisolated struct RunningApps: Sendable {
    var bundleIDs: Set<String>
    var processNames: Set<String>
    /// Full paths of the running programs, like a Claude Code build in `~/.local/share/claude/versions`.
    var executablePaths: Set<String> = []

    static func current() -> RunningApps {
        let processes = processes()
        return RunningApps(
            bundleIDs: Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier)),
            processNames: processes.names,
            executablePaths: processes.paths
        )
    }

    /// Short process names and program paths from libproc, like `xcodebuild` or `launchd_sim`.
    /// Command line tools don't show up as running applications.
    private static func processes() -> (names: Set<String>, paths: Set<String>) {
        var pids = [pid_t](repeating: 0, count: 8192)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        guard count > 0 else { return ([], []) }
        var names = Set<String>()
        var paths = Set<String>()
        var buffer = [CChar](repeating: 0, count: 256)
        // PROC_PIDPATHINFO_MAXSIZE, a macro Swift doesn't import.
        var pathBuffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        for pid in pids.prefix(Int(count)) where pid > 0 {
            if proc_name(pid, &buffer, UInt32(buffer.count)) > 0 {
                names.insert(String(cString: buffer))
            }
            if proc_pidpath(pid, &pathBuffer, UInt32(pathBuffer.count)) > 0 {
                paths.insert(String(cString: pathBuffer))
            }
        }
        return (names, paths)
    }
}

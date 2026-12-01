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

    /// The working folders and program paths of every process the user can see, like a shell or
    /// Claude Code session sitting in a worktree.
    static func processFolders() -> Set<String> {
        var pids = [pid_t](repeating: 0, count: 8192)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        guard count > 0 else { return [] }
        var folders = Set<String>()
        var pathBuffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        for pid in pids.prefix(Int(count)) where pid > 0 {
            var info = proc_vnodepathinfo()
            let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
            if proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size {
                let path = withUnsafeBytes(of: info.pvi_cdir.vip_path) { bytes in
                    String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
                }
                if !path.isEmpty, path != "/" { folders.insert(path) }
            }
            let length = proc_pidpath(pid, &pathBuffer, UInt32(pathBuffer.count))
            if length > 0 {
                folders.insert(String(decoding: pathBuffer.prefix(Int(length)).map { UInt8(bitPattern: $0) }, as: UTF8.self))
            }
        }
        return folders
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

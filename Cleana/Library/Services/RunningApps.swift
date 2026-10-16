import AppKit
import Darwin

/// The apps and processes running right now, to tell whether a cache is in use.
nonisolated struct RunningApps: Sendable {
    var bundleIDs: Set<String>
    var processNames: Set<String>

    static func current() -> RunningApps {
        RunningApps(
            bundleIDs: Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier)),
            processNames: processNames()
        )
    }

    /// Short process names from libproc, like `xcodebuild` or `launchd_sim`. Command line tools don't show up as running applications.
    private static func processNames() -> Set<String> {
        var pids = [pid_t](repeating: 0, count: 8192)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        guard count > 0 else { return [] }
        var names = Set<String>()
        var buffer = [CChar](repeating: 0, count: 256)
        for pid in pids.prefix(Int(count)) where pid > 0 {
            if proc_name(pid, &buffer, UInt32(buffer.count)) > 0 {
                names.insert(String(cString: buffer))
            }
        }
        return names
    }
}

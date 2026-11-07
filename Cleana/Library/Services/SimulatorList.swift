import Foundation

/// Parses `xcrun simctl list devices -j` output.
nonisolated enum SimulatorList {
    struct Device: Sendable, Equatable {
        let udid: String
        let name: String
        let runtime: String
        let isAvailable: Bool
        /// Size of the device's data folder as reported by simctl.
        let size: Int64?
        let lastUsed: Date?
        /// Running, booting or shutting down, so not safe to delete.
        var isBooted = false
    }

    private struct Root: Decodable {
        let devices: [String: [Entry]]
    }

    private struct Entry: Decodable {
        let udid: String
        let name: String
        let isAvailable: Bool?
        let dataPathSize: Int64?
        let lastUsedAt: String?
        let state: String?
    }

    static func devices(from data: Data) -> [Device] {
        guard let root = try? JSONDecoder().decode(Root.self, from: data) else { return [] }
        let dates = ISO8601DateFormatter()
        return root.devices.flatMap { runtime, entries in
            entries.map {
                Device(
                    udid: $0.udid,
                    name: $0.name,
                    runtime: runtimeName(runtime),
                    isAvailable: $0.isAvailable == true,
                    size: $0.dataPathSize,
                    lastUsed: $0.lastUsedAt.flatMap { dates.date(from: $0) },
                    isBooted: $0.state.map { $0 != "Shutdown" } ?? false
                )
            }
        }
        .sorted { $0.name < $1.name }
    }

    /// `com.apple.CoreSimulator.SimRuntime.iOS-17-2` becomes `iOS 17.2`.
    static func runtimeName(_ identifier: String) -> String {
        let last = identifier.split(separator: ".").last.map(String.init) ?? identifier
        let parts = last.split(separator: "-")
        guard let platform = parts.first else { return last }
        let version = parts.dropFirst().joined(separator: ".")
        return version.isEmpty ? String(platform) : "\(platform) \(version)"
    }
}

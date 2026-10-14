import Foundation

/// Parses `xcrun simctl list devices -j` output.
nonisolated enum SimulatorList {
    struct Device: Sendable, Equatable {
        let udid: String
        let name: String
        let runtime: String
    }

    private struct Root: Decodable {
        let devices: [String: [Entry]]
    }

    private struct Entry: Decodable {
        let udid: String
        let name: String
        let isAvailable: Bool?
    }

    static func unavailableDevices(from data: Data) -> [Device] {
        guard let root = try? JSONDecoder().decode(Root.self, from: data) else { return [] }
        return root.devices.flatMap { runtime, entries in
            entries
                .filter { $0.isAvailable != true }
                .map { Device(udid: $0.udid, name: $0.name, runtime: runtimeName(runtime)) }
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

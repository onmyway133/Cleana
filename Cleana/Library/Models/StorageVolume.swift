import Foundation
import SFSafeSymbols

/// A mounted volume's capacity: how much is used, how much macOS can purge, and how much is free.
nonisolated struct StorageVolume: Identifiable, Hashable, Sendable {
    let url: URL
    let name: String
    let total: Int64
    /// Free space counting what macOS can purge on demand, which is what Finder shows.
    let available: Int64
    /// Free right now, without purging anything.
    let freeNow: Int64
    let isStartup: Bool
    let isInternal: Bool
    let isEjectable: Bool

    var id: URL { url }

    /// `availableForImportantUsage` reads 0 on some volumes (disk images), so it falls back to `availableNow`.
    init(url: URL, name: String, total: Int64, availableForImportantUsage: Int64, availableNow: Int64,
         isStartup: Bool, isInternal: Bool, isEjectable: Bool) {
        self.url = url
        self.name = name
        self.total = max(total, 0)
        freeNow = min(max(availableNow, 0), self.total)
        available = min(max(availableForImportantUsage, freeNow), self.total)
        self.isStartup = isStartup
        self.isInternal = isInternal
        self.isEjectable = isEjectable
    }

    var used: Int64 { total - available }
    var purgeable: Int64 { available - freeNow }

    var usedFraction: Double { fraction(used) }
    var purgeableFraction: Double { fraction(purgeable) }

    var level: Level {
        let free = 1 - usedFraction
        if free < 0.1 { return .critical }
        if free < 0.2 { return .low }
        return .normal
    }

    enum Level {
        case normal, low, critical
    }

    var kind: String {
        if isStartup { return "Startup disk" }
        if isInternal { return "Internal" }
        return isEjectable ? "External" : "Volume"
    }

    var symbol: SFSymbol { isInternal ? .internaldriveFill : .externaldriveFill }

    private func fraction(_ bytes: Int64) -> Double {
        total > 0 ? Double(bytes) / Double(total) : 0
    }
}

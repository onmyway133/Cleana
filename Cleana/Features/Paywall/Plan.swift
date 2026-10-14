import Observation
import ReuseAcross

/// Licensed Macs scan without limits; others get `ScanLimit.perDay` scans a day. Feature code asks this,
/// never the license or the stored count directly.
@MainActor @Observable
final class Plan {
    static let shared = Plan()

    /// True when the paywall was opened because today's scans ran out.
    private(set) var reachedScanLimit = false

    var isPro: Bool { PurchaseManager.shared.hasPro }

    var scansLeftToday: Int { Settings.shared.scanLimit.remaining(at: .now) }

    /// Counts a scan, or opens the paywall and returns `false` when today's scans are used up.
    func allowsScan() -> Bool {
        if isPro { return true }
        let limit = Settings.shared.scanLimit
        guard limit.remaining(at: .now) > 0 else {
            showPaywall(reachedScanLimit: true)
            return false
        }
        Settings.shared.scanLimit = limit.recording(at: .now)
        return true
    }

    func showPaywall(reachedScanLimit: Bool = false) {
        self.reachedScanLimit = reachedScanLimit
        WindowOpener.shared.show(id: WindowOpener.paywallID)
    }
}

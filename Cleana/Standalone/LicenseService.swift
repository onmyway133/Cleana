#if STANDALONE
import Foundation
import ReuseAcross

/// Gumroad license keys through ReuseAcross. A valid key sets `PurchaseManager.shared.hasPro`.
@MainActor
final class LicenseService {
    static let shared = LicenseService()

    func setup() {
        Config.license.paymentMethods = [.gumroad]
        Config.license.gumroad.productId = "8uSq4VFW6sEhtX6P6VZygQ=="
        Config.license.gumroad.buyUrl = URL(string: "https://indiegoodies.gumroad.com/l/cleana")
        Config.license.gumroad.onUpdateLicense = { license in
            PurchaseManager.shared.hasPro = license?.ok == true
        }
    }

    func validate() async {
        // @AppStorage may not be readable immediately at launch.
        try? await Task.sleep(for: .milliseconds(500))
        await LicenseManager.shared.validate()
    }

    func showLicense() {
        LicenseManager.shared.showLicenseView()
    }

    func buy() {
        LicenseManager.shared.paymentMethod = .gumroad
        LicenseManager.shared.buyNow()
    }
}
#endif

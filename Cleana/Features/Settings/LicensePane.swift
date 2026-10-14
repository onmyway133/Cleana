#if STANDALONE
import ReuseAcross
import SFSafeSymbols
import SwiftUI

struct LicensePane: View {
    @ObservedObject private var gumroad = Gumroad.Service.shared

    var body: some View {
        Form {
            if let license = gumroad.license?.wrappedValue, license.ok {
                Section {
                    LicensedHero(email: license.meta.customer_email)
                    LabeledContent("License") {
                        manageButton
                    }
                }
            } else {
                Section {
                    LabeledContent {
                        manageButton
                    } label: {
                        Text("Not activated")
                        Text("Enter the license key from your Gumroad receipt to activate Cleana.")
                    }
                    LabeledContent {
                        Button("Buy Cleana…", systemSymbol: .cartFill) { LicenseService.shared.buy() }
                            .buttonStyle(.glass)
                            .buttonBorderShape(.capsule)
                    } label: {
                        Text("Get a license")
                        Text("Checkout opens in your browser.")
                    }
                }
                Section {
                    PlanRow()
                }
            }
        }
    }

    private var manageButton: some View {
        Button("Manage License…") { LicenseService.shared.showLicense() }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
    }
}

private struct LicensedHero: View {
    let email: String

    var body: some View {
        VStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 80, height: 80)
                .shadow(color: .black.opacity(0.18), radius: 10, y: 5)
                .overlay(alignment: .bottomTrailing) {
                    Image(systemSymbol: .checkmarkSealFill)
                        .font(.system(size: 26))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .green)
                        .background(Circle().fill(.background).padding(2))
                        .offset(x: 6, y: 6)
                }
                .accessibilityHidden(true)
            Text("Cleana Pro")
                .font(.title2.weight(.bold))
            Label("Licensed", systemSymbol: .checkmarkCircleFill)
                .font(.callout.weight(.semibold))
                .foregroundStyle(.green)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(.green.opacity(0.15), in: .capsule)
            Text("No limits on this Mac. Thank you for supporting Cleana.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if !email.isEmpty {
                Text(verbatim: email)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }
}
#endif

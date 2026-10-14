#if STANDALONE
import ReuseAcross
import SFSafeSymbols
import SwiftUI

/// The plan as a settings row: scans left today with a way to Pro, or a thank-you once licensed.
struct PlanRow: View {
    @ObservedObject private var purchases = PurchaseManager.shared

    var body: some View {
        if purchases.hasPro {
            Label {
                Text("Cleana Pro")
                Text("Licensed. No limits on this Mac.")
            } icon: {
                badge(.checkmarkSealFill, color: .green)
            }
        } else {
            LabeledContent {
                Button("See Cleana Pro…", systemSymbol: .sparkles) { Plan.shared.showPaywall() }
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.capsule)
            } label: {
                Label {
                    Text("^[\(Plan.shared.scansLeftToday) scan](inflect: true) left today")
                    Text("Up to \(ScanLimit.perDay) scans a day. A license removes the limit.")
                } icon: {
                    badge(.crownFill, color: .orange)
                }
            }
        }
    }

    private func badge(_ symbol: SFSymbol, color: Color) -> some View {
        Image(systemSymbol: symbol)
            .tile(color: color, size: 32)
            .accessibilityHidden(true)
    }
}
#endif

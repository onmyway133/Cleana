#if STANDALONE
import ReuseAcross
import SFSafeSymbols
import SwiftUI

/// What a license adds and how to buy or activate one. Turns into a thank-you once a license is activated,
/// even from the license window it opened.
struct PaywallView: View {
    @ObservedObject private var purchases = PurchaseManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        ZStack {
            PaywallBackground()
            Group {
                if purchases.hasPro {
                    thanks
                        .padding(28)
                        .transition(.opacity.combined(with: .scale(scale: reduceMotion ? 1 : 0.96)))
                } else {
                    offer
                        .transition(.opacity)
                }
            }
        }
        .frame(width: 580, height: 620)
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.85), value: purchases.hasPro)
    }

    private func close() {
        dismissWindow(id: WindowOpener.paywallID)
    }

    // MARK: Offer

    private var offer: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 22) {
                    header
                    FeatureGrid(reachedLimit: Plan.shared.reachedScanLimit)
                    // TODO: Add a testimonial row once there are real quotes from Cleana users.
                }
                .padding(.vertical, 28)
            }
            .contentMargins(.horizontal, 28, for: .scrollContent)
            .defaultScrollAnchor(.top)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            footer
                .padding(.horizontal, 28)
                .padding(.top, 16)
                .padding(.bottom, 24)
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 84, height: 84)
                .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
                .accessibilityHidden(true)
            Text("Cleana Pro")
                .font(.largeTitle.weight(.bold))
            Text(subtitle)
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 440)
            ScansStatus(left: Plan.shared.scansLeftToday)
        }
        .padding(.top, 8)
    }

    private var subtitle: LocalizedStringKey {
        if Plan.shared.reachedScanLimit {
            return "You've used today's \(ScanLimit.perDay) scans. A license removes the daily limit."
        }
        return "Scan as often as you like and support an independent developer."
    }

    private var footer: some View {
        VStack(spacing: 12) {
            HStack {
                Button("Enter License Key…") { LicenseService.shared.showLicense() }
                Spacer()
                Button("Not Now", action: close)
                    .keyboardShortcut(.cancelAction)
                Button("Buy", systemSymbol: .cartFill) { LicenseService.shared.buy() }
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .controlSize(.large)

            Text("Checkout opens in your browser. Your license key comes with the receipt from Gumroad.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: Thanks

    private var thanks: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemSymbol: .checkmarkSealFill)
                .font(.system(size: 64))
                .foregroundStyle(.white, .green)
                .symbolEffect(.bounce, options: .nonRepeating)
                .frame(width: 120, height: 120)
                .glassEffect(.regular.tint(.green.opacity(0.25)), in: .circle)
                .accessibilityHidden(true)
            Text("Thanks for Supporting Cleana")
                .font(.largeTitle.weight(.bold))
                .multilineTextAlignment(.center)
            Text("No more limits on this Mac.")
                .font(.title3)
                .foregroundStyle(.secondary)
            if let email = Gumroad.Service.shared.license?.wrappedValue.meta.customer_email, !email.isEmpty {
                Text(verbatim: email)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Done", action: close)
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity)
    }
}

/// A glass capsule with the scans left today.
private struct ScansStatus: View {
    let left: Int

    var body: some View {
        Label {
            if left > 0 {
                Text("^[\(left) scan](inflect: true) left today")
            } else {
                Text("No scans left today")
            }
        } icon: {
            Image(systemSymbol: left > 0 ? .magnifyingglass : .clockBadgeExclamationmark)
                .foregroundStyle(left > 0 ? Color.accentColor : .orange)
        }
        .font(.callout.weight(.medium))
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .glassEffect(.regular, in: .capsule)
    }
}

/// What a license adds as glass tiles, next to what everyone gets on a plain fill.
private struct FeatureGrid: View {
    let reachedLimit: Bool

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    FeatureTile(
                        symbol: .magnifyingglass,
                        color: .pink,
                        title: "Unlimited Scans",
                        detail: "Scan after every build, branch switch or install. Without a license, Cleana scans \(ScanLimit.perDay) times a day.",
                        isHighlighted: reachedLimit
                    )
                    FeatureTile(
                        symbol: .heartFill,
                        color: .red,
                        title: "Support Indie Development",
                        detail: "Your license pays for new tools to clean, new ecosystems and every future update.",
                        isHighlighted: false
                    )
                }
                GridRow {
                    IncludedTile()
                        .gridCellColumns(2)
                }
            }
        }
    }
}

private struct FeatureTile: View {
    let symbol: SFSymbol
    let color: Color
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let isHighlighted: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemSymbol: symbol)
                .tile(color: color, size: 30)
                .accessibilityHidden(true)
            Text(title)
                .font(.headline)
            Text(detail)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 136, alignment: .topLeading)
        // The reached limit gets a tinted fill, never an outline.
        .glassEffect(isHighlighted ? .regular.tint(color.opacity(0.28)) : .regular, in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isHighlighted ? .isSelected : [])
    }
}

/// What everyone keeps. A plain fill instead of glass so it reads as context, not an offer.
private struct IncludedTile: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemSymbol: .checkmarkCircleFill)
                .tile(color: .gray, size: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Always Included")
                    .font(.headline)
                Text("Every scan target, review before cleaning, the app uninstaller and updates.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary.opacity(0.6), in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }
}

/// The app icon's pink as a slowly drifting mesh under the glass. Toned down with the window background so
/// text stays readable, and still when Reduce Motion is on.
private struct PaywallBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private static let colors: [Color] = [
        Color(red: 0.98, green: 0.72, blue: 0.84), Color(red: 1.00, green: 0.86, blue: 0.92), Color(red: 0.91, green: 0.31, blue: 0.56),
        Color(red: 1.00, green: 0.93, blue: 0.96), Color(red: 0.95, green: 0.55, blue: 0.72), Color(red: 0.99, green: 0.80, blue: 0.88),
        Color(red: 0.86, green: 0.25, blue: 0.50), Color(red: 0.97, green: 0.66, blue: 0.80), Color(red: 1.00, green: 0.89, blue: 0.94),
    ]

    var body: some View {
        ZStack {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
                MeshGradient(
                    width: 3,
                    height: 3,
                    points: points(at: reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate),
                    colors: Self.colors,
                    smoothsColors: true
                )
            }
            Rectangle()
                .fill(.background)
                .opacity(reduceTransparency ? 0.9 : colorScheme == .dark ? 0.6 : 0.5)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    /// Corners stay put, edge points slide along their edge, and the center wanders, each on its own slow cycle.
    private func points(at time: TimeInterval) -> [SIMD2<Float>] {
        func wave(_ period: Double, _ phase: Double = 0) -> Float {
            Float(sin(time * 2 * .pi / period + phase))
        }
        return [
            [0, 0], [0.5 + 0.18 * wave(13), 0], [1, 0],
            [0, 0.5 + 0.18 * wave(11, 1)], [0.5 + 0.16 * wave(9, 2), 0.5 + 0.14 * wave(15, 0.5)], [1, 0.5 + 0.18 * wave(12, 3)],
            [0, 1], [0.5 + 0.18 * wave(14, 4), 1], [1, 1],
        ]
    }
}
#endif

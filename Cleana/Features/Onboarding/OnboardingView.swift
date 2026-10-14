import KeyboardShortcuts
import LaunchAtLogin
import SFSafeSymbols
import SwiftUI

/// First-run window: a short tour of scanning and uninstalling, then setup.
struct OnboardingView: View {
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = Page.welcome
    @State private var goesForward = true

    enum Page: Int, CaseIterable {
        case welcome, scan, uninstall, setup
    }

    var body: some View {
        VStack(spacing: 0) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .id(page)
                .transition(transition)
            footer
                .padding(.horizontal, 28)
                .padding(.bottom, 24)
        }
        .frame(width: 620, height: 600)
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.9), value: page)
        .onDisappear { Settings.shared.hasCompletedOnboarding = true }
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case .welcome: WelcomePage()
        case .scan:
            FeaturePage(
                image: "Onboard-main",
                title: "See Where Your Disk Space Went",
                text: "One scan checks Xcode, JavaScript, Rust, Go, Python, Java, Android and more, then sorts what it found by size."
            )
        case .uninstall:
            FeaturePage(
                image: "Onboard-uninstall",
                title: "Remove Apps and What They Left",
                text: "Pick an app and Cleana finds its caches, preferences, containers and launch agents by bundle id."
            )
        case .setup: SetupPage()
        }
    }

    private var transition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: goesForward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: goesForward ? .leading : .trailing).combined(with: .opacity)
        )
    }

    private var footer: some View {
        HStack {
            if page == .welcome {
                Button("Skip Tour") { go(to: .setup) }
            } else {
                Button("Back") { go(to: Page(rawValue: page.rawValue - 1) ?? .welcome) }
            }
            Spacer()
            PageDots(count: Page.allCases.count, current: page.rawValue)
            Spacer()
            Button(primaryTitle, action: next)
                .buttonStyle(.glassProminent)
                .keyboardShortcut(.defaultAction)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
    }

    private var primaryTitle: LocalizedStringKey {
        switch page {
        case .welcome: "Take the Tour"
        case .setup: "Get Started"
        default: "Next"
        }
    }

    private func next() {
        if let following = Page(rawValue: page.rawValue + 1) {
            go(to: following)
        } else {
            Settings.shared.hasCompletedOnboarding = true
            dismissWindow(id: WindowOpener.onboardingID)
            WindowOpener.shared.showMain()
        }
    }

    private func go(to target: Page) {
        goesForward = target.rawValue > page.rawValue
        page = target
    }
}

private struct WelcomePage: View {
    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
                .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
                .accessibilityHidden(true)
            Text("Welcome to Cleana")
                .font(.largeTitle.weight(.bold))
            Text("Find the build output, caches, old simulators and leftovers your developer tools pile up, review every item, and clear them in one click.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 460)
        }
        .padding(28)
    }
}

private struct FeaturePage: View {
    let image: String
    let title: LocalizedStringKey
    let text: LocalizedStringKey

    var body: some View {
        VStack(spacing: 18) {
            Image(image)
                .resizable()
                .scaledToFit()
                .clipShape(.rect(cornerRadius: 12))
                .shadow(color: .black.opacity(0.2), radius: 14, y: 8)
                .frame(maxWidth: 520)
                .accessibilityHidden(true)
            VStack(spacing: 8) {
                Text(title)
                    .font(.title.weight(.bold))
                Text(text)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 480)
            }
        }
        .padding(28)
    }
}

private struct SetupPage: View {
    @Environment(\.appearsActive) private var appearsActive
    @State private var hasFullDiskAccess = FullDiskAccess.isGranted()

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 8) {
                Text("Set Up Cleana")
                    .font(.largeTitle.weight(.bold))
                Text("You can change these any time in Settings.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 0) {
                SetupRow(symbol: .externaldriveFill, color: .blue, title: "Full Disk Access", detail: "Optional. Lets Cleana find app leftovers in protected folders like Containers.") {
                    if hasFullDiskAccess {
                        Label("Allowed", systemSymbol: .checkmarkCircleFill)
                            .foregroundStyle(.green)
                            .font(.callout.weight(.medium))
                    } else {
                        Button("Allow") { FullDiskAccess.openSettings() }
                            .buttonStyle(.glass)
                            .buttonBorderShape(.capsule)
                    }
                }
                Divider().padding(.leading, 56)
                SetupRow(symbol: .keyboardFill, color: .orange, title: "Show Cleana", detail: "A global shortcut to bring Cleana up from anywhere.") {
                    KeyboardShortcuts.Recorder(for: .showMainWindow)
                }
                Divider().padding(.leading, 56)
                SetupRow(symbol: .powerCircleFill, color: .gray, title: "Launch at Login", detail: "Keep Cleana ready when you start your Mac.") {
                    LaunchAtLogin.Toggle { EmptyView() }
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
            }
            .padding(.vertical, 4)
            .background(.background.secondary, in: .rect(cornerRadius: 14))
            .frame(maxWidth: 520)
        }
        .padding(28)
        .onChange(of: appearsActive) { _, active in
            if active { hasFullDiskAccess = FullDiskAccess.isGranted() }
        }
    }
}

private struct SetupRow<Accessory: View>: View {
    let symbol: SFSymbol
    let color: Color
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    @ViewBuilder let accessory: Accessory

    var body: some View {
        HStack(spacing: 12) {
            Image(systemSymbol: symbol)
                .tile(color: color, size: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            accessory
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}

/// The selected dot is wider and tinted. No outlines.
private struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                    .frame(width: index == current ? 18 : 7, height: 7)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Page \(current + 1) of \(count)")
    }
}

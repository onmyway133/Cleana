import AppKit
import SFSafeSymbols
import SwiftUI

/// How much space each disk uses and has left.
struct StorageView: View {
    @Binding var route: Route?
    @State private var storage = StorageStore.shared
    @Environment(CleanStore.self) private var store
    @State private var ejectError: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if let startup = storage.startup {
                    VolumeCard(volume: startup, isHero: true, freeUpSpace: freeUpSpace, eject: nil)
                }
                if !others.isEmpty {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 16)], spacing: 16) {
                        ForEach(others) { volume in
                            VolumeCard(volume: volume, isHero: false, freeUpSpace: nil, eject: volume.isEjectable ? { eject(volume) } : nil)
                        }
                    }
                }
                if storage.hasLoaded && storage.volumes.isEmpty {
                    Text("No disks found.").foregroundStyle(.secondary)
                }
            }
            .padding(24)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
            .animation(.smooth, value: storage.volumes)
        }
        .navigationTitle("Storage")
        .overlay {
            if !storage.hasLoaded { ProgressView() }
        }
        .onAppear { storage.refresh() }
        .alert("Couldn't eject", isPresented: .constant(ejectError != nil)) {
            Button("OK") { ejectError = nil }
        } message: {
            Text(ejectError ?? "")
        }
    }

    private var others: [StorageVolume] { storage.volumes.filter { !$0.isStartup } }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemSymbol: .internaldriveFill)
                .tile(color: .blue, size: 48)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Storage").font(.title2.weight(.bold))
                Text("How much space your disks use and have left.").foregroundStyle(.secondary)
            }
            Spacer()
            Button { storage.refresh() } label: {
                Label("Refresh", systemSymbol: .arrowClockwise)
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .help("Refresh")
        }
    }

    private func freeUpSpace() {
        route = .scan
        if !store.hasResults && !store.phase.isBusy { store.scan() }
    }

    private func eject(_ volume: StorageVolume) {
        do {
            try storage.eject(volume)
        } catch {
            ejectError = error.localizedDescription
        }
    }
}

/// One disk: name, a used / purgeable / free bar and the numbers behind it.
struct VolumeCard: View {
    let volume: StorageVolume
    let isHero: Bool
    let freeUpSpace: (() -> Void)?
    let eject: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: isHero ? 18 : 14) {
            HStack(spacing: 12) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: volume.url.path(percentEncoded: false)))
                    .resizable()
                    .frame(width: isHero ? 48 : 36, height: isHero ? 48 : 36)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(volume.name).font(isHero ? .title3.weight(.semibold) : .headline).lineLimit(1)
                    Text("\(volume.kind) · \(volume.total.byteText)").font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                actions
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("\(volume.available.byteText) available")
                    .font(isHero ? .largeTitle.weight(.bold) : .title2.weight(.semibold))
                    .foregroundStyle(volume.level == .normal ? AnyShapeStyle(.primary) : AnyShapeStyle(tint))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("\(volume.used.byteText) used of \(volume.total.byteText)")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            CapacityBar(volume: volume, tint: tint, height: isHero ? 16 : 10)

            legend

            if isHero, volume.level != .normal, let freeUpSpace {
                lowSpaceHint(freeUpSpace)
            }
        }
        .padding(isHero ? 22 : 18)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
        .accessibilityElement(children: .contain)
    }

    private var tint: Color {
        switch volume.level {
        case .normal: .accentColor
        case .low: .orange
        case .critical: .red
        }
    }

    @ViewBuilder
    private var actions: some View {
        HStack(spacing: 8) {
            if isHero, let freeUpSpace {
                Button("Free Up Space", systemSymbol: .sparkles, action: freeUpSpace)
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.capsule)
            }
            Button {
                NSWorkspace.shared.open(volume.url)
            } label: {
                Label("Open in Finder", systemSymbol: .folder).labelStyle(.iconOnly)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .help("Open in Finder")
            if let eject {
                Button(action: eject) {
                    Label("Eject", systemSymbol: .ejectFill).labelStyle(.iconOnly)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .help("Eject \(volume.name)")
            }
        }
    }

    private var legend: some View {
        HStack(spacing: 16) {
            LegendDot(color: tint, title: "Used", size: volume.used)
            if volume.purgeable > 0 {
                LegendDot(color: tint.opacity(0.4), title: "Purgeable", size: volume.purgeable)
                    .help("Space macOS can free on its own when needed, such as caches and local copies of iCloud files. Counted as available.")
            }
            LegendDot(color: Color.secondary.opacity(0.3), title: "Free", size: volume.freeNow)
        }
        .font(.caption)
    }

    private func lowSpaceHint(_ freeUpSpace: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Image(systemSymbol: .exclamationmarkTriangleFill)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text("Running low on space. Smart Scan finds caches and build files you can remove.")
                .font(.callout)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(tint.opacity(0.12), in: .rect(cornerRadius: 12))
    }
}

/// A rounded bar split into used, purgeable and free.
struct CapacityBar: View {
    let volume: StorageVolume
    let tint: Color
    let height: CGFloat

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                Rectangle()
                    .fill(tint.gradient)
                    .frame(width: proxy.size.width * volume.usedFraction)
                Rectangle()
                    .fill(tint.opacity(0.4))
                    .frame(width: proxy.size.width * volume.purgeableFraction)
                Spacer(minLength: 0)
            }
        }
        .frame(height: height)
        .background(Color.secondary.opacity(0.2))
        .clipShape(.capsule)
        .animation(.smooth, value: volume)
        .accessibilityElement()
        .accessibilityLabel("\(volume.name) storage")
        .accessibilityValue("\(volume.used.byteText) used, \(volume.available.byteText) available of \(volume.total.byteText)")
    }
}

private struct LegendDot: View {
    let color: Color
    let title: String
    let size: Int64

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title).foregroundStyle(.secondary)
            Text(size.byteText).monospacedDigit()
        }
    }
}

import AppKit
import SFSafeSymbols
import SwiftUI

/// The Home folder as a heatmap: tile area is size, tile color is how long since anything changed.
struct SpaceMapView: View {
    @State private var store = SpaceMapStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if store.phase == .scanning {
                ProgressBanner(
                    title: "Mapping your Home folder…",
                    detail: "\(store.progress.items.formatted()) items",
                    sizeText: store.progress.bytes.byteText,
                    stop: store.cancel
                )
            }
            if store.hadUnreadable, store.phase == .done, !FullDiskAccess.isGranted() {
                fullDiskAccessHint
            }
            if let current = store.current {
                breadcrumbs
                TreemapView(folder: current, open: store.open)
                AgeLegend()
            } else if store.phase == .idle {
                emptyState
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .navigationTitle("Space Map")
        .animation(.smooth, value: store.phase)
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemSymbol: .squareGrid3x3Fill)
                .tile(color: .green, size: 48)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Space Map").font(.title2.weight(.bold))
                Text(subtitle).foregroundStyle(.secondary)
            }
            Spacer()
            if store.phase != .scanning {
                Button(store.root == nil ? "Scan" : "Rescan", systemSymbol: .arrowClockwise, action: store.scan)
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.capsule)
            }
        }
    }

    private var subtitle: String {
        guard let root = store.root else { return "See what takes space in your Home folder, and what you haven't touched in a while." }
        return "\(root.size.byteText) in your Home folder"
    }

    private var breadcrumbs: some View {
        HStack(spacing: 4) {
            ForEach(Array(store.trail.enumerated()), id: \.element.id) { index, node in
                if index > 0 {
                    Image(systemSymbol: .chevronRight)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                let isLast = index == store.trail.count - 1
                Button {
                    store.goBack(to: index)
                } label: {
                    Text(index == 0 ? "Home" : node.name)
                        .fontWeight(isLast ? .semibold : .regular)
                        .foregroundStyle(isLast ? .primary : .secondary)
                }
                .buttonStyle(.plain)
                .disabled(isLast)
            }
            Spacer()
            if let current = store.current {
                Text(current.size.byteText)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .font(.callout)
        .lineLimit(1)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemSymbol: .squareGrid3x3Fill)
                .font(.system(size: 44))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
            Text("Map your Home folder").font(.title3.weight(.semibold))
            Text("Big tiles take the most space. Red ones haven't changed in a long time.")
                .foregroundStyle(.secondary)
            Button("Scan", systemSymbol: .arrowClockwise, action: store.scan)
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var fullDiskAccessHint: some View {
        HStack(spacing: 10) {
            Image(systemSymbol: .lockFill)
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            Text("Some folders couldn't be read. Give Cleana Full Disk Access for a complete map.")
                .font(.callout)
            Spacer(minLength: 8)
            Button("Open Settings", action: FullDiskAccess.openSettings)
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
        }
        .padding(12)
        .background(Color.orange.opacity(0.12), in: .rect(cornerRadius: 12))
    }
}

/// Flat treemap of one folder's children, drawn like a stock market heatmap.
struct TreemapView: View {
    let folder: FolderNode
    let open: (FolderNode) -> Void
    @State private var hovered: FolderNode.ID?

    private static let gap: CGFloat = 1.5

    var body: some View {
        GeometryReader { proxy in
            let tiles = layout(in: CGRect(origin: .zero, size: proxy.size))
            Canvas { context, _ in
                let now = Date.now
                for (node, rect) in tiles {
                    let tile = rect.insetBy(dx: Self.gap / 2, dy: Self.gap / 2)
                    guard tile.width > 0, tile.height > 0 else { continue }
                    var color = AgeHeat.color(for: node.lastModified, now: now)
                    if node.id == hovered { color = color.mix(with: .white, by: 0.18) }
                    context.fill(Path(tile), with: .color(color))
                    drawLabel(node, in: tile, context: context)
                }
            }
            .background(Color(white: 0.08))
            .clipShape(.rect(cornerRadius: 12))
            .onContinuousHover { phase in
                switch phase {
                case let .active(point): hovered = tiles.first { $0.1.contains(point) }?.0.id
                case .ended: hovered = nil
                }
            }
            .onTapGesture { point in
                if let node = tiles.first(where: { $0.1.contains(point) })?.0 { open(node) }
            }
            .contextMenu {
                if let node = folder.children.first(where: { $0.id == hovered }) {
                    Button("Reveal in Finder", systemSymbol: .folder) {
                        NSWorkspace.shared.activateFileViewerSelecting([node.url])
                    }
                    if node.canOpen {
                        Button("Open", systemSymbol: .arrowDownRightAndArrowUpLeft) { open(node) }
                    }
                }
            }
            .overlay(alignment: .bottomLeading) { hoverInfo }
            .accessibilityElement()
            .accessibilityLabel("Space map of \(folder.name)")
            .accessibilityValue(folder.children.prefix(5).map { "\($0.name), \($0.size.byteText)" }.joined(separator: "; "))
        }
        .frame(minHeight: 320)
        .onChange(of: folder.id) { hovered = nil }
    }

    private func layout(in rect: CGRect) -> [(FolderNode, CGRect)] {
        let rects = TreemapLayout.squarify(folder.children.map { Double($0.size) }, in: rect)
        return Array(zip(folder.children, rects))
    }

    /// Name and size, scaled to the tile like ticker symbols. Tiny tiles get no label.
    private func drawLabel(_ node: FolderNode, in rect: CGRect, context: GraphicsContext) {
        let name = node.name as NSString
        let byWidth = rect.width / CGFloat(max(name.length, 3)) * 1.5
        let fontSize = min(rect.height * 0.3, byWidth, 40)
        guard fontSize >= 9 else { return }
        let showsSize = rect.height > fontSize * 2.6
        let title = context.resolve(
            Text(node.name)
                .font(.system(size: fontSize, weight: .semibold))
                .foregroundStyle(.white)
        )
        let center = CGPoint(x: rect.midX, y: rect.midY - (showsSize ? fontSize * 0.35 : 0))
        var label = context
        label.clip(to: Path(rect))
        label.draw(title, at: center)
        if showsSize {
            let size = context.resolve(
                Text(node.size.byteText)
                    .font(.system(size: max(fontSize * 0.45, 9)).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.8))
            )
            label.draw(size, at: CGPoint(x: rect.midX, y: center.y + fontSize * 0.85))
        }
    }

    @ViewBuilder
    private var hoverInfo: some View {
        if let node = folder.children.first(where: { $0.id == hovered }) {
            HStack(spacing: 8) {
                Text(node.name).fontWeight(.semibold)
                Text(node.size.byteText).monospacedDigit()
                if let date = node.lastModified {
                    Text("changed \(date, format: .relative(presentation: .named))")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.callout)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .glassEffect(.regular, in: .capsule)
            .padding(10)
            .allowsHitTesting(false)
        }
    }
}

/// Green for recently changed, dark grey around three months, red for long untouched.
enum AgeHeat {
    private static let fresh = Color(red: 0.16, green: 0.82, blue: 0.24)
    private static let neutral = Color(red: 0.26, green: 0.27, blue: 0.29)
    private static let stale = Color(red: 0.93, green: 0.14, blue: 0.14)

    static let freshDays = 3.0
    static let neutralDays = 90.0
    static let staleDays = 730.0

    /// -1 is fresh, 0 neutral, 1 stale, on a log scale of days.
    static func heat(for date: Date?, now: Date) -> Double? {
        guard let date else { return nil }
        let days = max(now.timeIntervalSince(date) / 86_400, 1)
        let x = log10(days)
        let pivot = log10(neutralDays)
        if x < pivot {
            return -min((pivot - x) / (pivot - log10(freshDays)), 1)
        }
        return min((x - pivot) / (log10(staleDays) - pivot), 1)
    }

    static func color(for date: Date?, now: Date) -> Color {
        guard let heat = heat(for: date, now: now) else { return neutral }
        return neutral.mix(with: heat < 0 ? fresh : stale, by: abs(heat))
    }
}

private struct AgeLegend: View {
    var body: some View {
        HStack(spacing: 10) {
            Text("Changed recently").foregroundStyle(.secondary)
            LinearGradient(
                colors: [-1, -0.5, 0, 0.5, 1].map { AgeHeat.color(for: date(heat: $0), now: .now) },
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: 160, height: 8)
            .clipShape(.capsule)
            Text("Untouched for 2+ years").foregroundStyle(.secondary)
            Spacer()
            Text("Click a folder to open it").foregroundStyle(.tertiary)
        }
        .font(.caption)
    }

    /// A date that lands on this heat, for drawing the scale.
    private func date(heat: Double) -> Date {
        let pivot = log10(AgeHeat.neutralDays)
        let end = heat < 0 ? log10(AgeHeat.freshDays) : log10(AgeHeat.staleDays)
        let days = pow(10, pivot + abs(heat) * (end - pivot))
        return Date.now.addingTimeInterval(-days * 86_400)
    }
}

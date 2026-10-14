import AppKit
import SFSafeSymbols
import SwiftUI

/// Glass card listing the leftovers of one kind, like Caches or Containers.
struct LeftoverSection: View {
    let kind: Leftover.Kind
    let items: [Leftover]
    let store: UninstallStore

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(kind.title).font(.headline)
                Spacer()
                Text(items.allSatisfy(\.needsFullDiskAccess) ? "—" : items.reduce(0) { $0 + $1.size }.byteText)
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.top, 6)
            ForEach(items) { item in
                LeftoverRow(item: item, isSelected: store.selection.contains(item.url), isRemoving: isRemoving(item)) { store.toggle(item) }
                    .disabled(store.isUninstalling)
                    .transition(.opacity.combined(with: .move(edge: .leading)))
            }
        }
        .padding(8)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
    }

    private func isRemoving(_ item: Leftover) -> Bool {
        if case let .trashing(_, _, current) = store.stage { return current.url == item.url }
        return false
    }
}

struct LeftoverRow: View {
    let item: Leftover
    let isSelected: Bool
    var isRemoving = false
    let toggle: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            Toggle(isOn: Binding(get: { isSelected }, set: { _ in toggle() })) { EmptyView() }
                .toggleStyle(.checkbox)
                .labelsHidden()
                .accessibilityLabel(item.url.lastPathComponent)
            Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path(percentEncoded: false)))
                .resizable()
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                Text(item.url.deletingLastPathComponent().path(percentEncoded: false).abbreviatingHome(FileManager.default.homeDirectoryForCurrentUser))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 8)
            if isRemoving {
                ProgressView().controlSize(.small)
            }
            badges
            Text(item.needsFullDiskAccess ? "—" : item.size.byteText)
                .font(.callout)
                .monospacedDigit()
                .foregroundStyle(isSelected ? .primary : .secondary)
                .frame(minWidth: 70, alignment: .trailing)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(background, in: .rect(cornerRadius: 10))
        .contentShape(.rect(cornerRadius: 10))
        .onTapGesture(perform: toggle)
        .onHover { isHovered = $0 }
        .contextMenu {
            Button("Show in Finder", systemSymbol: .folder) { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
        }
    }

    @ViewBuilder
    private var badges: some View {
        if item.reason == .name {
            Badge(text: "Name match", color: .orange)
                .help("Matched by the app's name, not its bundle id. Check before removing.")
        }
        if item.needsAdmin {
            Badge(text: "Password", color: .secondary)
                .help("Needs an administrator password to move")
        }
    }

    private var background: AnyShapeStyle {
        if isSelected { AnyShapeStyle(.tint.opacity(0.14)) }
        else if isHovered { AnyShapeStyle(.quaternary.opacity(0.6)) }
        else { AnyShapeStyle(.clear) }
    }
}

private struct Badge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(color.opacity(0.15), in: .capsule)
    }
}

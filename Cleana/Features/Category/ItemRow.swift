import AppKit
import SFSafeSymbols
import SwiftUI

/// One found folder, file, or simulator with its checkbox, size, and age.
struct ItemRow: View {
    let item: ScanItem
    let isSelected: Bool
    var isRemoving = false
    /// A file whose icon to show instead of the item's own, like the app that owns a cache folder.
    var iconURL: URL?
    let toggle: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            Toggle(isOn: Binding(get: { isSelected }, set: { _ in toggle() })) { EmptyView() }
                .toggleStyle(.checkbox)
                .labelsHidden()
                .accessibilityLabel(item.name)
            Image(nsImage: NSWorkspace.shared.icon(forFile: (iconURL ?? item.url).path(percentEncoded: false)))
                .resizable()
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name).lineLimit(1).truncationMode(.middle)
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 8)
            if isRemoving {
                ProgressView().controlSize(.small)
            } else if isHovered {
                Button { reveal() } label: { Image(systemSymbol: .magnifyingglass) }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.small)
                    .help("Show in Finder")
            }
            Text(item.size.byteText)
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
            Button("Show in Finder", systemSymbol: .folder) { reveal() }
            Button(isSelected ? "Deselect" : "Select", systemSymbol: .checkmarkCircle, action: toggle)
        }
    }

    private var subtitle: String {
        var parts: [String] = []
        if let detail = item.detail { parts.append(detail) }
        if let date = item.lastModified {
            parts.append("Used " + date.formatted(.relative(presentation: .named)))
        }
        return parts.joined(separator: " · ")
    }

    private var background: AnyShapeStyle {
        if isSelected { AnyShapeStyle(.tint.opacity(0.14)) }
        else if isHovered { AnyShapeStyle(.quaternary.opacity(0.6)) }
        else { AnyShapeStyle(.clear) }
    }

    private func reveal() {
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }
}

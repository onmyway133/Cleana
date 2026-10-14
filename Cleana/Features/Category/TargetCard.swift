import SFSafeSymbols
import SwiftUI

/// Glass card for one target: header with select-all and size, then the found items.
struct TargetCard: View {
    let target: CleanTarget
    let result: TargetResult?
    @Environment(CleanStore.self) private var store
    @State private var isExpanded = false

    private var items: [ScanItem] { result?.items ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if isExpanded && !items.isEmpty {
                Divider().padding(.horizontal, 14)
                LazyVStack(spacing: 2) {
                    ForEach(items) { item in
                        ItemRow(item: item, isSelected: store.isSelected(item), isRemoving: store.cleaning?.current?.url == item.url) { store.toggle(item) }
                            .disabled(store.phase == .cleaning)
                            .transition(.opacity.combined(with: .move(edge: .leading)))
                    }
                }
                .padding(8)
            }
        }
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
        .animation(.smooth(duration: 0.25), value: isExpanded)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Toggle(isOn: selectAll) { EmptyView() }
                .toggleStyle(.checkbox)
                .labelsHidden()
                .disabled(items.isEmpty || store.phase == .cleaning)
                .accessibilityLabel("Select all \(target.title)")
            Image(systemSymbol: target.symbol)
                .tile(color: target.category.color, size: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(target.title).font(.headline)
                Text(target.subtitle).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(14)
        .contentShape(.rect)
        .onTapGesture { if !items.isEmpty { isExpanded.toggle() } }
    }

    @ViewBuilder
    private var trailing: some View {
        if result == nil {
            if store.phase == .scanning {
                ProgressView().controlSize(.small)
            }
        } else if items.isEmpty {
            Label("Nothing found", systemSymbol: .checkmarkCircleFill).font(.caption).foregroundStyle(.tertiary)
        } else {
            let selected = store.selectedSize(items)
            VStack(alignment: .trailing, spacing: 2) {
                SizeBadge(size: selected > 0 ? selected : result?.totalSize ?? 0, isProminent: selected > 0)
                Text(items.count == 1 ? "1 item" : "\(items.count) items").font(.caption2).foregroundStyle(.tertiary)
            }
            Image(systemSymbol: .chevronRight)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .rotationEffect(.degrees(isExpanded ? 90 : 0))
        }
    }

    private var selectAll: Binding<Bool> {
        Binding(
            get: { store.selectionState(items) != false },
            set: { store.setSelected(items, $0) }
        )
    }
}

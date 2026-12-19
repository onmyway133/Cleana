import SFSafeSymbols
import SwiftUI

/// One sidebar group, like Languages: a card per tool to drill into.
struct GroupView: View {
    let group: CleanCategory.Group
    @Binding var route: Route?
    @Environment(CleanStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if !store.isScanned(group) && !store.isScanning(group) {
                    emptyState
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14)], spacing: 14) {
                    ForEach(store.categories(in: group)) { category in
                        CategoryCard(
                            category: category,
                            totalSize: store.totalSize(category),
                            selectedSize: store.selectedSize(category),
                            itemCount: store.items(in: category).count,
                            isScanned: store.isScanned(category),
                            isScanning: store.isScanning(category)
                        ) {
                            route = .category(category)
                        }
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
            .animation(.smooth, value: store.categories(in: group))
        }
        .navigationTitle(group.title)
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemSymbol: group.symbol)
                .tile(color: group.color, size: 48)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(group.title).font(.title2.weight(.bold))
                Text(group.subtitle).foregroundStyle(.secondary)
            }
            Spacer()
            if store.isScanned(group) {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(store.selectedSize(group).byteText)
                        .font(.title2.weight(.semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text("selected of \(store.totalSize(group).byteText)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.bottom, 4)
    }

    private var emptyState: some View {
        HStack(spacing: 12) {
            Image(systemSymbol: .magnifyingglass)
                .tile(color: .accentColor, size: 28)
                .accessibilityHidden(true)
            Text("Scan \(group.title) to see what each tool left behind.")
                .foregroundStyle(.secondary)
            Spacer()
            Button("Scan", systemSymbol: .magnifyingglass) { store.scan(group.categories) }
                .disabled(store.phase.isBusy)
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
        }
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
    }
}

/// `Group > Tool` above a tool's page, like the folder trail in Space Map.
struct GroupBreadcrumbs: View {
    let category: CleanCategory
    @Binding var route: Route?

    var body: some View {
        HStack(spacing: 4) {
            Button(category.group.title) { route = .group(category.group) }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Back to \(category.group.title)")
            Image(systemSymbol: .chevronRight)
                .font(.caption)
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
            Text(category.title).fontWeight(.semibold)
        }
        .font(.callout)
        .lineLimit(1)
    }
}

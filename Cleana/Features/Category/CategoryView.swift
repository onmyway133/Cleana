import SFSafeSymbols
import SwiftUI

/// One category: a glass card per target, each listing the items it found.
struct CategoryView: View {
    let category: CleanCategory
    @Environment(CleanStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if !store.hasResults && !store.phase.isBusy {
                    emptyState
                }
                ForEach(Catalog.targets(in: category)) { target in
                    TargetCard(target: target, result: store.result(for: target))
                }
                if category == .javascript {
                    projectsHint
                }
            }
            .padding(24)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(category.title)
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemSymbol: category.symbol)
                .bordered(color: category.color, size: 48)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(category.title).font(.title2.weight(.bold))
                Text(category.subtitle).foregroundStyle(.secondary)
            }
            Spacer()
            if store.hasResults {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(store.selectedSize(category).byteText)
                        .font(.title2.weight(.semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text("selected of \(store.totalSize(category).byteText)")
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
                .bordered(color: .accentColor, size: 28)
            Text("Run a scan to see what can be cleaned.")
                .foregroundStyle(.secondary)
            Spacer()
            Button("Scan", systemSymbol: .magnifyingglass) { store.scan() }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
        }
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
    }

    private var projectsHint: some View {
        let roots = Settings.shared.projectRoots
        let text = roots.isEmpty
            ? "No project folders found. Add them in Settings to find node_modules."
            : "Searching " + roots.map { $0.lastPathComponent }.joined(separator: ", ") + ". Change folders in Settings."
        return Label(text, systemSymbol: .folder)
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
    }
}

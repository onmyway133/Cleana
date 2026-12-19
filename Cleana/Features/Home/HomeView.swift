import SFSafeSymbols
import SwiftUI

/// Smart Scan: the orb, one primary action, and a summary card per category.
struct HomeView: View {
    @Binding var route: Route?
    let requestClean: () -> Void
    @Environment(CleanStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                OrbView(mode: orbMode, progress: store.phase.isBusy ? store.progress : nil)
                    .padding(.top, 36)
                headline
                actions
                if store.hasResults {
                    summary
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(24)
            .animation(.smooth(duration: 0.5), value: store.hasResults)
            .animation(.smooth, value: store.phase)
        }
        .navigationTitle("Smart Scan")
    }

    private var orbMode: OrbView.Mode {
        switch store.phase {
        case .idle, .scanned: .idle
        case .scanning: .scanning
        case .cleaning: .cleaning
        case .finished: .done
        }
    }

    // MARK: - Headline

    private var headline: some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.largeTitle.weight(.bold))
                .contentTransition(.numericText())
            Text(subtitle)
                .font(.title3)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 520)
    }

    private var title: String {
        switch store.phase {
        case .idle: "Clear out developer junk"
        case .scanning: store.scanScope.map { "Scanning \(scopeTitle($0))…" } ?? "Scanning…"
        case .scanned: store.totalSize > 0 ? "\(store.selectedSize.byteText) ready to clean" : "Your Mac is spotless"
        case .cleaning: "Cleaning…"
        case let .finished(freed, _): "\(freed.byteText) cleaned"
        }
    }

    private var subtitle: String {
        switch store.phase {
        case .idle: "Xcode, node_modules, package caches and AI tool leftovers"
        case .scanning, .cleaning: store.statusText.isEmpty ? " " : store.statusText
        case .scanned: "Found \(store.totalSize.byteText) in total. Review each category before cleaning."
        case let .finished(_, failures):
            failures.isEmpty ? (Settings.shared.deletesPermanently ? "Space is free again." : "Moved to the Trash. Empty it to free the space.")
                : "\(failures.count) items couldn't be removed."
        }
    }

    /// A group's name when the scan covers its tools, else the tools' names.
    private func scopeTitle(_ categories: [CleanCategory]) -> String {
        if let group = CleanCategory.Group.allCases.first(where: { $0.categories == categories }) { return group.title }
        return categories.map(\.title).formatted(.list(type: .and))
    }

    // MARK: - Actions

    private var actions: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                switch store.phase {
                case .idle:
                    Button("Scan", systemSymbol: .magnifyingglass) { store.scan() }
                        .buttonStyle(.glassProminent)
                case .scanning, .cleaning:
                    Button("Stop", systemSymbol: .stopFill) { store.cancel() }
                        .buttonStyle(.glass)
                case .scanned:
                    Button("Clean \(store.selectedSize.byteText)", systemSymbol: .trashFill, action: requestClean)
                        .buttonStyle(.glassProminent)
                        .disabled(store.selectedItems.isEmpty)
                    Button("Scan Again", systemSymbol: .arrowClockwise) { store.scan() }
                        .buttonStyle(.glass)
                case .finished:
                    Button("Done", systemSymbol: .checkmark) { store.dismissFinished() }
                        .buttonStyle(.glassProminent)
                    Button("Scan Again", systemSymbol: .arrowClockwise) { store.scan() }
                        .buttonStyle(.glass)
                }
            }
            .controlSize(.extraLarge)
            .buttonBorderShape(.capsule)
        }
    }

    // MARK: - Summary

    private var summary: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14)], spacing: 14) {
            ForEach(store.visibleCategories) { category in
                CategoryCard(
                    category: category,
                    totalSize: store.totalSize(category),
                    selectedSize: store.selectedSize(category),
                    itemCount: store.items(in: category).count
                ) {
                    route = .category(category)
                }
            }
        }
        .frame(maxWidth: 820)
    }
}

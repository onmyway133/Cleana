import SFSafeSymbols
import SwiftUI

/// One category: a glass card per target, each listing the items it found.
struct CategoryView: View {
    let category: CleanCategory
    @Binding var route: Route?
    @Environment(CleanStore.self) private var store
    @State private var showsFailures = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                GroupBreadcrumbs(category: category, route: $route)
                header
                cleanBanner
                    .transition(.move(edge: .top).combined(with: .opacity))
                if !store.isScanned(category) && !store.isScanning(category) {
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
            .animation(.smooth, value: store.phase)
        }
        .navigationTitle(category.title)
        .sheet(isPresented: $showsFailures) {
            if case let .finished(_, failures) = store.phase {
                CleanFailuresSheet(failures: failures)
            }
        }
    }

    /// Progress while cleaning, then the result until Done.
    @ViewBuilder
    private var cleanBanner: some View {
        if store.phase == .cleaning, let cleaning = store.cleaning {
            ProgressBanner(
                title: cleaning.wasStopped ? "Stopping…" : "Cleaning \(min(cleaning.done + 1, cleaning.total)) of \(cleaning.total)",
                detail: cleaning.current.map { [$0.name, $0.detail].compactMap { $0 }.joined(separator: " · ") } ?? "",
                fraction: cleaning.fraction,
                sizeText: "\(cleaning.freed.byteText) of \(cleaning.totalSize.byteText)",
                stop: cleaning.wasStopped ? nil : { store.cancel() }
            )
        } else if case let .finished(freed, failures) = store.phase {
            ResultBanner(
                title: store.cleaning?.wasStopped == true ? "Stopped · \(freed.byteText) cleaned" : "\(freed.byteText) cleaned",
                detail: resultDetail(failures: failures),
                failureCount: failures.count,
                showFailures: { showsFailures = true },
                done: { store.dismissFinished() }
            )
        }
    }

    private func resultDetail(failures: [String]) -> String {
        if !failures.isEmpty { return "\(failures.count) items couldn't be removed." }
        return Settings.shared.deletesPermanently ? "Space is free again." : "Moved to the Trash. Empty it to free the space."
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemSymbol: category.symbol)
                .tile(color: category.color, size: 48)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(category.title).font(.title2.weight(.bold))
                Text(category.subtitle).foregroundStyle(.secondary)
            }
            Spacer()
            if store.isScanned(category) {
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
                .tile(color: .accentColor, size: 28)
            Text("Scan \(category.title) to see what can be cleaned.")
                .foregroundStyle(.secondary)
            Spacer()
            Button("Scan", systemSymbol: .magnifyingglass) { store.scan(category) }
                .disabled(store.phase.isBusy)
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

/// The items a clean couldn't remove, each with its error.
private struct CleanFailuresSheet: View {
    let failures: [String]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Items Not Removed").font(.title2.weight(.bold))
                Text("These are still on disk.").foregroundStyle(.secondary)
            }
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(failures, id: \.self) { failure in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemSymbol: .exclamationmarkTriangleFill)
                                .foregroundStyle(.orange)
                                .accessibilityHidden(true)
                            Text(failure)
                                .font(.callout)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(10)
                        .background(.quaternary.opacity(0.3), in: .rect(cornerRadius: 12))
                    }
                }
            }
            .frame(minHeight: 120, maxHeight: 360)
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.capsule)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 520)
    }
}

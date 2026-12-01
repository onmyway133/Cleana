import SFSafeSymbols
import SwiftUI

/// A Review page, like App Caches: a header with Scan, the items to tick, and Move to Trash.
/// Nothing starts selected, since these are the user's own things to look over.
struct ReviewPage: View {
    let title: String
    let subtitle: String
    let symbol: SFSymbol
    let color: Color
    let emptyText: String
    let store: ReviewStore
    @State private var confirmsTrash = false
    @State private var showsFailures = false
    @ObservedObject private var settings: Settings = .shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                banner
                    .transition(.move(edge: .top).combined(with: .opacity))
                content
            }
            .padding(24)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
            .animation(.smooth, value: store.isScanning)
        }
        .navigationTitle(title)
        .onAppear { store.scanIfNeeded() }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if store.cleaning != nil {
                    Button { store.stop() } label: { Label("Stop", systemSymbol: .stopFill) }
                        .help("Stop after the current item")
                } else {
                    Button { store.scan() } label: { Label("Scan", systemSymbol: .arrowClockwise) }
                        .disabled(store.isBusy)
                        .help("Scan \(title) again")
                    Button(action: requestTrash) { Label("Move to Trash", systemSymbol: .trash) }
                        .disabled(store.selection.isEmpty || store.isBusy)
                        .help("Move selected to the Trash")
                }
            }
        }
        .confirmationDialog("Move \(store.selection.count) items, \(store.selectedSize.byteText), to the Trash?", isPresented: $confirmsTrash) {
            Button("Move to Trash", role: .destructive) { store.clean() }
        } message: {
            Text("You can put them back from the Trash. Space is freed when the Trash is emptied.")
        }
        .sheet(isPresented: $showsFailures) {
            if let outcome = store.outcome {
                FailureList(failures: outcome.failures)
            }
        }
    }

    private func requestTrash() {
        guard !store.selection.isEmpty, !store.isBusy else { return }
        if settings.confirmsBeforeCleaning { confirmsTrash = true } else { store.clean() }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemSymbol: symbol)
                .tile(color: color, size: 48)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title2.weight(.bold))
                Text(subtitle).foregroundStyle(.secondary)
            }
            Spacer()
            if store.hasScanned {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(store.selectedSize.byteText)
                        .font(.title2.weight(.semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text("selected of \(store.totalSize.byteText)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.bottom, 4)
    }

    @ViewBuilder
    private var banner: some View {
        if let cleaning = store.cleaning {
            ProgressBanner(
                title: cleaning.wasStopped ? "Stopping…" : "Moving \(min(cleaning.done + 1, cleaning.total)) of \(cleaning.total) to the Trash",
                detail: cleaning.current?.name ?? "",
                fraction: cleaning.fraction,
                sizeText: "\(cleaning.freed.byteText) of \(cleaning.totalSize.byteText)",
                stop: cleaning.wasStopped ? nil : { store.stop() }
            )
        } else if let outcome = store.outcome {
            ResultBanner(
                title: outcome.wasStopped ? "Stopped · \(outcome.freed.byteText) moved" : "\(outcome.freed.byteText) moved to the Trash",
                detail: outcome.failures.isEmpty ? "Empty the Trash to free the space." : "\(outcome.failures.count) items were skipped or couldn't be moved.",
                failureCount: outcome.failures.count,
                showFailures: { showsFailures = true },
                done: { store.dismissOutcome() }
            )
        }
    }

    @ViewBuilder
    private var content: some View {
        if store.isScanning && store.items.isEmpty {
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text("Scanning…").foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 40)
        } else if store.hasScanned, let unavailable = store.unavailable {
            HStack(spacing: 12) {
                Image(systemSymbol: .exclamationmarkTriangleFill)
                    .tile(color: .orange, size: 28)
                    .accessibilityHidden(true)
                Text(unavailable).foregroundStyle(.secondary)
                Spacer()
            }
            .padding(14)
            .glassEffect(.regular, in: .rect(cornerRadius: 18))
        } else if store.hasScanned && store.items.isEmpty {
            HStack(spacing: 12) {
                Image(systemSymbol: .checkmark)
                    .tile(color: .green, size: 28)
                    .accessibilityHidden(true)
                Text(emptyText).foregroundStyle(.secondary)
                Spacer()
            }
            .padding(14)
            .glassEffect(.regular, in: .rect(cornerRadius: 18))
        } else if !store.items.isEmpty {
            list
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Toggle(isOn: Binding(get: { store.selectionState == true }, set: { store.setAllSelected($0) })) {
                    Text(store.items.count == 1 ? "1 item" : "\(store.items.count) items")
                        .font(.headline)
                }
                .toggleStyle(.checkbox)
                .disabled(store.isBusy)
                Spacer()
                if store.isScanning {
                    ProgressView().controlSize(.small)
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 4)
            LazyVStack(spacing: 2) {
                ForEach(store.items) { item in
                    ItemRow(
                        item: item,
                        isSelected: store.isSelected(item),
                        isRemoving: store.cleaning?.current == item,
                        iconURL: store.icons[item.url],
                        badge: store.badges[item.url],
                        blockedReason: store.blocked[item.url]
                    ) { store.toggle(item) }
                    .disabled(store.cleaning != nil)
                }
            }
        }
        .padding(10)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
    }
}

/// The items a Trash run skipped or couldn't move, each with its reason.
private struct FailureList: View {
    let failures: [String]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Items Not Moved").font(.title2.weight(.bold))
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

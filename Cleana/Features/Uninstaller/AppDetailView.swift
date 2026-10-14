import AppKit
import SFSafeSymbols
import SwiftUI

struct AppDetailView: View {
    @Bindable var store: UninstallStore
    @State private var confirmsUninstall = false

    var body: some View {
        if let outcome = store.lastOutcome {
            OutcomeView(outcome: outcome) { store.dismissOutcome() }
        } else if let app = store.selectedApp {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header(app)
                    if store.leftovers.contains(where: \.needsFullDiskAccess) {
                        accessBanner
                    }
                    if store.isLoadingLeftovers {
                        ProgressView().frame(maxWidth: .infinity).padding(40)
                    }
                    ForEach(Leftover.Kind.allCases, id: \.self) { kind in
                        let items = store.leftovers(of: kind)
                        if !items.isEmpty {
                            LeftoverSection(kind: kind, items: items, store: store)
                        }
                    }
                }
                .padding(24)
                .frame(maxWidth: 820)
                .frame(maxWidth: .infinity)
            }
            .confirmationDialog("Uninstall \(app.name)?", isPresented: $confirmsUninstall) {
                Button("Uninstall", role: .destructive) { store.uninstall() }
            } message: {
                Text("Moves \(store.selectedLeftovers.count) items, \(store.selectedSize.byteText), to the Trash. \(app.name) quits first if it's open.")
            }
        } else {
            ContentUnavailableView("Select an App", systemImage: "xmark.bin", description: Text("Cleana finds the app's caches, preferences, containers and other files it left behind."))
        }
    }

    private func header(_ app: InstalledApp) -> some View {
        HStack(spacing: 16) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path(percentEncoded: false)))
                .resizable()
                .frame(width: 64, height: 64)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(app.name).font(.title2.weight(.bold))
                Text([app.bundleID, app.version.map { "Version \($0)" }].compactMap { $0 }.joined(separator: " · "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            Spacer()
            Button {
                confirmsUninstall = true
            } label: {
                if store.isUninstalling {
                    ProgressView().controlSize(.small)
                } else {
                    Label("Uninstall \(store.selectedSize.byteText)", systemSymbol: .xmarkBinFill)
                }
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .tint(.red)
            .disabled(store.selectedLeftovers.isEmpty || store.isUninstalling || store.isLoadingLeftovers)
        }
    }

    private var accessBanner: some View {
        HStack(spacing: 12) {
            Image(systemSymbol: .lockShieldFill)
                .bordered(color: .orange, size: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Grant Full Disk Access to include app data").font(.headline)
                Text("Some app data is protected by macOS. Its size is unknown and removing it may fail without access.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Open Settings") { FullDiskAccess.openSettings() }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
        }
        .padding(14)
        .glassEffect(.regular.tint(.orange.opacity(0.12)), in: .rect(cornerRadius: 18))
    }
}

/// Result after an uninstall.
private struct OutcomeView: View {
    let outcome: UninstallStore.Outcome
    let done: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            OrbView(mode: .done, size: 160)
            Text("\(outcome.appName) uninstalled").font(.title.weight(.bold))
            Text(outcome.failures.isEmpty ? "\(outcome.freed.byteText) moved to the Trash." : "\(outcome.freed.byteText) moved to the Trash. \(outcome.failures.count) items couldn't be removed.")
                .foregroundStyle(.secondary)
            if !outcome.failures.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(outcome.failures.prefix(6), id: \.self) { Text($0).font(.caption).foregroundStyle(.secondary) }
                }
                .padding(12)
                .glassEffect(.regular, in: .rect(cornerRadius: 14))
            }
            Button("Done", systemSymbol: .checkmark, action: done)
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

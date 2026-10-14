import AppKit
import SFSafeSymbols
import SwiftUI

struct AppDetailView: View {
    @Bindable var store: UninstallStore
    @State private var confirmsUninstall = false

    var body: some View {
        if let outcome = store.lastOutcome {
            OutcomeView(outcome: outcome, hasFullDiskAccess: store.hasFullDiskAccess) { store.dismissOutcome() }
        } else if let app = store.selectedApp {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header(app)
                    if store.isUninstalling {
                        uninstallBanner(app)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    } else if store.leftovers.contains(where: \.needsFullDiskAccess) {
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
                .animation(.smooth, value: store.isUninstalling)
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
                Label(store.isUninstalling ? "Uninstalling…" : "Uninstall \(store.selectedSize.byteText)", systemSymbol: .xmarkBinFill)
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .tint(.red)
            .disabled(store.selectedLeftovers.isEmpty || store.isUninstalling || store.isLoadingLeftovers)
        }
    }

    private func uninstallBanner(_ app: InstalledApp) -> some View {
        let canStop = !store.isStopping && store.stage.map { if case .waitingForAdmin = $0 { false } else { true } } ?? true
        return ProgressBanner(
            title: bannerTitle(app),
            detail: bannerDetail,
            fraction: bannerFraction,
            sizeText: store.freedSoFar > 0 ? "\(store.freedSoFar.byteText) moved" : nil,
            stop: canStop ? { store.stopUninstall() } : nil
        )
    }

    private func bannerTitle(_ app: InstalledApp) -> String {
        if store.isStopping { return "Stopping…" }
        switch store.stage {
        case .quitting, nil: return "Quitting \(app.name)…"
        case let .trashing(done, total, _): return "Moving \(done + 1) of \(total) to the Trash"
        case let .waitingForAdmin(count): return "Waiting for administrator password"
            + (count == 1 ? "" : " to move \(count) items")
        }
    }

    private var bannerDetail: String {
        switch store.stage {
        case .quitting, nil: "Cleana waits a few seconds for it to close."
        case let .trashing(_, _, current): current.url.path(percentEncoded: false).abbreviatingHome(FileManager.default.homeDirectoryForCurrentUser)
        case .waitingForAdmin: "Some items are owned by the system."
        }
    }

    private var bannerFraction: Double? {
        if case let .trashing(done, total, _) = store.stage, total > 0 { return Double(done) / Double(total) }
        return nil
    }

    private var accessBanner: some View {
        HStack(spacing: 12) {
            Image(systemSymbol: .lockShieldFill)
                .tile(color: .orange, size: 30)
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
    let hasFullDiskAccess: Bool
    let done: () -> Void
    @State private var showsFailures = false

    var body: some View {
        VStack(spacing: 18) {
            OrbView(mode: .done, size: 160)
            Text(outcome.wasStopped ? "Uninstall of \(outcome.appName) stopped" : "\(outcome.appName) uninstalled").font(.title.weight(.bold))
            Text("\(outcome.freed.byteText) moved to the Trash.")
                .foregroundStyle(.secondary)
            if !outcome.failures.isEmpty {
                failureSummary
            }
            Button("Done", systemSymbol: .checkmark, action: done)
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showsFailures) {
            FailuresSheet(failures: outcome.failures, hasFullDiskAccess: hasFullDiskAccess)
        }
    }

    private var failureSummary: some View {
        HStack(spacing: 10) {
            Image(systemSymbol: .exclamationmarkTriangleFill)
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            Text("^[\(outcome.failures.count) item](inflect: true) couldn't be removed")
            Button("Show Details") { showsFailures = true }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
        }
        .padding(.leading, 14)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .glassEffect(.regular.tint(.orange.opacity(0.12)), in: .capsule)
    }
}

/// The items an uninstall left on disk, each with its reason.
private struct FailuresSheet: View {
    let failures: [AppUninstaller.Failure]
    let hasFullDiskAccess: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Items Not Removed").font(.title2.weight(.bold))
                Text("These are still on disk. You can remove them in Finder.")
                    .foregroundStyle(.secondary)
            }
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(failures) { FailureRow(failure: $0) }
                }
            }
            .frame(minHeight: 120, maxHeight: 360)
            if !hasFullDiskAccess {
                accessHint
            }
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.capsule)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 560)
    }

    private var accessHint: some View {
        HStack(spacing: 12) {
            Image(systemSymbol: .lockShieldFill)
                .tile(color: .orange, size: 28)
                .accessibilityHidden(true)
            Text("Protected app data usually needs Full Disk Access to remove.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Button("Open Settings") { FullDiskAccess.openSettings() }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
        }
        .padding(12)
        .glassEffect(.regular.tint(.orange.opacity(0.12)), in: .rect(cornerRadius: 16))
    }
}

private struct FailureRow: View {
    let failure: AppUninstaller.Failure
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: failure.url.path(percentEncoded: false)))
                .resizable()
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(failure.url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                Text(failure.url.deletingLastPathComponent().path(percentEncoded: false).abbreviatingHome(FileManager.default.homeDirectoryForCurrentUser))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(failure.reason)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .lineLimit(2)
                    .textSelection(.enabled)
            }
            Spacer(minLength: 8)
            Button("Show in Finder", systemSymbol: .folder) {
                NSWorkspace.shared.activateFileViewerSelecting([failure.url])
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .help("Show in Finder")
        }
        .padding(10)
        .background(isHovered ? AnyShapeStyle(.quaternary.opacity(0.6)) : AnyShapeStyle(.quaternary.opacity(0.3)), in: .rect(cornerRadius: 12))
        .onHover { isHovered = $0 }
    }
}

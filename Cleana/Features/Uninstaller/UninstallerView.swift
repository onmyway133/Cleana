import AppKit
import SFSafeSymbols
import SwiftUI

/// Apps on the left, the selected app and everything it left behind on the right.
struct UninstallerView: View {
    @State private var store = UninstallStore.shared

    var body: some View {
        HStack(spacing: 0) {
            appList
                .frame(width: 300)
            Divider()
            AppDetailView(store: store)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationTitle("Uninstaller")
        .onAppear { store.loadApps() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.refreshAccess()
        }
    }

    private var appList: some View {
        VStack(spacing: 0) {
            searchField
                .padding(12)
            List(store.filteredApps, selection: $store.selectedAppID) { app in
                AppRow(app: app, size: store.appSizes[app.url])
                    .tag(app.id)
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            // Switching apps mid-uninstall would show its progress on the wrong app.
            .disabled(store.isUninstalling)
            .overlay {
                if store.isLoadingApps { ProgressView() }
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemSymbol: .magnifyingglass).foregroundStyle(.secondary)
            TextField("Search apps", text: $store.search)
                .textFieldStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .glassEffect(.regular, in: .capsule)
    }
}

struct AppRow: View {
    let app: InstalledApp
    let size: Int64?

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: Self.icon(for: app.url))
                .resizable()
                .frame(width: 32, height: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(app.name).lineLimit(1)
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            if app.isAppStore {
                Image(systemSymbol: .bagFill)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .help("From the App Store")
            }
        }
        .padding(.vertical, 3)
    }

    /// Rows redraw every time an app's size comes in, so keep each icon instead of asking NSWorkspace again.
    private static let icons = NSCache<NSURL, NSImage>()

    private static func icon(for url: URL) -> NSImage {
        if let cached = icons.object(forKey: url as NSURL) { return cached }
        let icon = NSWorkspace.shared.icon(forFile: url.path(percentEncoded: false))
        icons.setObject(icon, forKey: url as NSURL)
        return icon
    }

    private var subtitle: String {
        [app.version.map { "Version \($0)" }, size.map(\.byteText)].compactMap { $0 }.joined(separator: " · ")
    }
}

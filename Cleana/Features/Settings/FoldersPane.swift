import AppKit
import SFSafeSymbols
import SwiftUI

/// Where Cleana looks for node_modules and build caches.
struct FoldersPane: View {
    @ObservedObject private var settings: Settings = .shared

    var body: some View {
        Form {
            Section {
                ForEach(settings.projectRoots, id: \.self) { url in
                    FolderRow(url: url) { remove(url) }
                }
                if settings.projectRoots.isEmpty {
                    Text("No folders yet").foregroundStyle(.secondary)
                }
            } header: {
                Text("Project folders")
            } footer: {
                Text("Cleana searches these folders for node_modules, .next and .turbo. Hidden folders and build output are skipped.")
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack {
                    Button("Add Folder…", systemSymbol: .plus, action: add)
                        .buttonStyle(.glassProminent)
                    Button("Reset to Defaults", systemSymbol: .arrowCounterclockwise) {
                        settings.projectRootsText = ""
                    }
                    .buttonStyle(.glass)
                }
                .buttonBorderShape(.capsule)
            }
        }
    }

    private func add() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.prompt = "Add"
        guard panel.runModal() == .OK else { return }
        let existing = settings.projectRoots
        settings.projectRoots = existing + panel.urls.filter { !existing.contains($0) }
    }

    private func remove(_ url: URL) {
        settings.projectRoots = settings.projectRoots.filter { $0 != url }
    }
}

private struct FolderRow: View {
    let url: URL
    let remove: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path(percentEncoded: false)))
                .resizable()
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(url.lastPathComponent)
                Text(url.path(percentEncoded: false).abbreviatingHome(FileManager.default.homeDirectoryForCurrentUser))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            Button(action: remove) { Image(systemSymbol: .minus) }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.small)
                .opacity(isHovered ? 1 : 0.4)
                .help("Remove")
        }
        .onHover { isHovered = $0 }
    }
}

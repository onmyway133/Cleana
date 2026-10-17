import SFSafeSymbols
import SwiftUI

struct SidebarView: View {
    @Binding var route: Route?
    @Environment(CleanStore.self) private var store
    @State private var storage = StorageStore.shared
    @State private var spaceMap = SpaceMapStore.shared

    var body: some View {
        List(selection: $route) {
            SidebarRow(title: "Smart Scan", subtitle: scanSubtitle, symbol: .sparkles, color: .accentColor, size: nil)
                .tag(Route.scan)
            SidebarRow(title: "Uninstaller", subtitle: nil, symbol: .xmarkBinFill, color: .red, size: nil)
                .tag(Route.uninstaller)
            SidebarRow(title: "Storage", subtitle: storageSubtitle, symbol: .internaldriveFill, color: .blue, size: nil)
                .tag(Route.storage)
            SidebarRow(title: "Space Map", subtitle: spaceMapSubtitle, symbol: .squareGrid3x3Fill, color: .green, size: nil)
                .tag(Route.spaceMap)

            ForEach(CleanCategory.Group.allCases) { group in
                let categories = store.visibleCategories(in: group)
                if !categories.isEmpty {
                    Section(group.title) {
                        ForEach(categories) { category in
                            SidebarRow(
                                title: category.title,
                                subtitle: nil,
                                symbol: category.symbol,
                                color: category.color,
                                size: store.isScanned(category) ? store.selectedSize(category) : nil
                            )
                            .tag(Route.category(category))
                        }
                    }
                }
            }

            Section("Settings") {
                ForEach(SettingsPane.allCases) { pane in
                    SidebarRow(title: pane.title, subtitle: nil, symbol: pane.symbol, color: pane.color, size: nil)
                        .tag(Route.settings(pane))
                }
            }
        }
        .listStyle(.sidebar)
        .animation(.smooth, value: store.visibleCategories)
    }

    private var storageSubtitle: String? {
        storage.startup.map { "\($0.available.byteText) available" }
    }

    private var spaceMapSubtitle: String? {
        if spaceMap.phase == .scanning { return "Mapping…" }
        return spaceMap.root.map { "\($0.size.byteText) in Home" }
    }

    private var scanSubtitle: String? {
        guard store.hasResults else { return nil }
        return "\(store.selectedSize.byteText) selected"
    }
}

struct SidebarRow: View {
    let title: String
    let subtitle: String?
    let symbol: SFSymbol
    let color: Color
    let size: Int64?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemSymbol: symbol)
                .tile(color: color, size: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).lineLimit(1)
                if let subtitle {
                    Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if let size, size > 0 {
                Text(size.byteText)
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 3)
    }
}

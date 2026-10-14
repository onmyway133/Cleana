import SFSafeSymbols
import SwiftUI

struct SettingsView: View {
    @State private var pane: Pane = .general

    var body: some View {
        NavigationSplitView {
            List(Pane.allCases, selection: $pane) { pane in
                Label {
                    Text(pane.title)
                } icon: {
                    Image(systemSymbol: pane.symbol)
                        .bordered(color: pane.color, size: 20)
                        .accessibilityHidden(true)
                }
                .tag(pane)
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 180)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            detail
                .formStyleGrouped()
                .navigationTitle(pane.title)
        }
        .frame(width: 680, height: 460)
    }

    @ViewBuilder
    private var detail: some View {
        switch pane {
        case .general: GeneralPane()
        case .folders: FoldersPane()
        case .shortcuts: ShortcutsPane()
        case .about: AboutPane()
        }
    }
}

extension SettingsView {
    enum Pane: String, CaseIterable, Identifiable {
        case general, folders, shortcuts, about
        var id: Self { self }

        var title: String {
            switch self {
            case .general: "General"
            case .folders: "Folders"
            case .shortcuts: "Shortcuts"
            case .about: "About"
            }
        }

        var symbol: SFSymbol {
            switch self {
            case .general: .gearshapeFill
            case .folders: .folderFill
            case .shortcuts: .keyboardFill
            case .about: .infoCircleFill
            }
        }

        var color: Color {
            switch self {
            case .general: .gray
            case .folders: .blue
            case .shortcuts: .orange
            case .about: .pink
            }
        }
    }
}

extension View {
    func formStyleGrouped() -> some View {
        scrollContentBackground(.hidden).formStyle(.grouped)
    }
}

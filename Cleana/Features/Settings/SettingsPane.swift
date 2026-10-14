import SFSafeSymbols
import SwiftUI

/// Settings sections shown in the main window's sidebar.
enum SettingsPane: String, CaseIterable, Identifiable {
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

/// Detail view for a settings pane.
struct SettingsDetailView: View {
    let pane: SettingsPane

    var body: some View {
        content
            .formStyleGrouped()
            .navigationTitle(pane.title)
    }

    @ViewBuilder
    private var content: some View {
        switch pane {
        case .general: GeneralPane()
        case .folders: FoldersPane()
        case .shortcuts: ShortcutsPane()
        case .about: AboutPane()
        }
    }
}

extension View {
    func formStyleGrouped() -> some View {
        scrollContentBackground(.hidden).formStyle(.grouped)
    }
}

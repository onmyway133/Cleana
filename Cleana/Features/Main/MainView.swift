import AppKit
import SFSafeSymbols
import SwiftUI

struct MainView: View {
    @Environment(CleanStore.self) private var store
    @State private var route: Route? = .scan
    @State private var confirmsClean = false
    @ObservedObject private var settings: Settings = .shared
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        NavigationSplitView {
            SidebarView(route: $route)
                .navigationSplitViewColumnWidth(min: 210, ideal: 230)
        } detail: {
            detail
        }
        .toolbar { toolbarContent }
        .confirmationDialog(confirmTitle, isPresented: $confirmsClean) {
            Button(settings.deletesPermanently ? "Delete" : "Move to Trash", role: .destructive) { store.clean() }
        } message: {
            Text(settings.deletesPermanently ? "This can't be undone." : "You can put things back from the Trash. Space is freed when the Trash is emptied.")
        }
        .onAppear {
            WindowOpener.shared.openWindow = openWindow
            if !settings.hasCompletedOnboarding { openWindow(id: WindowOpener.onboardingID) }
            #if DEBUG
            if let pane = UserDefaults.standard.string(forKey: "debug.settings").flatMap(SettingsPane.init) { route = .settings(pane) }
            if UserDefaults.standard.string(forKey: "debug.uninstall") != nil { route = .uninstaller }
            if UserDefaults.standard.string(forKey: "debug.storage") != nil { route = .storage }
            if UserDefaults.standard.string(forKey: "debug.spaceMap") != nil { route = .spaceMap }
            if UserDefaults.standard.string(forKey: "debug.appCaches") != nil { route = .appCaches }
            if UserDefaults.standard.string(forKey: "debug.largeFiles") != nil { route = .largeFiles }
            if UserDefaults.standard.string(forKey: "debug.worktrees") != nil { route = .worktrees }
            #endif
        }
        // Cleaning frees space and the app may have been away while disks changed.
        .onChange(of: store.phase) { StorageStore.shared.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            StorageStore.shared.refresh()
        }
        .focusedSceneValue(\.mainActions, MainActions(route: $route, requestClean: requestClean))
    }

    @ViewBuilder
    private var detail: some View {
        switch route ?? .scan {
        case .scan: HomeView(route: $route, requestClean: requestClean)
        case .uninstaller: UninstallerView()
        case .storage: StorageView(route: $route)
        case .spaceMap: SpaceMapView()
        case let .group(group): GroupView(group: group, route: $route)
        case let .category(category): CategoryView(category: category, route: $route)
        case .appCaches: AppCachesView()
        case .largeFiles: LargeFilesView()
        case .worktrees: WorktreesView()
        case let .settings(pane): SettingsDetailView(pane: pane)
        }
    }

    private var scanHelp: String {
        switch route {
        case let .category(category): "Scan \(category.title) again (⌘R)"
        case let .group(group): "Scan \(group.title) (⌘R)"
        default: "Scan (⌘R)"
        }
    }

    private var confirmTitle: String {
        "Clean \(store.selectedItems.count) items, \(store.selectedSize.byteText)?"
    }

    /// Asks first unless the user turned confirmation off.
    func requestClean() {
        guard !store.selectedItems.isEmpty, !store.phase.isBusy else { return }
        if settings.confirmsBeforeCleaning { confirmsClean = true } else { store.clean() }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            if case .uninstaller = route { } else if route?.isReview == true { } else if case .storage = route { } else if case .spaceMap = route { } else if case .settings = route { } else if store.phase.isBusy {
                Button { store.cancel() } label: { Label("Stop", systemSymbol: .stopFill) }
                    .help("Stop (⌘.)")
            } else {
                Button { store.scan(route?.scanScope) } label: { Label("Scan", systemSymbol: .arrowClockwise) }
                    .help(scanHelp)
                Button(action: requestClean) { Label("Clean", systemSymbol: .trash) }
                    .disabled(store.selectedItems.isEmpty)
                    .help("Clean selected (⌘⌫)")
            }
        }
    }
}

/// Actions the menu bar commands reach through the focused window.
struct MainActions {
    var route: Binding<Route?>
    var requestClean: () -> Void
}

extension FocusedValues {
    @Entry var mainActions: MainActions?
}

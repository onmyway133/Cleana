import AppKit
import SwiftUI

struct AboutPane: View {
    var body: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 72, height: 72)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Cleana").font(.title2.weight(.bold))
                        Text("Version \(Bundle.main.appVersion)").foregroundStyle(.secondary)
                        Text("Clears developer junk: build output, caches, simulators and old AI tool sessions.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6)
            }
            Section("Safety") {
                Label("Items go to the Trash unless you turn on Delete immediately.", systemSymbol: .trash)
                Label("Settings, credentials, memory and source code are never touched.", systemSymbol: .lockFill)
            }
        }
    }
}

import KeyboardShortcuts
import SwiftUI

struct ShortcutsPane: View {
    var body: some View {
        Form {
            Section("Global") {
                KeyboardShortcuts.Recorder("Show Cleana", name: .showMainWindow)
            }
            Section("In the app") {
                ShortcutRow(title: "Scan", keys: "⌘R")
                ShortcutRow(title: "Clean selected", keys: "⌘⌫")
                ShortcutRow(title: "Stop", keys: "⌘.")
                ShortcutRow(title: "Smart Scan", keys: "⌘0")
                ShortcutRow(title: "Biggest categories", keys: "⌘1 – ⌘9")
                ShortcutRow(title: "Settings", keys: "⌘,")
            }
        }
    }
}

private struct ShortcutRow: View {
    let title: String
    let keys: String

    var body: some View {
        LabeledContent(title) {
            Text(keys)
                .font(.callout.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(.quaternary, in: .capsule)
        }
    }
}

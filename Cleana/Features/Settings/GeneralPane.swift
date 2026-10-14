import LaunchAtLogin
import SwiftUI

struct GeneralPane: View {
    @ObservedObject private var settings: Settings = .shared

    var body: some View {
        Form {
            #if STANDALONE
            Section {
                PlanRow()
            }
            #endif

            Section("Startup") {
                LaunchAtLogin.Toggle("Launch at login")
                LabeledContent("Welcome tour") {
                    Button("Show Welcome") { WindowOpener.shared.show(id: WindowOpener.onboardingID) }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.capsule)
                }
            }

            Section {
                Toggle("Ask before cleaning", isOn: $settings.confirmsBeforeCleaning)
                Toggle(isOn: $settings.deletesPermanently) {
                    Text("Delete immediately")
                    Text("Skip the Trash. Frees space right away, but items can't be put back.")
                }
            } header: {
                Text("Cleaning")
            }

            #if STANDALONE
            UpdatesSection()
            #endif
        }
    }
}

#if STANDALONE
private struct UpdatesSection: View {
    @State private var checksAutomatically = SparkleService.shared.automaticallyChecksForUpdates.wrappedValue

    var body: some View {
        Section("Updates") {
            Toggle("Check for updates automatically", isOn: $checksAutomatically)
                .onChange(of: checksAutomatically) { _, isOn in
                    SparkleService.shared.automaticallyChecksForUpdates.wrappedValue = isOn
                }
            LabeledContent("Version \(Bundle.main.appVersion)") {
                Button("Check Now") { SparkleService.shared.checkForUpdates() }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
            }
        }
    }
}
#endif

extension Bundle {
    var appVersion: String {
        let version = infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }
}

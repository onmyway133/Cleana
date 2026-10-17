import Foundation

/// Every cleaning target Cleana knows about. Paths are relative to the home folder.
nonisolated enum Catalog {
    static let targets: [CleanTarget] = xcode + javascript + python + rustGo + jvm + languages + ai + tools + system

    /// Every project rule, so one walk over the project folders serves all targets.
    static var projectRules: [ProjectRule] { projectRules(for: targets) }

    /// The project rules `targets` need, so scanning a few targets walks only for those.
    static func projectRules(for targets: [CleanTarget]) -> [ProjectRule] {
        targets.flatMap { target -> [ProjectRule] in
            switch target.source {
            case let .projectArtifacts(rules): rules
            case .xcodeDerivedData: XcodeDerivedData.location.projectRule.map { [$0] } ?? []
            default: []
            }
        }
    }

    static func targets(in category: CleanCategory) -> [CleanTarget] {
        targets.filter { $0.category == category }
    }

    static let xcode: [CleanTarget] = [
        CleanTarget(
            id: "xcode.derivedData", category: .xcode,
            title: "Derived Data", subtitle: "Build products and indexes, rebuilt on next build",
            symbol: .hammerFill,
            source: .xcodeDerivedData,
            inUse: [.xcode]
        ),
        CleanTarget(
            id: "xcode.deviceSupport", category: .xcode,
            title: "Device Support", subtitle: "Symbols copied from devices, keeps the newest",
            symbol: .iphone,
            source: .contents([
                "Library/Developer/Xcode/iOS DeviceSupport",
                "Library/Developer/Xcode/watchOS DeviceSupport",
                "Library/Developer/Xcode/tvOS DeviceSupport",
                "Library/Developer/Xcode/visionOS DeviceSupport",
                "Library/Developer/Xcode/xrOS DeviceSupport",
                "Library/Developer/Xcode/macOS DeviceSupport",
            ]),
            preselect: .allButNewest
        ),
        CleanTarget(
            id: "xcode.simulators", category: .xcode,
            title: "Unavailable Simulators", subtitle: "Simulators the installed Xcode no longer supports",
            symbol: .iphoneGen3,
            source: .simulators(available: false)
        ),
        CleanTarget(
            id: "xcode.unusedSimulators", category: .xcode,
            title: "Unused Simulators", subtitle: "Simulators not booted for 90 days, with their apps and data",
            symbol: .ipadLandscapeAndIphone,
            source: .simulators(available: true),
            preselect: .staleAfter(days: 90)
        ),
        CleanTarget(
            id: "xcode.testDevices", category: .xcode,
            title: "Test Simulator Clones", subtitle: "Copies Xcode made for parallel testing",
            symbol: .iphoneGen3,
            source: .contents(["Library/Developer/XCTestDevices"]),
            inUse: [.xcode]
        ),
        CleanTarget(
            id: "xcode.simulatorCaches", category: .xcode,
            title: "Simulator Caches", subtitle: "Caches rebuilt when a simulator boots",
            symbol: .cpuFill,
            source: .contents(["Library/Developer/CoreSimulator/Caches"]),
            // Each booted simulator runs its own launchd_sim.
            inUse: [.app(name: "a simulator", processes: ["launchd_sim"])]
        ),
        CleanTarget(
            id: "xcode.previews", category: .xcode,
            title: "SwiftUI Previews", subtitle: "Preview simulators, recreated on demand",
            symbol: .eyeFill,
            source: .paths(["Library/Developer/Xcode/UserData/Previews"]),
            inUse: [.xcode]
        ),
        CleanTarget(
            id: "xcode.caches", category: .xcode,
            title: "Xcode Caches", subtitle: "Caches and documentation for older Xcode versions",
            symbol: .clockArrowTriangleheadCounterclockwiseRotate90,
            source: .paths(["Library/Caches/com.apple.dt.Xcode", "Library/Caches/com.apple.dt.xcodebuild", "Library/Developer/Xcode/DocumentationCache"]),
            inUse: [.xcode]
        ),
        CleanTarget(
            id: "xcode.products", category: .xcode,
            title: "Organizer Downloads", subtitle: "Crash, metric and app icon data the Organizer fetches again, review first",
            symbol: .chartBarFill,
            source: .contents(["Library/Developer/Xcode/Products"]),
            // Also holds UserData Xcode keeps per crash, so nothing is selected for you.
            preselect: .none
        ),
        CleanTarget(
            id: "xcode.archives", category: .xcode,
            title: "Archives", subtitle: "Release builds with dSYMs, review before removing",
            symbol: .archiveboxFill,
            source: .grandchildren(["Library/Developer/Xcode/Archives"]),
            preselect: .none
        ),
        CleanTarget(
            id: "xcode.packageCaches", category: .xcode,
            title: "Swift Package Caches", subtitle: "SwiftPM, CocoaPods and Carthage downloads",
            symbol: .swift,
            source: .paths(["Library/Caches/org.swift.swiftpm", "Library/Caches/CocoaPods", "Library/Caches/org.carthage.CarthageKit"])
        ),
        CleanTarget(
            id: "xcode.projectBuilds", category: .xcode,
            title: "Project Build Folders", subtitle: "Swift package .build and CocoaPods Pods in projects",
            symbol: .folderFill,
            source: .projectArtifacts([
                ProjectRule(markers: ["Package.swift"], folders: [".build"]),
                ProjectRule(markers: ["Podfile"], folders: ["Pods"]),
            ]),
            preselect: .staleAfter(days: 30)
        ),
    ]

    static let javascript: [CleanTarget] = [
        CleanTarget(
            id: "js.nodeModules", category: .javascript,
            title: "node_modules", subtitle: "Dependencies of projects untouched for 30 days",
            symbol: .shippingboxFill,
            source: .projectArtifacts([ProjectRule(markers: ["package.json"], folders: ["node_modules"])]),
            preselect: .staleAfter(days: 30)
        ),
        CleanTarget(
            id: "js.buildCaches", category: .javascript,
            title: "Build Caches", subtitle: "Next.js, Nuxt, SvelteKit, Astro, Vite, Turborepo and coverage output",
            symbol: .boltFill,
            source: .projectArtifacts([
                ProjectRule(markers: ["package.json"], folders: [
                    ".next", ".nuxt", ".output", ".svelte-kit", ".astro", ".turbo", ".parcel-cache", ".angular",
                    ".vite", ".nx", ".docusaurus", ".expo", ".metro", "storybook-static", ".nyc_output", "coverage",
                ]),
                ProjectRule(markers: ["turbo.json"], folders: [".turbo"]),
            ]),
            preselect: .staleAfter(days: 30)
        ),
        CleanTarget(
            id: "js.npm", category: .javascript,
            title: "npm Cache", subtitle: "Downloaded packages, npx installs and logs",
            symbol: .archiveboxFill,
            source: .paths([".npm/_cacache", ".npm/_npx", ".npm/_logs"])
        ),
        CleanTarget(
            id: "js.pnpm", category: .javascript,
            title: "pnpm Cache", subtitle: "Package metadata, fetched again when needed",
            symbol: .cubeTransparentFill,
            source: .paths(["Library/Caches/pnpm"])
        ),
        CleanTarget(
            id: "js.pnpmStore", category: .javascript,
            title: "pnpm Store", subtitle: "Store versions from older pnpm releases, keeps the newest",
            symbol: .shippingboxFill,
            source: .contents(["Library/pnpm/store"]),
            preselect: .allButNewest
        ),
        CleanTarget(
            id: "js.yarnBun", category: .javascript,
            title: "Yarn, Bun and Corepack", subtitle: "Global package caches",
            symbol: .cubeTransparentFill,
            source: .paths(["Library/Caches/Yarn", ".yarn/berry/cache", ".bun/install/cache", ".cache/node/corepack"])
        ),
    ]
}

/// Where Xcode keeps Derived Data, from the Locations setting it stores as `IDECustomDerivedDataLocation`.
nonisolated enum XcodeDerivedData {
    /// The default location, relative to home. Always scanned, since builds from before a settings change stay there.
    static let defaultPath = "Library/Developer/Xcode/DerivedData"

    enum Location: Equatable, Sendable {
        case standard
        /// A custom folder holding one subfolder per workspace, like the default location.
        case absolute(URL)
        /// A folder name Xcode creates next to each workspace, like `DerivedData` beside `App.xcodeproj`.
        case relative(String)

        init(preference: String?) {
            let value = (preference ?? "").trimmingCharacters(in: .whitespaces).trimmingSuffix("/")
            if value.isEmpty {
                self = .standard
            } else if value.hasPrefix("/") || value.hasPrefix("~") {
                self = .absolute(URL(filePath: (value as NSString).expandingTildeInPath, directoryHint: .isDirectory))
            } else {
                self = .relative(value)
            }
        }

        /// The rule that finds relative Derived Data folders. Xcode writes an `info.plist` into each one.
        var projectRule: ProjectRule? {
            guard case let .relative(folder) = self else { return nil }
            return ProjectRule(markers: ["*.xcodeproj", "*.xcworkspace"], folders: [folder], requiredInside: ["info.plist"])
        }
    }

    static var location: Location {
        let value = CFPreferencesCopyAppValue("IDECustomDerivedDataLocation" as CFString, "com.apple.dt.Xcode" as CFString)
        return Location(preference: value as? String)
    }

    /// The workspace or project a Derived Data folder was built for, from the `WorkspacePath` Xcode records in it.
    static func workspace(of folder: URL) -> URL? {
        guard let data = try? Data(contentsOf: folder.appending(path: "info.plist")),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let path = plist["WorkspacePath"] as? String, !path.isEmpty else { return nil }
        return URL(filePath: path)
    }
}

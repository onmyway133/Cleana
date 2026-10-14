import Foundation

/// Every cleaning target Cleana knows about. Paths are relative to the home folder.
nonisolated enum Catalog {
    static let targets: [CleanTarget] = xcode + javascript + python + rustGo + jvm + languages + ai + tools + system

    /// Every project rule, so one walk over the project folders serves all targets.
    static var projectRules: [ProjectRule] {
        targets.flatMap { target -> [ProjectRule] in
            if case let .projectArtifacts(rules) = target.source { return rules }
            return []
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
            source: .contents(["Library/Developer/Xcode/DerivedData"])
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
            id: "xcode.simulatorCaches", category: .xcode,
            title: "Simulator Caches", subtitle: "Caches rebuilt when a simulator boots",
            symbol: .cpuFill,
            source: .contents(["Library/Developer/CoreSimulator/Caches"])
        ),
        CleanTarget(
            id: "xcode.previews", category: .xcode,
            title: "SwiftUI Previews", subtitle: "Preview simulators, recreated on demand",
            symbol: .eyeFill,
            source: .paths(["Library/Developer/Xcode/UserData/Previews"])
        ),
        CleanTarget(
            id: "xcode.caches", category: .xcode,
            title: "Xcode Caches", subtitle: "Caches and documentation for older Xcode versions",
            symbol: .clockArrowTriangleheadCounterclockwiseRotate90,
            source: .paths(["Library/Caches/com.apple.dt.Xcode", "Library/Caches/com.apple.dt.xcodebuild", "Library/Developer/Xcode/DocumentationCache"])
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
            title: "npm Cache", subtitle: "Downloaded packages, fetched again when needed",
            symbol: .archiveboxFill,
            source: .paths([".npm/_cacache"])
        ),
        CleanTarget(
            id: "js.yarnBun", category: .javascript,
            title: "Yarn, Bun and Corepack", subtitle: "Global package caches",
            symbol: .cubeTransparentFill,
            source: .paths(["Library/Caches/Yarn", ".yarn/berry/cache", ".bun/install/cache", ".cache/node/corepack"])
        ),
    ]
}

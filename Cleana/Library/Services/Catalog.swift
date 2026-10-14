import Foundation

/// Every cleaning target Cleana knows about. Paths are relative to the home folder.
nonisolated enum Catalog {
    static let targets: [CleanTarget] = xcode + javascript + ai + packages + system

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
            source: .grandchildren("Library/Developer/Xcode/Archives"),
            preselect: .none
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
            title: "Build Caches", subtitle: "Next.js, Nuxt, SvelteKit, Turborepo and Parcel output",
            symbol: .boltFill,
            source: .projectArtifacts([ProjectRule(markers: ["package.json"], folders: [".next", ".turbo", ".nuxt", ".svelte-kit", ".parcel-cache", ".angular"])]),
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
            title: "Yarn and Bun Caches", subtitle: "Global package caches",
            symbol: .cubeTransparentFill,
            source: .paths(["Library/Caches/Yarn", ".yarn/berry/cache", ".bun/install/cache"])
        ),
    ]

    static let ai: [CleanTarget] = [
        CleanTarget(
            id: "ai.claudeSessions", category: .ai,
            title: "Claude Code Sessions", subtitle: "Transcripts older than 30 days, memory is kept",
            symbol: .textBubbleFill,
            source: .grandchildren(".claude/projects", excluding: ["memory"]),
            preselect: .staleAfter(days: 30)
        ),
        CleanTarget(
            id: "ai.claudeScratch", category: .ai,
            title: "Claude Code Scratch", subtitle: "Checkpoints, debug logs, snapshots, paste and image caches",
            symbol: .appleTerminalFill,
            source: .contents([
                ".claude/file-history", ".claude/debug", ".claude/paste-cache", ".claude/shell-snapshots",
                ".claude/session-env", ".claude/todos", ".claude/statsig", ".claude/logs", ".claude/cache",
                ".claude/image-cache",
            ]),
            preselect: .staleAfter(days: 7)
        ),
        CleanTarget(
            id: "ai.editorCaches", category: .ai,
            title: "Editor Caches", subtitle: "VS Code and Cursor caches and logs, settings are kept",
            symbol: .chevronLeftForwardslashChevronRight,
            source: .paths(["Code", "Cursor"].flatMap { app in
                ["Cache", "CachedData", "CachedExtensionVSIXs", "Code Cache", "GPUCache", "logs"]
                    .map { "Library/Application Support/\(app)/\($0)" }
            })
        ),
        CleanTarget(
            id: "ai.huggingFace", category: .ai,
            title: "Hugging Face Models", subtitle: "Downloaded models, large to fetch again",
            symbol: .brain,
            source: .contents([".cache/huggingface/hub"]),
            preselect: .none
        ),
    ]

    static let packages: [CleanTarget] = [
        CleanTarget(
            id: "pkg.homebrew", category: .packages,
            title: "Homebrew Downloads", subtitle: "Bottles and source archives already installed",
            symbol: .mugFill,
            source: .contents(["Library/Caches/Homebrew"])
        ),
        CleanTarget(
            id: "pkg.swift", category: .packages,
            title: "SwiftPM, CocoaPods, Carthage", subtitle: "Shared dependency caches",
            symbol: .swift,
            source: .paths(["Library/Caches/org.swift.swiftpm", "Library/Caches/CocoaPods", "Library/Caches/org.carthage.CarthageKit"])
        ),
        CleanTarget(
            id: "pkg.python", category: .packages,
            title: "pip and uv", subtitle: "Python package caches",
            symbol: .scroll,
            source: .paths(["Library/Caches/pip", ".cache/uv"])
        ),
        CleanTarget(
            id: "pkg.gradle", category: .packages,
            title: "Gradle", subtitle: "Downloaded dependencies and build caches",
            symbol: .gearshape2Fill,
            source: .paths([".gradle/caches"])
        ),
    ]

    static let system: [CleanTarget] = [
        CleanTarget(
            id: "system.logs", category: .system,
            title: "Logs", subtitle: "App logs older than 30 days, crash reports are kept",
            symbol: .textDocumentFill,
            source: .contents(["Library/Logs"], excluding: ["DiagnosticReports"]),
            preselect: .staleAfter(days: 30)
        ),
    ]
}

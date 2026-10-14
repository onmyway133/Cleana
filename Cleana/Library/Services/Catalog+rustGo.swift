import Foundation

nonisolated extension Catalog {
    static let rustGo: [CleanTarget] = [
        CleanTarget(
            id: "rust.target", category: .rustGo,
            title: "Cargo target Folders", subtitle: "Build output of Rust projects",
            symbol: .gearshape2Fill,
            source: .projectArtifacts([ProjectRule(markers: ["Cargo.toml"], folders: ["target", ".xwin-cache"])]),
            preselect: .staleAfter(days: 30)
        ),
        CleanTarget(
            id: "rust.downloads", category: .rustGo,
            title: "Cargo and rustup Downloads", subtitle: "Downloaded crates and toolchain archives, unpacked sources are kept",
            symbol: .archiveboxFill,
            source: .paths([".cargo/registry/cache", ".rustup/downloads"])
        ),
        CleanTarget(
            id: "rust.git", category: .rustGo,
            title: "Cargo Git Checkouts", subtitle: "Git dependencies not used for 90 days",
            symbol: .arrowTriangleBranch,
            source: .contents([".cargo/git/checkouts", ".cargo/git/db"]),
            preselect: .staleAfter(days: 90)
        ),
        CleanTarget(
            id: "go.modules", category: .rustGo,
            title: "Go Module Cache", subtitle: "Read-only module downloads, deleted for good, not moved to the Trash",
            symbol: .shippingboxFill,
            source: .paths(["go/pkg/mod"]),
            preselect: .staleAfter(days: 60),
            removal: .forceDelete
        ),
        CleanTarget(
            id: "go.build", category: .rustGo,
            title: "Go Build Cache", subtitle: "Compiled packages, rebuilt on demand",
            symbol: .hammerFill,
            source: .paths(["Library/Caches/go-build"])
        ),
    ]
}

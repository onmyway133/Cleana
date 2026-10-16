import Foundation

nonisolated extension Catalog {
    static let tools: [CleanTarget] = [
        CleanTarget(
            id: "tools.homebrew", category: .homebrew,
            title: "Homebrew Downloads", subtitle: "Bottles and casks already installed",
            symbol: .mugFill,
            // Not api or bootsnap: Homebrew is slow to rebuild those on its next run.
            source: .paths(["Library/Caches/Homebrew/downloads", "Library/Caches/Homebrew/Cask"])
        ),
        CleanTarget(
            id: "tools.jetbrains", category: .editors,
            title: "JetBrains IDEs", subtitle: "Index caches and logs, rebuilt when the IDE opens",
            symbol: .curlybraces,
            source: .contents(["Library/Caches/JetBrains", "Library/Logs/JetBrains"])
        ),
        CleanTarget(
            id: "tools.testBrowsers", category: .testBrowsers,
            title: "Test Browsers", subtitle: "Playwright, Cypress and Puppeteer browsers unused for 60 days",
            symbol: .safariFill,
            source: .contents(["Library/Caches/ms-playwright", "Library/Caches/ms-playwright-go", "Library/Caches/Cypress", ".cache/puppeteer"]),
            preselect: .staleAfter(days: 60)
        ),
        CleanTarget(
            id: "tools.native", category: .javascript,
            title: "Electron and node-gyp", subtitle: "Downloaded Electron builds and native module headers",
            symbol: .boltFill,
            source: .paths(["Library/Caches/electron", "Library/Caches/electron-builder", "Library/Caches/node-gyp", ".cache/electron"])
        ),
        CleanTarget(
            id: "tools.caches", category: .javascript,
            title: "Tool Caches", subtitle: "Prisma engines, pre-commit hooks, Deno, TypeScript and lint caches",
            symbol: .wrenchAndScrewdriverFill,
            source: .paths([
                ".cache/prisma", ".cache/pre-commit", ".cache/typescript", ".cache/eslint", ".cache/prettier",
                "Library/Caches/typescript", "Library/Caches/deno",
            ])
        ),
        CleanTarget(
            id: "tools.nodeVersions", category: .javascript,
            title: "Node Versions", subtitle: "Versions installed by Volta and nvm, keep the ones you use",
            symbol: .shippingboxFill,
            source: .contents([".volta/tools/image/node", ".nvm/versions/node"]),
            preselect: .none
        ),
        CleanTarget(
            id: "tools.dockerBuildx", category: .buildTools,
            title: "Docker Build Cache", subtitle: "Local buildx cache exports, rebuilt on next build",
            symbol: .squareStack3dUpFill,
            source: .paths([".docker/buildx/cache"])
        ),
        CleanTarget(
            id: "tools.bazel", category: .buildTools,
            title: "Bazel Cache", subtitle: "Shared build outputs, slow to rebuild",
            symbol: .squareStack3dUpFill,
            source: .paths([".cache/bazel"]),
            preselect: .none
        ),
    ]

    static let system: [CleanTarget] = [
        CleanTarget(
            id: "system.logs", category: .logs,
            title: "Logs", subtitle: "App logs older than 30 days, crash reports are kept",
            symbol: .textDocumentFill,
            source: .contents(["Library/Logs"], excluding: ["DiagnosticReports", "JetBrains"]),
            preselect: .staleAfter(days: 30)
        ),
    ]
}

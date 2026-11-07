import SFSafeSymbols
import SwiftUI

/// One tool or ecosystem, shown as a row in the sidebar. After a scan the rows are sorted by size,
/// so whatever a developer actually uses floats to the top.
enum CleanCategory: String, CaseIterable, Identifiable, Sendable {
    case xcode, javascript, rust, go, python, java, android, flutter, dotnet, php, ruby, buildTools, gameEngines
    case claude, codex, aiAgents, aiModels, editors, homebrew, testBrowsers, logs

    var id: Self { self }

    /// Sidebar section.
    enum Group: String, CaseIterable, Identifiable {
        case platforms, languages, tools
        var id: Self { self }

        var title: String {
            switch self {
            case .platforms: "Platforms"
            case .languages: "Languages"
            case .tools: "Tools"
            }
        }

        var subtitle: String {
            switch self {
            case .platforms: "Android, Flutter, game engines and system logs"
            case .languages: "Project build folders and package caches for each language"
            case .tools: "Xcode, AI coding tools, editors, Homebrew and test browsers"
            }
        }

        var symbol: SFSymbol {
            switch self {
            case .platforms: .laptopcomputerAndIphone
            case .languages: .chevronLeftForwardslashChevronRight
            case .tools: .wrenchAndScrewdriverFill
            }
        }

        var color: Color {
            switch self {
            case .platforms: .teal
            case .languages: .indigo
            case .tools: .orange
            }
        }

        var categories: [CleanCategory] { CleanCategory.allCases.filter { $0.group == self } }
    }

    var group: Group {
        switch self {
        case .android, .flutter, .gameEngines, .logs: .platforms
        case .javascript, .rust, .go, .python, .java, .dotnet, .php, .ruby, .buildTools: .languages
        case .xcode, .claude, .codex, .aiAgents, .aiModels, .editors, .homebrew, .testBrowsers: .tools
        }
    }

    var title: String {
        switch self {
        case .xcode: "Xcode"
        case .javascript: "JavaScript"
        case .rust: "Rust"
        case .go: "Go"
        case .python: "Python"
        case .java: "Java and Gradle"
        case .android: "Android"
        case .flutter: "Flutter"
        case .dotnet: ".NET"
        case .php: "PHP"
        case .ruby: "Ruby"
        case .buildTools: "Other Build Tools"
        case .gameEngines: "Game Engines"
        case .claude: "Claude Code"
        case .codex: "Codex"
        case .aiAgents: "AI Agents"
        case .aiModels: "Local AI Models"
        case .editors: "Editors and IDEs"
        case .homebrew: "Homebrew"
        case .testBrowsers: "Test Browsers"
        case .logs: "System Logs"
        }
    }

    var subtitle: String {
        switch self {
        case .xcode: "Derived data, simulators, device support, Swift package caches"
        case .javascript: "node_modules, framework output, package caches, Electron and Node versions"
        case .rust: "Cargo target folders, registry downloads and git checkouts"
        case .go: "Module and build caches"
        case .python: "Bytecode, tool caches, virtual environments, pip, uv and conda"
        case .java: "Gradle, Maven and sbt build output and caches"
        case .android: "SDK, build and Android Studio caches"
        case .flutter: "Flutter build output and the pub cache"
        case .dotnet: "bin and obj folders and NuGet packages"
        case .php: "Composer vendor folders and cache"
        case .ruby: "Bundler, rbenv and gem caches"
        case .buildTools: "Elixir, Haskell, Zig, CMake, Terraform and Bazel"
        case .gameEngines: "Unity, Unreal and Godot caches"
        case .claude: "Old transcripts, debug logs, old versions and app caches, memory is kept"
        case .codex: "Logs, caches, old sessions and app caches, config and history are kept"
        case .aiAgents: "Gemini sessions, old Copilot and Cursor Agent versions, opencode and ChatGPT caches"
        case .aiModels: "Hugging Face and LM Studio downloads, Ollama logs"
        case .editors: "VS Code, Cursor, Zed and JetBrains caches and logs"
        case .homebrew: "Downloaded bottles and source archives"
        case .testBrowsers: "Playwright, Cypress and Puppeteer browsers"
        case .logs: "App logs, crash reports are kept"
        }
    }

    var symbol: SFSymbol {
        switch self {
        case .xcode: .hammerFill
        case .javascript: .shippingboxFill
        case .rust: .gearshape2Fill
        case .go: .hareFill
        case .python: .scroll
        case .java: .cupAndSaucerFill
        case .android: .smartphone
        case .flutter: .wind
        case .dotnet: .curlybraces
        case .php: .chevronLeftForwardslashChevronRight
        case .ruby: .diamondFill
        case .buildTools: .wrenchAndScrewdriverFill
        case .gameEngines: .gamecontrollerFill
        case .claude: .asteriskCircleFill
        case .codex: .appleTerminalFill
        case .aiAgents: .sparkles
        case .aiModels: .brain
        case .editors: .curlybracesSquareFill
        case .homebrew: .mugFill
        case .testBrowsers: .safariFill
        case .logs: .textDocumentFill
        }
    }

    var color: Color {
        switch self {
        case .xcode: .blue
        case .javascript: .green
        case .rust: .red
        case .go: .cyan
        case .python: .indigo
        case .java: .brown
        case .android: .green
        case .flutter: .blue
        case .dotnet: .purple
        case .php: .indigo
        case .ruby: .red
        case .buildTools: .gray
        case .gameEngines: .purple
        case .claude: .orange
        case .codex: .gray
        case .aiAgents: .purple
        case .aiModels: .pink
        case .editors: .blue
        case .homebrew: .orange
        case .testBrowsers: .teal
        case .logs: .gray
        }
    }
}

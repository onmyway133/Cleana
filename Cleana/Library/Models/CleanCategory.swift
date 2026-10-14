import SFSafeSymbols
import SwiftUI

/// A group of cleaning targets shown as one section in the sidebar.
enum CleanCategory: String, CaseIterable, Identifiable, Sendable {
    case xcode
    case javascript
    case python
    case rustGo
    case jvm
    case languages
    case ai
    case tools
    case system

    var id: Self { self }

    var title: String {
        switch self {
        case .xcode: "Xcode"
        case .javascript: "JavaScript"
        case .python: "Python"
        case .rustGo: "Rust & Go"
        case .jvm: "Java & Android"
        case .languages: "Languages"
        case .ai: "AI Tools"
        case .tools: "Dev Tools"
        case .system: "System"
        }
    }

    var subtitle: String {
        switch self {
        case .xcode: "Derived data, simulators, device support, Swift package caches"
        case .javascript: "node_modules, framework build output and package caches"
        case .python: "Bytecode, tool caches, virtual environments, pip, uv and conda"
        case .rustGo: "Cargo target folders and registry, Go module and build caches"
        case .jvm: "Gradle, Maven and Android build output and caches"
        case .languages: "Flutter, Ruby, PHP, .NET, Elixir, Haskell, Zig, CMake, Terraform, game engines"
        case .ai: "Coding assistant transcripts and logs, local model downloads"
        case .tools: "Homebrew, IDE caches, test browsers, Electron and node-gyp"
        case .system: "App logs"
        }
    }

    var symbol: SFSymbol {
        switch self {
        case .xcode: .hammerFill
        case .javascript: .shippingboxFill
        case .python: .scroll
        case .rustGo: .gearshape2Fill
        case .jvm: .cupAndSaucerFill
        case .languages: .curlybraces
        case .ai: .sparkles
        case .tools: .wrenchAndScrewdriverFill
        case .system: .externaldriveFill
        }
    }

    var color: Color {
        switch self {
        case .xcode: .blue
        case .javascript: .green
        case .python: .indigo
        case .rustGo: .red
        case .jvm: .brown
        case .languages: .purple
        case .ai: .orange
        case .tools: .cyan
        case .system: .gray
        }
    }
}

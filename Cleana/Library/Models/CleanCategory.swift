import SFSafeSymbols
import SwiftUI

/// A group of cleaning targets shown as one section in the sidebar.
enum CleanCategory: String, CaseIterable, Identifiable, Sendable {
    case xcode
    case javascript
    case ai
    case packages
    case system

    var id: Self { self }

    var title: String {
        switch self {
        case .xcode: "Xcode"
        case .javascript: "JavaScript"
        case .ai: "AI Tools"
        case .packages: "Package Managers"
        case .system: "System"
        }
    }

    var subtitle: String {
        switch self {
        case .xcode: "Derived data, archives, device support, simulators"
        case .javascript: "node_modules and package caches"
        case .ai: "Coding assistant transcripts, model caches"
        case .packages: "Homebrew, pip, Gradle, CocoaPods, SwiftPM"
        case .system: "App caches, logs and Trash"
        }
    }

    var symbol: SFSymbol {
        switch self {
        case .xcode: .hammerFill
        case .javascript: .shippingboxFill
        case .ai: .sparkles
        case .packages: .cubeFill
        case .system: .externaldriveFill
        }
    }

    var color: Color {
        switch self {
        case .xcode: .blue
        case .javascript: .green
        case .ai: .orange
        case .packages: .brown
        case .system: .gray
        }
    }
}

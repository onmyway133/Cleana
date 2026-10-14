import Combine
import SwiftUI

@MainActor
final class Settings: ObservableObject {
    static let shared = Settings()

    /// Delete items right away instead of moving them to the Trash.
    @AppStorage("clean.deletesPermanently") var deletesPermanently = false
    /// Folders searched for node_modules and build caches, one absolute path per line. Empty uses `defaultProjectRoots`.
    @AppStorage("scan.projectRoots") var projectRootsText = ""
    /// Ask before cleaning.
    @AppStorage("clean.confirms") var confirmsBeforeCleaning = true
    /// The welcome window was closed at least once.
    @AppStorage("onboarding.completed") var hasCompletedOnboarding = false
    /// Start of the day `scanCount` belongs to, as seconds since the reference date.
    @AppStorage("plan.scanDay") private var scanDay: Double = 0
    /// Scans started on `scanDay` without a license.
    @AppStorage("plan.scanCount") private var scanCount = 0

    var scanLimit: ScanLimit {
        get { ScanLimit(day: Date(timeIntervalSinceReferenceDate: scanDay), count: scanCount) }
        set {
            scanDay = newValue.day.timeIntervalSinceReferenceDate
            scanCount = newValue.count
        }
    }

    var projectRoots: [URL] {
        get {
            let paths = projectRootsText.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
            return paths.isEmpty ? Self.defaultProjectRoots : paths.map { URL(filePath: $0) }
        }
        set {
            projectRootsText = newValue.map { $0.path(percentEncoded: false) }.joined(separator: "\n")
        }
    }

    /// Common places developers keep code, filtered to the ones that exist.
    static var defaultProjectRoots: [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return ["Developer", "Projects", "Code", "code", "src", "dev", "Sites", "GitHub", "Documents/GitHub", "XcodeProject1"]
            .map { home.appending(path: $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
    }
}

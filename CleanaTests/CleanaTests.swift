import Foundation
import Testing
@testable import Cleana

struct SafetyTests {
    let home = URL(filePath: "/Users/dev")

    @Test func allowsItemsInsideHome() {
        #expect(Safety.isRemovable(URL(filePath: "/Users/dev/Library/Developer/Xcode/DerivedData/App-abc"), home: home))
        #expect(Safety.isRemovable(URL(filePath: "/Users/dev/Projects/web/node_modules"), home: home))
    }

    @Test func rejectsHomeOutsideAndProtected() {
        #expect(!Safety.isRemovable(home, home: home))
        #expect(!Safety.isRemovable(URL(filePath: "/Users/devil/x"), home: home))
        #expect(!Safety.isRemovable(URL(filePath: "/System/Library"), home: home))
        #expect(!Safety.isRemovable(URL(filePath: "/Users/dev/Library/Caches"), home: home))
        #expect(!Safety.isRemovable(URL(filePath: "/Users/dev/.claude/settings.json"), home: home))
        #expect(!Safety.isRemovable(URL(filePath: "/Users/dev/.claude/projects/-Users-dev-app/memory"), home: home))
        #expect(Safety.isRemovable(URL(filePath: "/Users/dev/.claude/projects/-Users-dev-app/abc.jsonl"), home: home))
    }
}

struct PreselectTests {
    let now = Date(timeIntervalSince1970: 100 * 86_400)

    func item(_ name: String, day: Double) -> ScanItem {
        ScanItem(url: URL(filePath: "/\(name)"), size: 1, lastModified: Date(timeIntervalSince1970: day * 86_400))
    }

    func target(_ preselect: CleanTarget.Preselect) -> CleanTarget {
        CleanTarget(id: "t", category: .xcode, title: "", subtitle: "", symbol: .trash, source: .paths([]), preselect: preselect)
    }

    @Test func staleAfterDays() {
        let items = [item("old", day: 60), item("fresh", day: 95)]
        #expect(target(.staleAfter(days: 30)).preselected(items, now: now) == [URL(filePath: "/old")])
        #expect(target(.none).preselected(items, now: now).isEmpty)
        #expect(target(.all).preselected(items, now: now).count == 2)
    }

    @Test func allButNewestKeepsLatest() {
        let items = [item("17.0", day: 10), item("18.0", day: 90), item("17.5", day: 50)]
        #expect(target(.allButNewest).preselected(items, now: now) == [URL(filePath: "/17.0"), URL(filePath: "/17.5")])
    }
}

struct SimulatorListTests {
    @Test func parsesUnavailableDevices() {
        let json = """
        {"devices":{"com.apple.CoreSimulator.SimRuntime.iOS-17-2":[
          {"udid":"A","name":"iPhone 15","isAvailable":false,"dataPathSize":42,"lastUsedAt":"2026-10-02T11:49:27Z"},
          {"udid":"B","name":"iPhone 16","isAvailable":true}]}}
        """
        let devices = SimulatorList.devices(from: Data(json.utf8))
        #expect(devices.count == 2)
        #expect(devices[0] == .init(udid: "A", name: "iPhone 15", runtime: "iOS 17.2", isAvailable: false, size: 42, lastUsed: Date(timeIntervalSince1970: 1_790_941_767)))
        #expect(devices[1].isAvailable && devices[1].lastUsed == nil)
    }
}

struct ProjectIndexTests {
    @Test func findsArtifactsOnlyNextToMarkers() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appending(path: "cleana-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        func make(_ path: String) throws { try fm.createDirectory(at: root.appending(path: path), withIntermediateDirectories: true) }
        func touch(_ path: String) { fm.createFile(atPath: root.appending(path: path).path(percentEncoded: false), contents: Data()) }

        try make("web/node_modules/dep/node_modules")
        touch("web/package.json")
        try make("rust/target")
        touch("rust/Cargo.toml")
        try make("notes/target")          // no marker: must be left alone
        try make("dotnet/bin")
        touch("dotnet/App.csproj")

        let node = ProjectRule(markers: ["package.json"], folders: ["node_modules"])
        let cargo = ProjectRule(markers: ["Cargo.toml"], folders: ["target"])
        let dotnet = ProjectRule(markers: ["*.csproj"], folders: ["bin", "obj"])
        let index = await ProjectIndex.build(roots: [root], rules: [node, cargo, dotnet])

        func projects(_ rule: ProjectRule) -> [String] {
            index.artifacts(for: [rule]).map { $0.deletingLastPathComponent().lastPathComponent }
        }
        #expect(projects(node) == ["web"])
        #expect(projects(cargo) == ["rust"])
        #expect(projects(dotnet) == ["dotnet"])
    }
}

struct RemovalTests {
    let fm = FileManager.default

    func tempRoot() throws -> URL {
        let root = fm.temporaryDirectory.appending(path: "cleana-\(UUID().uuidString)")
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    @Test func expandsTrailingGlob() throws {
        let root = try tempRoot()
        defer { try? fm.removeItem(at: root) }
        for name in ["AndroidStudio2024.1", "AndroidStudio2025.2", "Chrome"] {
            try fm.createDirectory(at: root.appending(path: "Caches/Google/\(name)"), withIntermediateDirectories: true)
        }
        let scanner = Scanner(home: root, projects: Task { ProjectIndex() })
        let names = Set(scanner.expand("Caches/Google/AndroidStudio*").map(\.lastPathComponent))
        #expect(names == ["AndroidStudio2024.1", "AndroidStudio2025.2"])
    }

    @Test func forceDeleteRemovesReadOnlyTree() async throws {
        let root = try tempRoot()
        defer { try? Cleaner.makeWritable(root); try? fm.removeItem(at: root) }
        let module = root.appending(path: "go/pkg/mod/example.com/lib@v1.0.0")
        try fm.createDirectory(at: module, withIntermediateDirectories: true)
        fm.createFile(atPath: module.appending(path: "lib.go").path(percentEncoded: false), contents: Data("package lib".utf8))
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: module.path(percentEncoded: false))
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: module.deletingLastPathComponent().path(percentEncoded: false))

        let target = root.appending(path: "go/pkg/mod")
        let item = ScanItem(url: target, size: 1, lastModified: nil, removal: .forceDelete)
        try await Cleaner(home: root, deletesPermanently: false).remove(item)
        #expect(!fm.fileExists(atPath: target.path(percentEncoded: false)))
    }
}

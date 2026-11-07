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

    @Test func rejectsPersonalDataAtAnyDepth() {
        #expect(!Safety.isRemovable(URL(filePath: "/Users/dev/Library/Keychains"), home: home))
        #expect(!Safety.isRemovable(URL(filePath: "/Users/dev/Library/Mail/V10/x"), home: home))
        #expect(!Safety.isRemovable(URL(filePath: "/Users/dev/Library/Mobile Documents/com~apple~CloudDocs/x"), home: home))
        #expect(!Safety.isRemovable(URL(filePath: "/Users/dev/Library/Application Support"), home: home))
        #expect(Safety.isRemovable(URL(filePath: "/Users/dev/Library/Application Support/Code/CachedData"), home: home))
        #expect(Safety.isRemovable(URL(filePath: "/Users/dev/Library/MailDownloads"), home: home))
    }

    @Test func rejectsAIAgentData() {
        for path in [
            ".claude.json", ".codex/auth.json", ".codex/worktrees/app", ".gemini/oauth_creds.json", ".copilot/session-state/1",
            ".cursor/projects/app/agent-transcripts", "Library/Application Support/Claude/vm_bundles/claudevm.bundle",
            "Library/Application Support/Claude/local-agent-mode-sessions/x", "Library/Application Support/Zed/threads",
        ] {
            #expect(!Safety.isRemovable(home.appending(path: path), home: home), "\(path)")
        }
        #expect(Safety.isRemovable(home.appending(path: "Library/Application Support/Claude/Cache"), home: home))
        #expect(Safety.isRemovable(home.appending(path: ".claude/debug/x"), home: home))
    }

    @Test func rejectsPathsThroughASymlinkedParent() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appending(path: "cleana-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        let home = root.appending(path: "home")
        let outside = root.appending(path: "outside/dir")
        try fm.createDirectory(at: home.appending(path: "Library/Caches/real"), withIntermediateDirectories: true)
        try fm.createDirectory(at: outside, withIntermediateDirectories: true)
        fm.createFile(atPath: outside.appending(path: "file").path(percentEncoded: false), contents: Data())
        try fm.createSymbolicLink(at: home.appending(path: "cache"), withDestinationURL: outside)
        try fm.createSymbolicLink(at: home.appending(path: "lib"), withDestinationURL: home.appending(path: "Library"))

        #expect(!Safety.isRemovable(home.appending(path: "cache/file"), home: home))
        #expect(Safety.isRemovable(home.appending(path: "cache"), home: home))
        #expect(Safety.isRemovable(home.appending(path: "Library/Caches/real"), home: home))
        // A link inside home that resolves to a protected folder is refused too.
        #expect(!Safety.isRemovable(home.appending(path: "lib/Caches"), home: home))
        #expect(Safety.isRemovable(home.appending(path: "lib/Caches/real"), home: home))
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

    @Test func marksRunningDevicesAsBooted() {
        let json = """
        {"devices":{"com.apple.CoreSimulator.SimRuntime.iOS-26-0":[
          {"udid":"A","name":"iPhone 17","isAvailable":true,"state":"Booted"},
          {"udid":"B","name":"iPhone Air","isAvailable":true,"state":"Shutdown"},
          {"udid":"C","name":"iPad","isAvailable":true,"state":"Shutting Down"}]}}
        """
        let devices = SimulatorList.devices(from: Data(json.utf8))
        #expect(devices.filter(\.isBooted).map(\.udid).sorted() == ["A", "C"])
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

    @Test func dotnetBinNeedsBuildOutputInside() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appending(path: "cleana-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        func make(_ path: String) throws { try fm.createDirectory(at: root.appending(path: path), withIntermediateDirectories: true) }
        func touch(_ path: String) { fm.createFile(atPath: root.appending(path: path).path(percentEncoded: false), contents: Data()) }

        try make("Built/bin/Debug/net9.0")
        try make("Built/obj/Debug")
        touch("Built/Built.csproj")
        try make("Tools/bin")
        touch("Tools/bin/deploy.sh")       // checked-in scripts, not build output
        touch("Tools/Tools.fsproj")

        let rules = Catalog.targets.first { $0.id == "lang.dotnet" }.map { target -> [ProjectRule] in
            if case let .projectArtifacts(rules) = target.source { return rules }
            return []
        } ?? []
        let index = await ProjectIndex.build(roots: [root], rules: rules)
        let found = Set(index.artifacts(for: rules).map { "\($0.deletingLastPathComponent().lastPathComponent)/\($0.lastPathComponent)" })
        #expect(found == ["Built/bin", "Built/obj"])
    }
}

struct XcodeDerivedDataTests {
    @Test func readsLocationPreference() {
        #expect(XcodeDerivedData.Location(preference: nil) == .standard)
        #expect(XcodeDerivedData.Location(preference: "") == .standard)
        #expect(XcodeDerivedData.Location(preference: "DerivedData") == .relative("DerivedData"))
        #expect(XcodeDerivedData.Location(preference: "Build/DD/") == .relative("Build/DD"))
        #expect(XcodeDerivedData.Location(preference: "/Volumes/Fast/DD") == .absolute(URL(filePath: "/Volumes/Fast/DD", directoryHint: .isDirectory)))
        #expect(XcodeDerivedData.Location(preference: "/x").projectRule == nil)
    }

    @Test func findsRelativeDerivedDataNextToProjects() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appending(path: "cleana-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        func make(_ path: String) throws { try fm.createDirectory(at: root.appending(path: path), withIntermediateDirectories: true) }
        func write(_ path: String, _ plist: [String: Any]) throws {
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try data.write(to: root.appending(path: path))
        }

        try make("App/App.xcodeproj")
        try make("App/DerivedData/Build")
        try write("App/DerivedData/info.plist", ["WorkspacePath": root.appending(path: "App/App.xcodeproj").path(percentEncoded: false)])
        try make("Kit/Kit.xcworkspace")
        try make("Kit/DerivedData")          // no info.plist: not made by Xcode
        try make("Notes/DerivedData")
        try write("Notes/DerivedData/info.plist", [:])  // no project marker next to it

        let rule = try #require(XcodeDerivedData.Location.relative("DerivedData").projectRule)
        let index = await ProjectIndex.build(roots: [root], rules: [rule])
        let found = index.artifacts(for: [rule])
        #expect(found.map { $0.deletingLastPathComponent().lastPathComponent } == ["App"])
        #expect(XcodeDerivedData.workspace(of: found[0])?.lastPathComponent == "App.xcodeproj")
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

struct LeftoverFinderTests {
    let fm = FileManager.default

    @Test func sameIDCopyKeepsSharedData() throws {
        let home = fm.temporaryDirectory.appending(path: "cleana-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: home) }
        try fm.createDirectory(at: home.appending(path: "Library/Caches/com.apple.dt.Xcode"), withIntermediateDirectories: true)
        try fm.createDirectory(at: home.appending(path: "Library/Application Support/Xcode"), withIntermediateDirectories: true)
        try fm.createDirectory(at: home.appending(path: "Library/Caches/com.apple.dt.Xcode.beta-only"), withIntermediateDirectories: true)

        let beta = InstalledApp(
            url: URL(filePath: "/Applications/Xcode-beta.app"), name: "Xcode", bundleID: "com.apple.dt.Xcode", version: "27",
            isAppStore: false, isRootOwned: false, teamID: "APPLE", appGroups: [], embeddedIDs: ["com.apple.dt.Xcode.beta-only"]
        )
        let release = InstalledApp(
            url: URL(filePath: "/Applications/Xcode.app"), name: "Xcode", bundleID: "com.apple.dt.Xcode", version: "26",
            isAppStore: false, isRootOwned: false, teamID: "APPLE", appGroups: [], embeddedIDs: []
        )
        let finder = LeftoverFinder(home: home, systemLibrary: nil, darwinFolders: [])
        let names = Set(finder.find(beta, otherApps: [release]).map(\.url.lastPathComponent))
        // Only what belongs to this copy alone; the shared id and shared name stay for the other Xcode.
        #expect(names == ["com.apple.dt.Xcode.beta-only"])
        #expect(Set(finder.find(beta, otherApps: []).map(\.url.lastPathComponent)).count == 3)
    }

    @Test func optionalAppleAppsCanBeRemoved() {
        let apps = URL(filePath: "/Applications/X.app")
        #expect(!AppLibrary.isProtected(bundleID: "com.apple.dt.Xcode", url: apps))
        #expect(!AppLibrary.isProtected(bundleID: "com.apple.iWork.Pages", url: apps))
        #expect(!AppLibrary.isProtected(bundleID: "com.apple.TestFlight", url: apps))
        #expect(AppLibrary.isProtected(bundleID: "com.apple.Safari", url: apps))
        #expect(AppLibrary.isProtected(bundleID: "com.apple.appleseed.FeedbackAssistant", url: apps))
        #expect(AppLibrary.isProtected(bundleID: "com.apple.dt.Xcode", url: URL(filePath: "/System/Applications/X.app")))
        #expect(!AppLibrary.isProtected(bundleID: "com.example.App", url: apps))
    }

    func app(_ id: String, name: String, team: String? = "TEAM123", groups: [String] = []) -> InstalledApp {
        InstalledApp(
            url: URL(filePath: "/Applications/\(name).app"), name: name, bundleID: id, version: "1",
            isAppStore: false, isRootOwned: false, teamID: team, appGroups: groups, embeddedIDs: []
        )
    }

    @Test func matchingRules() {
        #expect(LeftoverFinder.matches("com.foo.app", id: "com.foo.app"))
        #expect(LeftoverFinder.matches("com.foo.app.helper", id: "com.foo.app"))
        #expect(LeftoverFinder.matches("team123.com.foo.app", id: "com.foo.app"))
        #expect(!LeftoverFinder.matches("com.foo.application", id: "com.foo.app"))
        #expect(LeftoverFinder.isReverseDNS("com.foo-bar.App"))
        #expect(!LeftoverFinder.isReverseDNS("Notes"))
        #expect(LeftoverFinder.matchableName("Notes") == nil)
        #expect(LeftoverFinder.matchableName("Obsidian") == "obsidian")
    }

    @Test func findsExactLeftoversOnly() throws {
        let home = fm.temporaryDirectory.appending(path: "cleana-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: home) }
        func make(_ path: String) throws { try fm.createDirectory(at: home.appending(path: path), withIntermediateDirectories: true) }
        func touch(_ path: String) { fm.createFile(atPath: home.appending(path: path).path(percentEncoded: false), contents: Data()) }

        try make("Library/Application Support/com.acme.Writer")
        try make("Library/Application Support/Writerly")              // other app's folder, longer name
        try make("Library/Application Support/Writer Pro")            // name match for the app below
        try make("Library/Caches/com.acme.Writer.ShipIt")
        try make("Library/Caches/com.acme.Writer.beta")               // belongs to the installed beta
        try make("Library/Caches/com.acme.Writerly")                   // no dot boundary
        try make("Library/Preferences/ByHost")
        touch("Library/Preferences/com.acme.Writer.plist")
        touch("Library/Preferences/ByHost/com.acme.Writer.1234-ABCD.plist")
        try make("Library/Group Containers/group.com.acme.shared")    // also claimed by the beta
        try make("Library/Group Containers/group.com.acme.writer")

        let writer = app("com.acme.Writer", name: "Writer Pro", groups: ["group.com.acme.writer", "group.com.acme.shared"])
        let beta = app("com.acme.Writer.beta", name: "Writer Beta", groups: ["group.com.acme.shared"])
        let finder = LeftoverFinder(home: home, systemLibrary: nil, darwinFolders: [])
        let found = finder.find(writer, otherApps: [beta])
        let names = Set(found.map(\.url.lastPathComponent))

        #expect(names == [
            "com.acme.Writer", "Writer Pro", "com.acme.Writer.ShipIt", "com.acme.Writer.plist",
            "com.acme.Writer.1234-ABCD.plist", "group.com.acme.writer",
        ])
        #expect(found.first { $0.url.lastPathComponent == "Writer Pro" }?.reason == .name)
        #expect(found.first { $0.url.lastPathComponent == "group.com.acme.writer" }?.reason == .appGroup)
    }
}

@MainActor
struct UninstallTests {
    @Test func refusesPathsOutsideKnownFolders() {
        let app = InstalledApp(
            url: URL(filePath: "/Applications/Foo.app"), name: "Foo", bundleID: "com.foo", version: nil,
            isAppStore: false, isRootOwned: false, teamID: nil, appGroups: [], embeddedIDs: []
        )
        let caches = URL(filePath: "/Users/dev/Library/Caches")
        #expect(UninstallSafety.isRemovable(app.url, app: app, allowedFolders: [caches]))
        #expect(UninstallSafety.isRemovable(caches.appending(path: "com.foo"), app: app, allowedFolders: [caches]))
        #expect(!UninstallSafety.isRemovable(caches, app: app, allowedFolders: [caches]))
        #expect(!UninstallSafety.isRemovable(URL(filePath: "/Users/dev/Documents/com.foo"), app: app, allowedFolders: [caches]))
        #expect(!UninstallSafety.isRemovable(caches.appending(path: "com.foo/inner"), app: app, allowedFolders: [caches]))
    }


    @Test func shortReasonPerItem() {
        let container = URL(filePath: "/Users/dev/Library/Containers/uk.foo/", directoryHint: .isDirectory)
        let message = """
        uk.foo: mv: rename /Users/dev/Library/Containers/uk.foo/ to /Users/dev/.Trash/Foo/2 uk.foo: Operation not permitted
        mv: /Library/Other: Permission denied
        """
        #expect(AppUninstaller.reason(for: container, in: message) == "Operation not permitted")
        #expect(AppUninstaller.reason(for: URL(filePath: "/Library/Missing"), in: "User canceled.") == "User canceled.")
        #expect(AppUninstaller.reason(for: URL(filePath: "/Library/Missing"), in: "") == "Couldn't move it")
    }

    @Test func uninstallsFakeAppAndLeftovers() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appending(path: "cleana-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        let appURL = root.appending(path: "Applications/Fake.app")
        let caches = root.appending(path: "Library/Caches")
        try fm.createDirectory(at: appURL.appending(path: "Contents"), withIntermediateDirectories: true)
        try fm.createDirectory(at: caches.appending(path: "com.example.fake"), withIntermediateDirectories: true)

        let app = InstalledApp(
            url: appURL, name: "Fake", bundleID: "com.example.fake", version: nil,
            isAppStore: false, isRootOwned: false, teamID: nil, appGroups: [], embeddedIDs: []
        )
        let items = [
            Leftover(url: appURL, kind: .app, reason: .app, size: 1, needsAdmin: false, needsFullDiskAccess: false),
            Leftover(url: caches.appending(path: "com.example.fake"), kind: .caches, reason: .bundleID, size: 1, needsAdmin: false, needsFullDiskAccess: false),
        ]
        var stages: [AppUninstaller.Stage] = []
        var removed: [Leftover] = []
        let outcome = await AppUninstaller().uninstall(
            app, items: items, allowedFolders: [caches],
            report: { stages.append($0) }, removed: { removed.append($0) }
        )
        #expect(outcome.failures.isEmpty)
        #expect(outcome.removed.count == 2)
        #expect(!outcome.wasStopped)
        #expect(stages == [.quitting, .trashing(done: 0, total: 2, current: items[0]), .trashing(done: 1, total: 2, current: items[1])])
        #expect(removed == items)
        #expect(!fm.fileExists(atPath: appURL.path(percentEncoded: false)))
        #expect(!fm.fileExists(atPath: caches.appending(path: "com.example.fake").path(percentEncoded: false)))
    }

    @Test func stoppingLeavesUntriedItemsInPlace() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appending(path: "cleana-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        let caches = root.appending(path: "Library/Caches")
        let cache = caches.appending(path: "com.example.fake")
        try fm.createDirectory(at: cache, withIntermediateDirectories: true)
        let app = InstalledApp(
            url: root.appending(path: "Applications/Fake.app"), name: "Fake", bundleID: "com.example.fake", version: nil,
            isAppStore: false, isRootOwned: false, teamID: nil, appGroups: [], embeddedIDs: []
        )
        let items = [Leftover(url: cache, kind: .caches, reason: .bundleID, size: 1, needsAdmin: false, needsFullDiskAccess: false)]

        let outcome = await Task { @MainActor in
            withUnsafeCurrentTask { $0?.cancel() }
            return await AppUninstaller().uninstall(app, items: items, allowedFolders: [caches])
        }.value
        #expect(outcome.wasStopped)
        #expect(outcome.removed.isEmpty)
        #expect(outcome.failures.isEmpty)
        #expect(fm.fileExists(atPath: cache.path(percentEncoded: false)))
    }

    @Test func quotesShellPaths() {
        #expect(AdminBatch.quote("/Library/It's $HOME") == "'/Library/It'\\''s $HOME'")
    }
}

struct ScanLimitTests {
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    let morning = Date(timeIntervalSince1970: 1_800_000_000) // 2027-01-15 08:00 UTC

    @Test func countsDownWithinADayAndStopsAtZero() {
        var limit = ScanLimit(day: .distantPast, count: 0)
        for used in 1...ScanLimit.perDay {
            limit = limit.recording(at: morning, calendar: calendar)
            #expect(limit.remaining(at: morning, calendar: calendar) == ScanLimit.perDay - used)
        }
        #expect(limit.recording(at: morning, calendar: calendar).remaining(at: morning, calendar: calendar) == 0)
    }

    @Test func startsOverTheNextDay() {
        let used = ScanLimit(day: calendar.startOfDay(for: morning), count: ScanLimit.perDay)
        let tomorrow = morning.addingTimeInterval(86_400)
        #expect(used.remaining(at: tomorrow, calendar: calendar) == ScanLimit.perDay)
        #expect(used.recording(at: tomorrow, calendar: calendar).count == 1)
    }
}

struct StorageVolumeTests {
    func volume(total: Int64, important: Int64, now: Int64) -> StorageVolume {
        StorageVolume(url: URL(filePath: "/"), name: "Disk", total: total, availableForImportantUsage: important,
                      availableNow: now, isStartup: true, isInternal: true, isEjectable: false)
    }

    @Test func purgeableCountsAsAvailable() {
        let disk = volume(total: 1000, important: 400, now: 300)
        #expect(disk.available == 400)
        #expect(disk.used == 600)
        #expect(disk.purgeable == 100)
        #expect(disk.freeNow == 300)
    }

    @Test func fallsBackWhenImportantUsageIsZero() {
        let image = volume(total: 1000, important: 0, now: 250)
        #expect(image.available == 250)
        #expect(image.used == 750)
        #expect(image.purgeable == 0)
    }

    @Test func levelFollowsFreeSpace() {
        #expect(volume(total: 100, important: 50, now: 50).level == .normal)
        #expect(volume(total: 100, important: 15, now: 15).level == .low)
        #expect(volume(total: 100, important: 5, now: 5).level == .critical)
    }
}

/// Rules every catalog entry must follow, so a bad entry fails here instead of on a user's disk.
struct CatalogRuleTests {
    let home = URL(filePath: "/Users/dev")

    /// Folders too broad to ever be a target or hold one as a direct child of a `contents` source.
    let tooBroad: Set<String> = [
        "Library", "Library/Caches", "Library/Application Support", "Library/Containers", "Library/Preferences",
        "Documents", "Desktop", "Downloads", ".config", ".local", ".local/share", ".cache",
    ]

    struct Entry {
        let target: String
        let path: String
        /// Names under `path` that this entry leaves alone.
        var excluding: Set<String> = []
    }

    /// Every home-relative path the catalog points at.
    var entries: [Entry] {
        Catalog.targets.flatMap { target -> [Entry] in
            switch target.source {
            case let .contents(paths, excluding), let .grandchildren(paths, excluding):
                paths.map { Entry(target: target.id, path: $0, excluding: excluding) }
            case let .paths(paths), let .versions(paths, _):
                paths.map { Entry(target: target.id, path: $0) }
            case .xcodeDerivedData:
                [Entry(target: target.id, path: XcodeDerivedData.defaultPath)]
            case .projectArtifacts, .simulators:
                []
            }
        }
    }

    func components(_ path: String) -> [Substring] {
        // A trailing glob like `AndroidStudio*` compares by the part before the star.
        path.split(separator: "*", maxSplits: 1).first.map { $0.split(separator: "/") } ?? []
    }

    @Test func idsAreUnique() {
        let ids = Catalog.targets.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func pathsAreRelativeAndRemovable() {
        for entry in entries {
            #expect(!entry.path.isEmpty, "\(entry.target)")
            #expect(!entry.path.hasPrefix("/"), "\(entry.target): \(entry.path)")
            #expect(!entry.path.split(separator: "/").contains(".."), "\(entry.target): \(entry.path)")
            #expect(!tooBroad.contains(entry.path), "\(entry.target): \(entry.path) is too broad")
            #expect(!Safety.protectedPaths.contains(entry.path), "\(entry.target): \(entry.path) is protected")
            let child = home.appending(path: entry.path.replacing("*", with: "x")).appending(path: "item")
            #expect(Safety.isRemovable(child, home: home), "\(entry.target): \(entry.path)")
        }
    }

    @Test func targetsDontOverlap() {
        let all = entries
        for (i, a) in all.enumerated() {
            for b in all[(i + 1)...] {
                let ca = components(a.path), cb = components(b.path)
                let (outer, inner, innerParts) = ca.count <= cb.count ? (a, b, cb) : (b, a, ca)
                let outerParts = components(outer.path)
                guard innerParts.starts(with: outerParts) else { continue }
                // Fine when the outer entry skips the child the inner entry lives in.
                if innerParts.count > outerParts.count, outer.excluding.contains(String(innerParts[outerParts.count])) { continue }
                Issue.record("\(a.target) \(a.path) overlaps \(b.target) \(b.path)")
            }
        }
    }

    @Test func projectFoldersAreArtifactsOnly() {
        let forbidden: Set<String> = [".git", "src", "Sources", ".", "..", ""]
        for rule in Catalog.projectRules {
            #expect(!rule.markers.isEmpty)
            for folder in rule.folders {
                #expect(!folder.hasPrefix("/"), "\(folder)")
                #expect(!folder.split(separator: "/").contains(where: { forbidden.contains(String($0)) }), "\(folder)")
                #expect(!forbidden.contains(folder), "\(folder)")
            }
        }
    }

    @Test func everyCategoryHasTargets() {
        let used = Set(Catalog.targets.map(\.category))
        #expect(!Catalog.targets.isEmpty)
        for category in used { #expect(!Catalog.targets(in: category).isEmpty) }
    }
}

struct RemovalCheckTests {
    let fm = FileManager.default

    @Test func ensureGoneThrowsWhileSomethingIsThere() throws {
        let root = fm.temporaryDirectory.appending(path: "cleana-\(UUID().uuidString)")
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let file = root.appending(path: "file")
        fm.createFile(atPath: file.path(percentEncoded: false), contents: Data())
        #expect(throws: Cleaner.Failure.self) { try Cleaner.ensureGone(file) }

        // A dangling link still counts as there.
        let link = root.appending(path: "link")
        try fm.createSymbolicLink(at: link, withDestinationURL: root.appending(path: "missing"))
        #expect(throws: Cleaner.Failure.self) { try Cleaner.ensureGone(link) }

        try fm.removeItem(at: file)
        try Cleaner.ensureGone(file)
    }

    @Test func shellStopsAToolThatRunsTooLong() async throws {
        let start = ContinuousClock.now
        await #expect(throws: Shell.TimedOut.self) {
            _ = try await Shell.run("/bin/sleep", ["5"], timeout: .milliseconds(300))
        }
        #expect(ContinuousClock.now - start < .seconds(3))
    }

    @Test func shellReturnsOutputAndStatus() async throws {
        let data = try await Shell.run("/bin/echo", ["hi"])
        #expect(String(decoding: data, as: UTF8.self) == "hi\n")
        await #expect(throws: Shell.Failure.self) { _ = try await Shell.run("/usr/bin/false", []) }
    }
}

struct InUseTests {
    let home = URL(filePath: "/Users/dev")
    let now = Date(timeIntervalSince1970: 1_000_000)
    let idle = RunningApps(bundleIDs: [], processNames: [])

    func item(_ path: String) -> ScanItem {
        ScanItem(url: home.appending(path: path), size: 1, lastModified: nil)
    }

    func target(_ id: String) throws -> CleanTarget {
        try #require(Catalog.targets.first { $0.id == id })
    }

    @Test func xcodeBlocksDerivedDataByAppOrBuildTool() throws {
        let derived = try target("xcode.derivedData")
        let build = item("Library/Developer/Xcode/DerivedData/App-abc")
        #expect(derived.inUseReason(for: build, running: idle, home: home, now: now) == nil)
        let xcode = RunningApps(bundleIDs: ["com.apple.dt.Xcode"], processNames: [])
        #expect(derived.inUseReason(for: build, running: xcode, home: home, now: now) == "Skipped while Xcode is open")
        let cli = RunningApps(bundleIDs: [], processNames: ["xcodebuild"])
        #expect(derived.inUseReason(for: build, running: cli, home: home, now: now) != nil)
    }

    @Test func editorOnlyBlocksItsOwnFolder() throws {
        let editors = try target("ai.editorCaches")
        let vscode = RunningApps(bundleIDs: ["com.microsoft.VSCode"], processNames: [])
        #expect(editors.inUseReason(for: item("Library/Application Support/Code/CachedData"), running: vscode, home: home, now: now) == "Skipped while VS Code is open")
        #expect(editors.inUseReason(for: item("Library/Application Support/Cursor/CachedData"), running: vscode, home: home, now: now) == nil)
    }

    @Test func recentlyWrittenSessionsAreKept() throws {
        let sessions = try target("ai.claudeSessions")
        let session = item(".claude/projects/-Users-dev-app/abc.jsonl")
        #expect(sessions.inUseReason(for: session, running: idle, home: home, now: now, modified: { _ in now.addingTimeInterval(-600) }) != nil)
        #expect(sessions.inUseReason(for: session, running: idle, home: home, now: now, modified: { _ in now.addingTimeInterval(-7200) }) == nil)
    }

    @Test func targetsWithoutRulesAreNeverInUse() throws {
        let npm = try target("js.npm")
        let busy = RunningApps(bundleIDs: ["com.apple.dt.Xcode", "com.microsoft.VSCode"], processNames: ["launchd_sim", "codex"])
        #expect(npm.inUseReason(for: item(".npm/_npx"), running: busy, home: home, now: now) == nil)
    }

    @Test func readsRunningProcessesOnThisMac() {
        let running = RunningApps.current()
        #expect(!running.bundleIDs.isEmpty)
        #expect(running.processNames.count > 10)
    }
}

struct RealWorkTests {
    let fm = FileManager.default

    @Test func keepsFoldersGitTracksOrThatHaveTheirOwnRepo() async throws {
        let root = fm.temporaryDirectory.appending(path: "cleana-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        func make(_ path: String) throws { try fm.createDirectory(at: root.appending(path: path), withIntermediateDirectories: true) }
        func write(_ path: String, _ text: String = "x") throws { try text.write(to: root.appending(path: path), atomically: true, encoding: .utf8) }
        func git(_ args: String...) async throws { _ = try await Shell.run("/usr/bin/xcrun", ["git", "-C", root.appending(path: "app").path(percentEncoded: false)] + args) }

        try make("app/build")
        try make("app/node_modules/dep")
        try make("app/vendor/.git")            // its own checkout
        try write("app/build/committed.txt")
        try write("app/node_modules/dep/index.js")
        try write("app/.gitignore", "node_modules\n")
        try await git("init", "-q")
        try await git("add", "build", ".gitignore")
        try make("loose/node_modules")     // not a git repo at all

        let urls = ["app/build", "app/node_modules", "app/vendor", "loose/node_modules"].map { root.appending(path: $0) }
        let kept = await Scanner.withoutRealWork(urls).map { "\($0.deletingLastPathComponent().lastPathComponent)/\($0.lastPathComponent)" }
        #expect(kept == ["app/node_modules", "loose/node_modules"])
    }
}

struct VersionTests {
    let fm = FileManager.default

    /// A temp home with a `versions` folder holding these versions.
    func makeHome(_ versions: [String]) throws -> URL {
        let home = fm.temporaryDirectory.appending(path: "cleana-\(UUID().uuidString)")
        for version in versions {
            try fm.createDirectory(at: home.appending(path: "versions/\(version)"), withIntermediateDirectories: true)
        }
        try fm.createDirectory(at: home.appending(path: "bin"), withIntermediateDirectories: true)
        return home
    }

    func names(_ urls: [URL]) -> Set<String> {
        Set(urls.map(\.lastPathComponent))
    }

    func scanner(_ home: URL) -> Cleana.Scanner {
        Scanner(home: home, projects: Task { ProjectIndex() })
    }

    @Test func keepsLinkTargetAndNewest() throws {
        let home = try makeHome(["2.1.9", "2.1.10", "2.1.100", ".tmp"])
        defer { try? fm.removeItem(at: home) }
        // Like cursor-agent, the link points at a file inside the version folder.
        fm.createFile(atPath: home.appending(path: "versions/2.1.10/tool").path(percentEncoded: false), contents: Data())
        try fm.createSymbolicLink(at: home.appending(path: "bin/tool"), withDestinationURL: home.appending(path: "versions/2.1.10/tool"))

        let old = scanner(home).oldVersions(in: home.appending(path: "versions"), current: .link("bin/tool"))
        #expect(names(old) == ["2.1.9"])
    }

    @Test func offersNothingWhenTheLinkCantBeRead() throws {
        let home = try makeHome(["1.0", "2.0", "3.0"])
        defer { try? fm.removeItem(at: home) }
        let scanner = scanner(home)
        let folder = home.appending(path: "versions")
        #expect(scanner.oldVersions(in: folder, current: .link("bin/missing")).isEmpty)

        try fm.createSymbolicLink(at: home.appending(path: "bin/broken"), withDestinationURL: home.appending(path: "versions/9.0"))
        #expect(scanner.oldVersions(in: folder, current: .link("bin/broken")).isEmpty)

        // Without a launcher, only the newest is kept.
        #expect(names(scanner.oldVersions(in: folder, current: nil)) == ["1.0", "2.0"])
    }

    @Test func readsTheVersionFromAFile() throws {
        let home = try makeHome(["1.0", "2.0", "3.0"])
        defer { try? fm.removeItem(at: home) }
        let scanner = scanner(home)
        let folder = home.appending(path: "versions")
        try "1.0\n".write(to: home.appending(path: "versions/.sdk-version"), atomically: true, encoding: .utf8)
        #expect(names(scanner.oldVersions(in: folder, current: .file("versions/.sdk-version"))) == ["2.0"])

        try "../x".write(to: home.appending(path: "versions/.sdk-version"), atomically: true, encoding: .utf8)
        #expect(scanner.oldVersions(in: folder, current: .file("versions/.sdk-version")).isEmpty)
    }

    @Test func runningProgramKeepsItsVersion() throws {
        let target = try #require(Catalog.targets.first { $0.id == "ai.claudeVersions" })
        let home = URL(filePath: "/Users/dev")
        let item = ScanItem(url: home.appending(path: ".local/share/claude/versions/2.1.300"), size: 1, lastModified: nil)
        let idle = RunningApps(bundleIDs: [], processNames: [])
        #expect(target.inUseReason(for: item, running: idle, home: home, now: .now) == nil)
        let session = RunningApps(bundleIDs: [], processNames: ["claude"], executablePaths: ["/Users/dev/.local/share/claude/versions/2.1.300"])
        #expect(target.inUseReason(for: item, running: session, home: home, now: .now) == "Skipped while a running program uses it")
        let other = RunningApps(bundleIDs: [], processNames: ["claude"], executablePaths: ["/Users/dev/.local/share/claude/versions/2.1.3000"])
        #expect(target.inUseReason(for: item, running: other, home: home, now: .now) == nil)
    }
}

struct AppCacheScannerTests {
    @Test func skipsFoldersTheCatalogCleans() {
        let patterns = AppCacheScanner.coveredPatterns()
        for name in ["org.swift.swiftpm", "pnpm", "Homebrew", "JetBrains", "go-build", "Google"] {
            #expect(AppCacheScanner.isCovered(name, by: patterns), "\(name)")
        }
        for name in ["com.microsoft.VSCode.ShipIt", "BraveSoftware", "Sparkle_generate_appcast"] {
            #expect(!AppCacheScanner.isCovered(name, by: patterns), "\(name)")
        }
    }

    @Test func listsEachUncoveredFolderBigEnough() async throws {
        let home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let caches = home.appending(path: "Library/Caches")
        for name in ["com.example.big", "pnpm", "tiny"] {
            try FileManager.default.createDirectory(at: caches.appending(path: name), withIntermediateDirectories: true)
        }
        try Data(count: 2_000_000).write(to: caches.appending(path: "com.example.big/blob"))
        try Data(count: 2_000_000).write(to: caches.appending(path: "pnpm/blob"))
        try Data(count: 10).write(to: caches.appending(path: "tiny/blob"))

        let found = await AppCacheScanner.scan(home: home)
        #expect(found.items.map(\.name) == ["com.example.big"])
    }
}

struct LargeFileScannerTests {
    @Test func labelsFilesByKind() {
        #expect(LargeFileScanner.kind(of: URL(filePath: "/x/UniversalMac.ipsw")) == .restoreImage)
        #expect(LargeFileScanner.kind(of: URL(filePath: "/x/Xcode.xip")) == .installer)
        #expect(LargeFileScanner.kind(of: URL(filePath: "/x/Linux.utm")) == .virtualMachine)
        #expect(LargeFileScanner.kind(of: URL(filePath: "/x/clip.mov")) == .video)
        #expect(LargeFileScanner.kind(of: URL(filePath: "/x/backup.zip")) == .archive)
        #expect(LargeFileScanner.kind(of: URL(filePath: "/x/data.bin")) == .other)
    }

    @Test func findsBigFilesAndSkipsBuildFolders() async throws {
        let home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let fm = FileManager.default
        for folder in ["Downloads", "Documents/app/node_modules/pkg", "Documents/Lib.photoslibrary", "Movies/Linux.utm/Data", "Desktop/.hidden"] {
            try fm.createDirectory(at: home.appending(path: folder), withIntermediateDirectories: true)
        }
        let big = Data(count: 200_000)
        try big.write(to: home.appending(path: "Downloads/Xcode.xip"))
        try Data(count: 10).write(to: home.appending(path: "Downloads/small.txt"))
        try big.write(to: home.appending(path: "Documents/app/node_modules/pkg/blob"))
        try big.write(to: home.appending(path: "Documents/Lib.photoslibrary/photo"))
        try big.write(to: home.appending(path: "Movies/Linux.utm/Data/disk.img"))
        try big.write(to: home.appending(path: "Desktop/.hidden/blob"))

        let found = await LargeFileScanner.scan(home: home, minimumSize: 100_000)
        #expect(Set(found.items.map(\.name)) == ["Xcode.xip", "Linux.utm"])
        #expect(found.items.first { $0.name == "Xcode.xip" }?.detail == "Installer · Downloads")
    }
}

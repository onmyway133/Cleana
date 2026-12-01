import Foundation
import Testing
@testable import Cleana

struct WorktreeParseTests {
    @Test func readsEveryField() {
        let text = """
        worktree /Users/dev/App
        HEAD 1111111
        branch refs/heads/main

        worktree /Users/dev/App/.claude/worktrees/silly-leavitt
        HEAD 2222222
        branch refs/heads/worktree-silly-leavitt
        locked claude session silly-leavitt (pid 42)

        worktree /Users/dev/.codex/worktrees/ab12/App
        HEAD 3333333
        detached
        locked

        worktree /private/tmp/gone
        HEAD 4444444
        detached
        prunable gitdir file points to non-existent location

        """
        let entries = WorktreeScanner.parse(text)
        #expect(entries.count == 4)
        #expect(entries[0] == .init(path: "/Users/dev/App", head: "1111111", branch: "main"))
        #expect(entries[1].branch == "worktree-silly-leavitt")
        #expect(entries[1].isLocked && entries[1].lockReason == "claude session silly-leavitt (pid 42)")
        #expect(entries[2].branch == nil && entries[2].isLocked && entries[2].lockReason == nil)
        #expect(entries[3].isPrunable && !entries[3].isLocked)
    }

    @Test func tagsAgents() {
        #expect(Worktree.Agent(path: "/Users/dev/App/.claude/worktrees/agent-abd5ec", branch: nil) == .claude)
        #expect(Worktree.Agent(path: "/Users/dev/wt", branch: "claude/happy-grothendieck") == .claude)
        #expect(Worktree.Agent(path: "/Users/dev/.codex/worktrees/ab12/App", branch: nil) == .codex)
        #expect(Worktree.Agent(path: "/Users/dev/conductor/workspaces/App/rome", branch: "rome") == .conductor)
        #expect(Worktree.Agent(path: "/Users/dev/App-feature", branch: "feature") == nil)
    }

    @Test func matchesDerivedDataOnlyInsideTheWorktree() {
        let worktree = URL(filePath: "/Users/dev/App/.claude/worktrees/wt")
        #expect(WorktreeScanner.isInside(URL(filePath: "/Users/dev/App/.claude/worktrees/wt/App.xcodeproj"), worktree))
        #expect(!WorktreeScanner.isInside(URL(filePath: "/Users/dev/App/.claude/worktrees/wt2/App.xcodeproj"), worktree))
        #expect(!WorktreeScanner.isInside(URL(filePath: "/Users/dev/App/App.xcodeproj"), worktree))
    }
}

/// Temporary repositories made with the real git, removed when the test ends.
final class GitSandbox {
    let root: URL
    let repo: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "cleana-git-\(UUID().uuidString)").resolvingSymlinksInPath()
        repo = root.appending(path: "repo")
        try FileManager.default.createDirectory(at: repo, withIntermediateDirectories: true)
        try git(["init", "-q", "-b", "main"])
        try commit("first")
    }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    @discardableResult
    func git(_ arguments: [String], in folder: URL? = nil) throws -> String {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/git")
        process.arguments = ["-C", (folder ?? repo).path(percentEncoded: false)] + arguments
        process.environment = ProcessInfo.processInfo.environment.merging([
            "GIT_AUTHOR_NAME": "Test", "GIT_AUTHOR_EMAIL": "test@example.com",
            "GIT_COMMITTER_NAME": "Test", "GIT_COMMITTER_EMAIL": "test@example.com",
        ]) { $1 }
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw Shell.Failure(status: process.terminationStatus) }
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func write(_ name: String, _ text: String, in folder: URL? = nil) throws {
        try text.write(to: (folder ?? repo).appending(path: name), atomically: true, encoding: .utf8)
    }

    func commit(_ message: String, file: String? = nil, in folder: URL? = nil) throws {
        try write(file ?? "\(message).txt", message, in: folder)
        try git(["add", "-A"], in: folder)
        try git(["commit", "-q", "-m", message], in: folder)
    }

    /// Adds a worktree at `root/<name>` on a new branch `<name>`.
    func addWorktree(_ name: String) throws -> URL {
        let url = root.appending(path: name)
        try git(["worktree", "add", "-q", "-b", name, url.path(percentEncoded: false)])
        return url
    }
}

@Suite(.serialized)
struct WorktreeScannerTests {
    @Test func findsLinkedWorktreesFromTheRepoAndFromAWorktree() async throws {
        let sandbox = try GitSandbox()
        let feature = try sandbox.addWorktree("feature")
        try sandbox.write("big.bin", String(repeating: "x", count: 50_000), in: feature)

        let fromRepo = WorktreeScanner.repositories(in: [sandbox.root])
        #expect(fromRepo.map(\.lastPathComponent) == [".git"])
        let fromWorktree = WorktreeScanner.repositories(in: [feature])
        #expect(fromWorktree == fromRepo)

        let worktrees = await WorktreeScanner.find(roots: [sandbox.root], home: sandbox.root)
        #expect(worktrees.count == 1)
        let found = try #require(worktrees.first)
        #expect(found.url.standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/") == feature.path(percentEncoded: false).trimmingSuffix("/"))
        #expect(found.branch == "feature")
        #expect(found.repo?.standardizedFileURL == sandbox.repo.standardizedFileURL)
        #expect(found.size >= 50_000)
    }
}

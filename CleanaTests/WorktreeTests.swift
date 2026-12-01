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

@Suite(.serialized)
struct WorktreeStatusTests {
    /// A repository with a bare `origin`, its default branch pushed and `origin/HEAD` set.
    func makeSandbox() throws -> GitSandbox {
        let sandbox = try GitSandbox()
        let origin = sandbox.root.appending(path: "origin.git")
        try sandbox.git(["init", "-q", "--bare", "-b", "main", origin.path(percentEncoded: false)], in: sandbox.root)
        try sandbox.git(["remote", "add", "origin", origin.path(percentEncoded: false)])
        try sandbox.git(["push", "-q", "-u", "origin", "main"])
        try sandbox.git(["remote", "set-head", "origin", "main"])
        return sandbox
    }

    func statuses(_ sandbox: GitSandbox) async -> [String: WorktreeStatus] {
        let worktrees = await WorktreeScanner.find(roots: [sandbox.repo], home: sandbox.root)
        let checker = WorktreeChecker(gh: nil)
        let found = await checker.statuses(of: worktrees)
        return Dictionary(uniqueKeysWithValues: found.map { ($0.0.url.standardizedFileURL.path(percentEncoded: false).trimmingSuffix("/").split(separator: "/").last.map(String.init) ?? "", $0.1) })
    }

    @Test func tellsMergedFromWorkInProgress() async throws {
        let sandbox = try makeSandbox()

        // Merged with a merge commit.
        let merged = try sandbox.addWorktree("merged")
        try sandbox.commit("merged-work", in: merged)
        // Merged by rebase: the same change, committed again on main.
        let rebased = try sandbox.addWorktree("rebased")
        try sandbox.commit("rebased-work", in: rebased)
        // Squash merged: two commits landed as one.
        let squashed = try sandbox.addWorktree("squashed")
        try sandbox.commit("squash-one", in: squashed)
        try sandbox.commit("squash-two", in: squashed)
        // Pushed but not merged, like an open pull request.
        let open = try sandbox.addWorktree("open")
        try sandbox.commit("open-work", in: open)
        try sandbox.git(["push", "-q", "-u", "origin", "open"], in: open)
        // Committed but never pushed.
        let local = try sandbox.addWorktree("local")
        try sandbox.commit("local-work", in: local)
        // Untracked file.
        let dirty = try sandbox.addWorktree("dirty")
        try sandbox.write("notes.txt", "draft", in: dirty)
        // Opened and left.
        _ = try sandbox.addWorktree("untouched")
        // Locked by a live process, and by one that ended.
        let locked = try sandbox.addWorktree("locked")
        try sandbox.git(["worktree", "lock", "--reason", "claude session locked (pid \(getpid()))", locked.path(percentEncoded: false)])
        let stale = try sandbox.addWorktree("stale")
        try sandbox.git(["worktree", "lock", "--reason", "claude session stale (pid 999999)", stale.path(percentEncoded: false)])
        // Folder deleted by hand.
        let gone = try sandbox.addWorktree("gone")
        try FileManager.default.removeItem(at: gone)

        try sandbox.git(["merge", "-q", "--no-ff", "-m", "Merge merged", "merged"])
        try sandbox.commit("rebased-work")
        try sandbox.git(["merge", "-q", "--squash", "squashed"])
        try sandbox.git(["commit", "-q", "-m", "Squashed"])
        try sandbox.git(["push", "-q", "origin", "main"])

        let found = await statuses(sandbox)
        #expect(found["merged"] == .merged(pullRequest: nil))
        #expect(found["rebased"] == .merged(pullRequest: nil))
        #expect(found["squashed"] == .merged(pullRequest: nil))
        #expect(found["open"] == .notMerged)
        #expect(found["local"] == .unpushed(1))
        #expect(found["dirty"] == .changes)
        #expect(found["untouched"] == .nothingNew)
        #expect(found["locked"] == .locked(reason: "claude session locked (pid \(getpid()))"))
        #expect(found["stale"] == .nothingNew)
        #expect(found["gone"] == .missing)
    }

    @Test func commitsAfterTheMergeAreNotMerged() async throws {
        let sandbox = try makeSandbox()
        let later = try sandbox.addWorktree("later")
        try sandbox.commit("first-work", in: later)
        try sandbox.git(["merge", "-q", "--no-ff", "-m", "Merge later", "later"])
        try sandbox.git(["push", "-q", "origin", "main"])
        try sandbox.commit("after-merge", in: later)

        let found = await statuses(sandbox)
        #expect(found["later"] == .unpushed(1))
    }

    @Test func blocksOnlyRiskyStatuses() {
        #expect(WorktreeStatus.merged(pullRequest: 9585).title == "#9585 merged")
        #expect(WorktreeStatus.merged(pullRequest: nil).isPreselected)
        #expect(WorktreeStatus.missing.isPreselected)
        #expect(!WorktreeStatus.notMerged.isPreselected && WorktreeStatus.notMerged.blockedReason == nil)
        #expect(WorktreeStatus.changes.blockedReason != nil)
        #expect(WorktreeStatus.unpushed(2).blockedReason != nil)
        #expect(WorktreeStatus.locked(reason: nil).blockedReason != nil)
    }
}

@Suite(.serialized)
struct WorktreeRemoverTests {
    func gitDir(_ sandbox: GitSandbox) -> URL { sandbox.repo.appending(path: ".git").standardizedFileURL }

    func head(_ sandbox: GitSandbox, _ worktree: URL) throws -> String {
        try sandbox.git(["rev-parse", "HEAD"], in: worktree)
    }

    @Test func trashesTheFolderAndDerivedDataThenPrunesAndKeepsTheBranch() async throws {
        let sandbox = try GitSandbox()
        let worktree = try sandbox.addWorktree("done")
        let derivedData = sandbox.root.appending(path: "DerivedData/App-abc")
        try FileManager.default.createDirectory(at: derivedData, withIntermediateDirectories: true)

        try await WorktreeRemover(home: sandbox.root).remove(worktree, gitDir: gitDir(sandbox), head: head(sandbox, worktree), derivedData: [derivedData])

        #expect(!FileManager.default.fileExists(atPath: worktree.path(percentEncoded: false)))
        #expect(!FileManager.default.fileExists(atPath: derivedData.path(percentEncoded: false)))
        #expect(try !sandbox.git(["worktree", "list"]).contains("/done"))
        #expect(try sandbox.git(["branch", "--list", "done"]).contains("done"))
    }

    @Test func skipsAWorktreeThatChangedSinceTheScan() async throws {
        let sandbox = try GitSandbox()
        let dirty = try sandbox.addWorktree("dirty")
        let dirtyHead = try head(sandbox, dirty)
        try sandbox.write("notes.txt", "new", in: dirty)
        await #expect(throws: WorktreeRemover.Failure.self) {
            try await WorktreeRemover(home: sandbox.root).remove(dirty, gitDir: gitDir(sandbox), head: dirtyHead, derivedData: [])
        }
        #expect(FileManager.default.fileExists(atPath: dirty.path(percentEncoded: false)))

        let moved = try sandbox.addWorktree("moved")
        let movedHead = try head(sandbox, moved)
        try sandbox.commit("later", in: moved)
        await #expect(throws: WorktreeRemover.Failure.self) {
            try await WorktreeRemover(home: sandbox.root).remove(moved, gitDir: gitDir(sandbox), head: movedHead, derivedData: [])
        }
        #expect(FileManager.default.fileExists(atPath: moved.path(percentEncoded: false)))
    }

    @Test func unlocksStaleLocksAndPrunesMissingFolders() async throws {
        let sandbox = try GitSandbox()
        let stale = try sandbox.addWorktree("stale")
        try sandbox.git(["worktree", "lock", "--reason", "claude session stale (pid 999999)", stale.path(percentEncoded: false)])
        try await WorktreeRemover(home: sandbox.root).remove(stale, gitDir: gitDir(sandbox), head: head(sandbox, stale), derivedData: [])
        #expect(try !sandbox.git(["worktree", "list"]).contains("/stale"))

        let gone = try sandbox.addWorktree("gone")
        let goneHead = try head(sandbox, gone)
        try FileManager.default.removeItem(at: gone)
        try await WorktreeRemover(home: sandbox.root).remove(gone, gitDir: gitDir(sandbox), head: goneHead, derivedData: [])
        #expect(try !sandbox.git(["worktree", "list"]).contains("/gone"))
    }
}

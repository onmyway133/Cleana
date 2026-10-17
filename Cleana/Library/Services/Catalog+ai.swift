import Foundation

nonisolated extension Catalog {
    static let ai: [CleanTarget] = [
        CleanTarget(
            id: "ai.claudeSessions", category: .claude,
            title: "Claude Code Sessions", subtitle: "Transcripts older than 30 days, memory is kept",
            symbol: .textBubbleFill,
            source: .grandchildren([".claude/projects"], excluding: ["memory"]),
            preselect: .staleAfter(days: 30),
            inUse: [.recentlyWritten(minutes: 60)]
        ),
        CleanTarget(
            id: "ai.claudeScratch", category: .claude,
            title: "Claude Code Scratch", subtitle: "Debug logs, shell snapshots, image and tool caches",
            symbol: .appleTerminalFill,
            source: .contents([
                ".claude/debug", ".claude/shell-snapshots", ".claude/session-env", ".claude/todos",
                ".claude/statsig", ".claude/logs", ".claude/cache", ".claude/image-cache",
            ]),
            // Claude Code clears these itself after 30 days by default (cleanupPeriodDays).
            preselect: .staleAfter(days: 30),
            inUse: [.recentlyWritten(minutes: 60)]
        ),
        CleanTarget(
            id: "ai.claudeCheckpoints", category: .claude,
            title: "Claude Code Checkpoints and Pastes", subtitle: "Removing them stops rewind and loses pasted text in old sessions",
            symbol: .arrowUturnBackwardCircleFill,
            source: .contents([".claude/file-history", ".claude/paste-cache"]),
            preselect: .none,
            inUse: [.recentlyWritten(minutes: 60)]
        ),
        CleanTarget(
            id: "ai.claudeVersions", category: .claude,
            title: "Old Claude Code Versions", subtitle: "Keeps the version in use and the newest",
            symbol: .clockArrowCirclepath,
            source: .versions([".local/share/claude/versions"], current: .link(".local/bin/claude")),
            // Open sessions keep running the build they started with.
            inUse: [.runningExecutable]
        ),
        CleanTarget(
            id: "ai.claudeDesktopVersions", category: .claude,
            title: "Claude App's Old Claude Code", subtitle: "Copies bundled by the Claude app, keeps the one in use",
            symbol: .clockArrowCirclepath,
            source: .versions(
                ["Library/Application Support/Claude/claude-code", "Library/Application Support/Claude/claude-code-vm"],
                current: .file("Library/Application Support/Claude/claude-code-vm/.sdk-version")
            ),
            inUse: [.claudeApp, .runningExecutable]
        ),
        CleanTarget(
            id: "ai.cursorAgentVersions", category: .aiAgents,
            title: "Old Cursor Agent Versions", subtitle: "Keeps the version in use and the newest",
            symbol: .clockArrowCirclepath,
            source: .versions([".local/share/cursor-agent/versions"], current: .link(".local/bin/cursor-agent")),
            inUse: [.runningExecutable]
        ),
        CleanTarget(
            id: "ai.copilotVersions", category: .aiAgents,
            title: "Old Copilot CLI Versions", subtitle: "Downloaded updates, keeps the newest",
            symbol: .clockArrowCirclepath,
            source: .versions(["Library/Caches/copilot/pkg/darwin-arm64", "Library/Caches/copilot/pkg/darwin-x64"]),
            // The launcher is a plain binary, so the version in use is unknown while Copilot runs.
            inUse: [.app(name: "Copilot", processes: ["copilot"]), .runningExecutable]
        ),
        CleanTarget(
            id: "ai.codexLogs", category: .codex,
            title: "Codex Logs and Caches", subtitle: "Config, history and memories are kept",
            symbol: .textDocumentFill,
            source: .paths([".codex/log", ".codex/cache"]),
            inUse: [.app(name: "Codex", processes: ["codex"])]
        ),
        CleanTarget(
            id: "ai.agentLogs", category: .aiModels,
            title: "Ollama and Copilot Logs", subtitle: "Models and config are kept",
            symbol: .textDocumentFill,
            source: .paths([".ollama/logs", ".copilot/logs"])
        ),
        CleanTarget(
            id: "ai.codexSessions", category: .codex,
            title: "Codex Sessions", subtitle: "Transcripts by month, review before removing",
            symbol: .bubbleLeftAndBubbleRightFill,
            source: .grandchildren([".codex/sessions"]),
            preselect: .none,
            inUse: [.recentlyWritten(minutes: 60)]
        ),
        CleanTarget(
            id: "ai.geminiSessions", category: .aiAgents,
            title: "Gemini CLI Sessions", subtitle: "Chats by project, review before removing",
            symbol: .bubbleLeftAndBubbleRightFill,
            source: .contents([".gemini/tmp"], excluding: ["bin"]),
            preselect: .none,
            inUse: [.recentlyWritten(minutes: 60)]
        ),
        CleanTarget(
            id: "ai.editorCaches", category: .editors,
            title: "Editor Caches", subtitle: "VS Code and Cursor caches and logs, settings are kept",
            symbol: .chevronLeftForwardslashChevronRight,
            source: .paths(["Code", "Cursor"].flatMap { app in
                ["Cache", "CachedData", "CachedExtensionVSIXs", "Code Cache", "GPUCache", "logs"]
                    .map { "Library/Application Support/\(app)/\($0)" }
            }),
            inUse: [
                .app(name: "VS Code", bundleIDs: ["com.microsoft.VSCode"], folder: "Library/Application Support/Code"),
                .app(name: "Cursor", bundleIDs: ["com.todesktop.230313mzl4w4u92"], folder: "Library/Application Support/Cursor"),
            ]
        ),
        CleanTarget(
            id: "ai.claudeAppCaches", category: .claude,
            title: "Claude App Caches", subtitle: "Web caches the Claude app rebuilds, chats and sessions are kept",
            symbol: .archiveboxFill,
            source: .paths(
                ["Cache", "Code Cache", "GPUCache", "DawnGraphiteCache", "DawnWebGPUCache", "GraphiteDawnCache"]
                    .map { "Library/Application Support/Claude/\($0)" }
                    + ["Library/Caches/com.anthropic.claudefordesktop"]
            ),
            inUse: [.claudeApp]
        ),
        CleanTarget(
            id: "ai.codexAppCaches", category: .codex,
            title: "Codex App Caches", subtitle: "Web caches the Codex app rebuilds, sign-in and settings are kept",
            symbol: .archiveboxFill,
            source: .paths(["Library/Caches/Codex/Default/Cache", "Library/Caches/Codex/Default/Code Cache"]),
            inUse: [.codexApp]
        ),
        CleanTarget(
            id: "ai.codexCrashReports", category: .codex,
            title: "Codex App Crash Reports", subtitle: "Unsent crash reports older than 30 days",
            symbol: .exclamationmarkTriangleFill,
            source: .contents(["Library/Application Support/Codex/Crashpad/pending"]),
            preselect: .staleAfter(days: 30),
            inUse: [.codexApp]
        ),
        CleanTarget(
            id: "ai.zedCaches", category: .editors,
            title: "Zed Caches", subtitle: "Caches Zed rebuilds, workspaces and agent threads are kept",
            symbol: .archiveboxFill,
            source: .paths(["Library/Caches/Zed"]),
            inUse: [.zed]
        ),
        CleanTarget(
            id: "ai.zedDownloads", category: .editors,
            title: "Zed Language Servers", subtitle: "Language servers and Node that Zed downloads again when needed",
            symbol: .arrowDownCircleFill,
            source: .paths(["Library/Application Support/Zed/languages", "Library/Application Support/Zed/node"]),
            preselect: .none,
            inUse: [.zed]
        ),
        CleanTarget(
            id: "ai.agentCaches", category: .aiAgents,
            title: "opencode and ChatGPT Caches", subtitle: "Caches rebuilt on next launch, sessions are kept",
            symbol: .archiveboxFill,
            source: .paths([".cache/opencode", "Library/Caches/com.openai.chat"]),
            inUse: [
                .app(name: "opencode", processes: ["opencode"], folder: ".cache/opencode"),
                .app(name: "ChatGPT", bundleIDs: ["com.openai.chat"], folder: "Library/Caches/com.openai.chat"),
            ]
        ),
        CleanTarget(
            id: "ai.huggingFace", category: .aiModels,
            title: "Hugging Face Models", subtitle: "Downloaded models, large to fetch again",
            symbol: .brain,
            source: .contents([".cache/huggingface/hub"]),
            preselect: .none
        ),
        CleanTarget(
            id: "ai.lmStudio", category: .aiModels,
            title: "LM Studio Models", subtitle: "Downloaded local models, large to fetch again",
            symbol: .cpuFill,
            source: .grandchildren([".lmstudio/models", ".cache/lm-studio/models"]),
            preselect: .none
        ),
    ]
}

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
            title: "Claude Code Scratch", subtitle: "Checkpoints, debug logs, snapshots, paste and image caches",
            symbol: .appleTerminalFill,
            source: .contents([
                ".claude/file-history", ".claude/debug", ".claude/paste-cache", ".claude/shell-snapshots",
                ".claude/session-env", ".claude/todos", ".claude/statsig", ".claude/logs", ".claude/cache",
                ".claude/image-cache",
            ]),
            preselect: .staleAfter(days: 7),
            inUse: [.recentlyWritten(minutes: 60)]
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

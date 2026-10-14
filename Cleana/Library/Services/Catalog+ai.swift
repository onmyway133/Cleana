import Foundation

nonisolated extension Catalog {
    static let ai: [CleanTarget] = [
        CleanTarget(
            id: "ai.claudeSessions", category: .ai,
            title: "Claude Code Sessions", subtitle: "Transcripts older than 30 days, memory is kept",
            symbol: .textBubbleFill,
            source: .grandchildren([".claude/projects"], excluding: ["memory"]),
            preselect: .staleAfter(days: 30)
        ),
        CleanTarget(
            id: "ai.claudeScratch", category: .ai,
            title: "Claude Code Scratch", subtitle: "Checkpoints, debug logs, snapshots, paste and image caches",
            symbol: .appleTerminalFill,
            source: .contents([
                ".claude/file-history", ".claude/debug", ".claude/paste-cache", ".claude/shell-snapshots",
                ".claude/session-env", ".claude/todos", ".claude/statsig", ".claude/logs", ".claude/cache",
                ".claude/image-cache",
            ]),
            preselect: .staleAfter(days: 7)
        ),
        CleanTarget(
            id: "ai.agentLogs", category: .ai,
            title: "Agent Logs and Caches", subtitle: "Codex, Copilot CLI and Ollama logs, config and history are kept",
            symbol: .textDocumentFill,
            source: .paths([".codex/log", ".codex/cache", ".copilot/logs", ".ollama/logs"])
        ),
        CleanTarget(
            id: "ai.codexSessions", category: .ai,
            title: "Codex Sessions", subtitle: "Transcripts by month, review before removing",
            symbol: .bubbleLeftAndBubbleRightFill,
            source: .grandchildren([".codex/sessions"]),
            preselect: .none
        ),
        CleanTarget(
            id: "ai.editorCaches", category: .ai,
            title: "Editor Caches", subtitle: "VS Code and Cursor caches and logs, settings are kept",
            symbol: .chevronLeftForwardslashChevronRight,
            source: .paths(["Code", "Cursor"].flatMap { app in
                ["Cache", "CachedData", "CachedExtensionVSIXs", "Code Cache", "GPUCache", "logs"]
                    .map { "Library/Application Support/\(app)/\($0)" }
            })
        ),
        CleanTarget(
            id: "ai.huggingFace", category: .ai,
            title: "Hugging Face Models", subtitle: "Downloaded models, large to fetch again",
            symbol: .brain,
            source: .contents([".cache/huggingface/hub"]),
            preselect: .none
        ),
        CleanTarget(
            id: "ai.lmStudio", category: .ai,
            title: "LM Studio Models", subtitle: "Downloaded local models, large to fetch again",
            symbol: .cpuFill,
            source: .grandchildren([".lmstudio/models", ".cache/lm-studio/models"]),
            preselect: .none
        ),
    ]
}

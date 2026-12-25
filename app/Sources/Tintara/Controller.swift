import AppKit
import TintaraCore

struct AppRow: Sendable {
    let id, name: String
    let status: Status
}

struct Snapshot: Sendable {
    var rows: [AppRow]
    var current: ThemeGroup?
    var undoCount: Int
    var canRestore: Bool
    var managed: Set<String> = []
    var pinned: [String: Appearance] = [:]
}

/// 所有读写在此串行执行，菜单不会因配置服务启动而卡住。
actor Controller {
    private let engine: Engine

    init(sandbox: Sandbox, folders: Folders) throws {
        engine = try Engine(sandbox: sandbox, adapters: [
            CodexAdapter(folder: folders.codex ?? sandbox.root.appending(path: "codex"), launchedAt: {
                // 取不到启动时间时按“早已运行”处理，宁可多提示一次重启。
                NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.codex").first.map { $0.launchDate ?? .distantPast }
            }),
            ClaudeAdapter(sandbox: sandbox),
            ZedAdapter(folder: folders.zed ?? sandbox.root.appending(path: "zed"), isRunning: { Self.isRunning("dev.zed.Zed") }),
            WarpAdapter(folder: folders.warp ?? sandbox.root.appending(path: "warp"), isRunning: { Self.isRunning("dev.warp.Warp-Stable") }),
            VSCodeAdapter(folder: folders.vscode ?? sandbox.root.appending(path: "vscode"), isRunning: { Self.isRunning("com.microsoft.VSCode") }),
        ])
    }

    private static func isRunning(_ bundle: String) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundle).isEmpty
    }

    func snapshot() -> Snapshot {
        Snapshot(
            rows: engine.adapters.map { AppRow(id: $0.id, name: $0.name, status: engine.status(of: $0)) },
            current: engine.current, undoCount: engine.undoCount, canRestore: engine.canRestore, managed: engine.managed, pinned: engine.pinned)
    }

    func apply(_ group: ThemeGroup, to ids: Set<String>, force: Bool = false) -> [String: Outcome] {
        engine.apply(group, to: ids, force: force)
    }
    func follow(_ ids: Set<String>) -> [String: Outcome] { engine.follow(ids) }
    func undo() -> [String: Outcome] { engine.undo() }
    func restore(_ ids: Set<String>) -> [String: Outcome] { engine.restore(ids) }
}

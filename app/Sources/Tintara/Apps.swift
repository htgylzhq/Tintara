import AppKit
import TintaraCore

/// 各应用的配置目录。nil 表示只写数据目录，用于隔离测试。
struct Folders: Sendable {
    var codex, zed, warp, vscode: URL?

    static var real: Folders {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return Folders(
            codex: home.appending(path: ".codex"), zed: home.appending(path: ".config/zed"),
            warp: home.appending(path: ".warp"), vscode: home.appending(path: "Library/Application Support/Code/User"))
    }
}

/// 首次设置时要告诉用户的事：会改哪里、何时生效。
struct AppInfo: Sendable, Identifiable {
    let id, name, bundle, changes, effect: String

    static var all: [AppInfo] { [
        AppInfo(id: "codex", name: "Codex", bundle: "com.openai.codex",
                changes: L.codexChanges, effect: L.codexEffect),
        AppInfo(id: "claude", name: "Claude Code", bundle: "com.anthropic.claudefordesktop",
                changes: L.claudeChanges, effect: L.immediate),
        AppInfo(id: "zed", name: "Zed", bundle: "dev.zed.Zed",
                changes: L.zedChanges, effect: L.immediate),
        AppInfo(id: "warp", name: "Warp", bundle: "dev.warp.Warp-Stable",
                changes: L.warpChanges, effect: L.immediateSynced),
        AppInfo(id: "vscode", name: "VS Code", bundle: "com.microsoft.VSCode",
                changes: L.vscodeChanges, effect: L.immediateSynced),
    ] }

    /// 不能接入的原因，nil 表示可以接入。只读检查。
    @MainActor func obstacle() -> String? {
        guard NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) != nil else { return L.notInstalled }
        if id == "claude", !Self.hasClaudeMod(home: FileManager.default.homeDirectoryForCurrentUser) { return L.modMissing }
        return nil
    }

    /// Claude Code 自己的安装清单里有没有联动模组。
    static func hasClaudeMod(home: URL) -> Bool {
        struct Installed: Decodable { let plugins: [String: Ignored] }
        struct Ignored: Decodable { init(from _: any Decoder) {} }
        guard let data = try? Data(contentsOf: home.appending(path: ".claude/plugins/installed_plugins.json")),
              let installed = try? JSONDecoder().decode(Installed.self, from: data) else { return false }
        return installed.plugins.keys.contains { $0.hasPrefix("tintara@") }
    }

    @MainActor func version() -> String? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle)
            .flatMap(Bundle.init(url:))?.infoDictionary?["CFBundleShortVersionString"] as? String
    }
}

import Foundation
import Testing
@testable import TintaraCore

/// 手动用：TINTARA_LIVE_APP 为 zed、codex 或 warp，对 TINTARA_LIVE_CONFIG 目录执行一次操作，记录写入 TINTARA_LIVE_DATA。
private let live = ProcessInfo.processInfo.environment

@Test(.enabled(if: live["TINTARA_LIVE_APP"] != nil))
func 对指定配置执行一次操作() throws {
    let folder = URL(filePath: try #require(live["TINTARA_LIVE_CONFIG"]))
    // 真实配置必须额外声明，避免实验误写。
    try #require(!isRealConfig(folder, home: .homeDirectory) || live["TINTARA_LIVE_REAL"] == "1")
    let sandbox = try Sandbox.create(at: URL(filePath: try #require(live["TINTARA_LIVE_DATA"])))
    let adapter: any Adapter = switch live["TINTARA_LIVE_APP"] {
    case "codex": CodexAdapter(folder: folder, launchedAt: { .distantPast })
    case "vscode": VSCodeAdapter(folder: folder, isRunning: { true })
    case "warp": WarpAdapter(folder: folder, isRunning: { true })
    default: ZedAdapter(folder: folder, isRunning: { true })
    }
    let engine = try Engine(sandbox: sandbox, adapters: [adapter])
    let action = live["TINTARA_LIVE_ACTION"]
    let appearance = live["TINTARA_LIVE_APPEARANCE"].flatMap(Appearance.init) ?? .system
    let selection = Selection(ThemeGroup.all.first { $0.id == action } ?? .reading, appearance)
    let result = action == "restore" ? engine.restore([adapter.id]) : engine.apply(selection, to: [adapter.id])
    print("LIVE", adapter.id, action ?? "", result, engine.status(of: adapter))
    #expect([.written, .unchanged].contains(result[adapter.id]))
}

/// 目录本身或任何一个写入目标与真实配置是同一个就算。两边都要解析链接，dotfiles 常把其中一处做成链接。
private func isRealConfig(_ folder: URL, home: URL) -> Bool {
    let configs = [
        ".config/zed": ["settings.json", "themes", "themes/tintara.json"],
        ".codex": ["config.toml"],
        ".warp": ["settings.toml", "themes"] + WarpTheme.files.map { "themes/\($0.name)" },
        "Library/Application Support/Code/User": ["settings.json"],
    ]
    return configs.contains { path, targets in
        let real = home.appending(path: path)
        return isSame(folder, real) || targets.contains { isSame(folder.appending(path: $0), real.appending(path: $0)) }
    }
}

private func isSame(_ first: URL, _ second: URL) -> Bool {
    let first = first.resolvingSymlinksInPath(), second = second.resolvingSymlinksInPath()
    if first.path == second.path { return true }
    // 大小写不同的路径也可能指向同一个文件。
    func identity(_ url: URL) -> (any NSObjectProtocol)? { try? url.resourceValues(forKeys: [.fileResourceIdentifierKey]).fileResourceIdentifier }
    guard let first = identity(first), let second = identity(second) else { return false }
    return first.isEqual(second)
}

@Test func 链接到别处的真实配置也能识别() throws {
    let files = FileManager.default, root = files.temporaryDirectory.appending(path: "tintara-\(UUID().uuidString)")
    defer { try? files.removeItem(at: root) }
    let home = root.appending(path: "home"), dotfiles = root.appending(path: "dotfiles")
    for path in [home.appending(path: ".config"), home.appending(path: ".codex"), dotfiles.appending(path: "zed"), dotfiles.appending(path: "codex"), root.appending(path: "copy")] {
        try files.createDirectory(at: path, withIntermediateDirectories: true)
    }
    // 整个目录是链接，和只有设置文件是链接。
    try files.createSymbolicLink(at: home.appending(path: ".config/zed"), withDestinationURL: dotfiles.appending(path: "zed"))
    try Data().write(to: dotfiles.appending(path: "codex/config.toml"))
    try files.createSymbolicLink(at: home.appending(path: ".codex/config.toml"), withDestinationURL: dotfiles.appending(path: "codex/config.toml"))
    for path in [home.appending(path: ".config/zed"), dotfiles.appending(path: "zed"), home.appending(path: ".codex"), dotfiles.appending(path: "codex"), home.appending(path: ".warp")] {
        #expect(isRealConfig(path, home: home), "\(path.path)")
    }
    #expect(!isRealConfig(root.appending(path: "copy"), home: home))
    // 副本里的主题目录或主题文件指向真实配置，写入同样会落到那里。
    try files.createDirectory(at: dotfiles.appending(path: "zed/themes"), withIntermediateDirectories: true)
    try Data().write(to: dotfiles.appending(path: "zed/themes/tintara.json"))
    try files.createSymbolicLink(at: root.appending(path: "copy/themes"), withDestinationURL: dotfiles.appending(path: "zed/themes"))
    #expect(isRealConfig(root.appending(path: "copy"), home: home))
    try files.createDirectory(at: root.appending(path: "copy2/themes"), withIntermediateDirectories: true)
    #expect(!isRealConfig(root.appending(path: "copy2"), home: home))
    try files.createSymbolicLink(at: root.appending(path: "copy2/themes/tintara.json"), withDestinationURL: dotfiles.appending(path: "zed/themes/tintara.json"))
    #expect(isRealConfig(root.appending(path: "copy2"), home: home))
}

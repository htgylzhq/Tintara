import Foundation
import Testing
@testable import TintaraCore

/// 0.4 可以把应用固定为深色。这里写出它当时写的值。
private struct Pinned: Adapter {
    let inner: any Adapter
    var id: String { inner.id }
    var name: String { inner.name }
    var recordKey: String { inner.recordKey }
    func read() throws -> Fields { try inner.read() }
    func edits(to fields: Fields, from expected: Fields) throws -> [Edit] { try inner.edits(to: fields, from: expected) }
    func status(writtenAt: Date?) -> Status { inner.status(writtenAt: writtenAt) }
    func target(for group: ThemeGroup) throws -> Fields {
        var fields = try inner.target(for: group)
        switch id {
        case "claude": fields["mode"] = "dark"
        case "codex": fields["desktop.appearanceTheme"] = "dark"
        case "vscode":
            fields["workbench.colorTheme"] = "\"Dark Modern\""
            fields["window.autoDetectColorScheme"] = "false"
        case "warp":
            let folder = (inner as! WarpAdapter).folder.path
            fields["theme"] = "{ custom = { name = \"Tintara \(group.id) dark\", path = \"\(folder)/themes/tintara-\(group.id)-dark.yaml\" } }"
            fields["system_theme"] = "false"
        default:
            fields["settings.theme"] = "{ \"mode\": \"dark\", \"light\": \"Tintara Light (Fixed)\", \"dark\": \"Tintara Dark (Fixed)\" }"
        }
        return fields
    }
}

private let settings = [
    "codex": ("codex/config.toml", "[desktop]\nappearanceTheme = \"light\"\n"), "zed": ("zed/settings.json", "{\n  \"theme\": \"One Light\"\n}\n"),
    "warp": ("warp/settings.toml", "[appearance.themes]\ntheme = \"mine\"\n"), "vscode": ("vscode/settings.json", "{\n  \"a\": 1\n}\n"),
]

@Test(arguments: ["claude", "codex", "zed", "warp", "vscode"])
func 旧版固定的应用升级后可切换撤销并恢复(id: String) throws {
    let box = try Box(), root = box.sandbox.root
    if let (path, text) = settings[id] { try box.put(text, path) }
    let adapter: any Adapter = switch id {
    case "claude": ClaudeAdapter(sandbox: box.sandbox)
    case "codex": CodexAdapter(folder: root.appending(path: id), launchedAt: { nil })
    case "zed": ZedAdapter(folder: root.appending(path: id), isRunning: { false })
    case "warp": WarpAdapter(folder: root.appending(path: id), isRunning: { false })
    default: VSCodeAdapter(folder: root.appending(path: id), isRunning: { false })
    }
    let old = try Engine(sandbox: box.sandbox, adapters: [Pinned(inner: adapter)])
    _ = old.apply(.reading, to: [id])
    _ = old.apply(.soft, to: [id])
    let journal = try #require(try box.text("state/journal.json"))
    try box.put(journal.replacingOccurrences(of: "\"appearance\" : \"system\"", with: "\"appearance\" : \"dark\""), "state/journal.json")
    let pinned = try adapter.read()

    let engine = try Engine(sandbox: box.sandbox, adapters: [adapter])
    #expect(engine.status(of: adapter) != .conflict && engine.current == .soft && engine.pinned == [id: .dark])
    #expect(try adapter.read() == pinned)
    #expect(engine.apply(.soft, to: [id]) == [id: .written])
    #expect(try adapter.read() == adapter.target(for: .soft))
    #expect(engine.pinned.isEmpty)
    // 撤销回到升级前的样子，仍认得主题，也知道它又被固定了。
    #expect(engine.undo() == [id: .written])
    #expect(try adapter.read() == pinned)
    #expect(engine.current == .soft && engine.pinned == [id: .dark])
    #expect(engine.undo() == [id: .written])
    #expect(engine.current == .reading && engine.pinned == [id: .dark])
    #expect(engine.undo() == [id: .written])
    #expect(engine.current == nil && engine.pinned.isEmpty)
    #expect(engine.restore([id]) == [id: .unchanged])
    if let (path, text) = settings[id] { #expect(try box.text(path) == text) }
}

@Test func Warp改写旧版固定的主题时不算冲突() throws {
    let box = try Box()
    let warp = WarpAdapter(folder: box.sandbox.root.appending(path: "warp"), isRunning: { false })
    _ = try Engine(sandbox: box.sandbox, adapters: [Pinned(inner: warp)]).apply(.soft, to: ["warp"])
    let text = try #require(try box.text("warp/settings.toml"))
    let line = try #require(text.split(separator: "\n").first { $0.hasPrefix("theme = ") })
    try box.put(text.replacingOccurrences(of: line, with: "theme = {custom={path='tintara-latte-dark.yaml',name=\"Tintara latte dark\"}}"), "warp/settings.toml")
    #expect(try Engine(sandbox: box.sandbox, adapters: [warp]).status(of: warp) != .conflict)
}

/// 两个应用先一起固定为柔和深色，再单独给 Zed 换主题。
private func mixed(_ box: Box) throws -> [any Adapter] {
    let zed = ZedAdapter(folder: box.sandbox.root.appending(path: "zed"), isRunning: { false }), claude = ClaudeAdapter(sandbox: box.sandbox)
    let old = try Engine(sandbox: box.sandbox, adapters: [Pinned(inner: claude), Pinned(inner: zed)])
    _ = old.apply(.soft, to: ["claude", "zed"])
    return [claude, zed]
}

private func markPinned(_ box: Box) throws {
    let journal = try #require(try box.text("state/journal.json"))
    try box.put(journal.replacingOccurrences(of: "\"appearance\" : \"system\"", with: "\"appearance\" : \"dark\""), "state/journal.json")
}

@Test func 各应用主题不同时撤销恢复各自的主题和固定状态() throws {
    let box = try Box(), adapters = try mixed(box)
    try markPinned(box)
    let engine = try Engine(sandbox: box.sandbox, adapters: adapters)
    _ = engine.apply(.nature, to: ["zed"])
    _ = engine.apply(.reading, to: ["claude", "zed"])
    _ = engine.undo()
    #expect(try adapters[0].read() == ["theme": "latte", "mode": "dark"])
    #expect(engine.pinned == ["claude": .dark])
    // 恢复 Zed 后，剩下的 Claude Code 应显示自己的主题。
    _ = engine.restore(["zed"])
    #expect(engine.current == .soft)
}

@Test func 旧版历史也能认出各应用自己的选择() throws {
    let box = try Box(), adapters = try mixed(box)
    let old = try Engine(sandbox: box.sandbox, adapters: adapters.map(Pinned.init))
    _ = old.apply(.nature, to: ["zed"])
    _ = old.apply(.reading, to: ["claude", "zed"])
    try markPinned(box)
    // 0.4 的历史只记了全局选择。
    var journal = try #require(try JSONSerialization.jsonObject(with: box.sandbox.read("state/journal.json")!) as? [String: Any])
    journal["history"] = (journal["history"] as? [[String: Any]])?.map { $0.filter { $0.key != "choices" } }
    try box.sandbox.write(JSONSerialization.data(withJSONObject: journal), to: "state/journal.json")
    let engine = try Engine(sandbox: box.sandbox, adapters: adapters)
    _ = engine.undo()
    #expect(engine.pinned == ["claude": .dark, "zed": .dark])
    #expect(engine.current == .nature)
    _ = engine.restore(["zed"])
    #expect(engine.current == .soft)
}

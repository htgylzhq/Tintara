import Foundation
import Testing
@testable import TintaraCore

private let codexText = "[desktop]\nappearanceTheme = \"system\"\nsize = 16\n"
private let zedText = "{\n  // mine\n  \"theme\": \"One Light\",\n}\n"

private func adapters(_ box: Box) -> (CodexAdapter, ClaudeAdapter, ZedAdapter) {
    (CodexAdapter(folder: box.sandbox.root.appending(path: "codex"), launchedAt: { nil }), ClaudeAdapter(sandbox: box.sandbox),
     ZedAdapter(folder: box.sandbox.root.appending(path: "zed"), isRunning: { true }))
}

@Test func 最多逐级撤销十次且重启后仍可撤销() throws {
    let box = try Box(), (_, _, zed) = adapters(box)
    try box.put(zedText, "zed/settings.json")
    let engine = try Engine(sandbox: box.sandbox, adapters: [zed])
    let steps = (0..<12).map { ThemeGroup.all[$0 % ThemeGroup.all.count] }
    for step in steps { #expect(engine.apply(step, to: ["zed"]) == ["zed": .written]) }
    // 重复选择没有写入，不占一次撤销。
    #expect(engine.apply(steps[11], to: ["zed"]) == ["zed": .unchanged])
    let reopened = try Engine(sandbox: box.sandbox, adapters: [zed])
    #expect(reopened.undoCount == 10)
    for step in steps[1..<11].reversed() {
        #expect(reopened.undo() == ["zed": .written])
        #expect(reopened.current == step)
        #expect(try zed.read() == zed.target(for: step))
    }
    #expect(reopened.undoCount == 0)
    #expect(reopened.undo().isEmpty)
    #expect(reopened.restore(["zed"]) == ["zed": .written])
    #expect(try box.text("zed/settings.json") == zedText)
}

@Test(arguments: ["system", "light"])
func 旧版记录升级后不误报冲突且保留一次撤销(mode: String) throws {
    let box = try Box(), (codex, _, zed) = adapters(box)
    let text = codexText.replacingOccurrences(of: "system", with: mode)
    try box.put(text, "codex/config.toml")
    try box.put(zedText, "zed/settings.json")
    let engine = try Engine(sandbox: box.sandbox, adapters: [codex, zed])
    _ = engine.apply(.reading, to: ["codex", "zed"])
    _ = engine.apply(.nature, to: ["codex", "zed"])
    if mode != "system" {
        let written = try #require(try box.text("codex/config.toml"))
        try box.put(written.replacingOccurrences(of: "\"system\"", with: "\"\(mode)\""), "codex/config.toml")
    }
    // 按旧格式改写：没有明暗字段，也没有历史。
    var journal = try #require(try JSONSerialization.jsonObject(with: box.sandbox.read("state/journal.json")!) as? [String: Any])
    var records = try #require(journal["records"] as? [String: [String: Any]])
    let parchment = try ["codex": codex.target(for: .reading), "zed": zed.target(for: .reading)]
    for (key, var record) in records {
        record["appearance"] = nil
        record["previous"] = parchment[key.hasPrefix("codex") ? "codex" : "zed"]
        for name in ["baseline", "written", "previous"] {
            var fields = record[name] as? Fields
            fields?["desktop.appearanceTheme"] = nil
            record[name] = fields
        }
        records[key] = record
    }
    journal["records"] = records
    journal["history"] = nil
    journal["lastChange"] = ["codex", "zed"]
    try box.sandbox.write(JSONSerialization.data(withJSONObject: journal), to: "state/journal.json")

    let upgraded = try Engine(sandbox: box.sandbox, adapters: [codex, zed])
    #expect(upgraded.status(of: codex) == .saved(L.onNextLaunch))
    #expect(upgraded.current == .nature)
    #expect(upgraded.undoCount == 1)
    #expect(upgraded.undo() == ["codex": .written, "zed": .written])
    #expect(try zed.read() == zed.target(for: .reading))
    #expect(upgraded.restore(["codex", "zed"]) == ["codex": .written, "zed": .written])
    #expect(try box.text("codex/config.toml") == text)
    #expect(try box.text("zed/settings.json") == zedText)
}

@Test func 撤销失败可重试一次且不挡住更早的记录() throws {
    let box = try Box(), flaky = Flaky(), (_, _, zed) = adapters(box)
    flaky.mode = "ok"
    let engine = try Engine(sandbox: box.sandbox, adapters: [flaky, zed])
    _ = engine.apply(.reading, to: ["zed"])
    _ = engine.apply(.nature, to: ["flaky", "zed"])
    flaky.mode = "fail"
    #expect(engine.undo() == ["flaky": .failed("x"), "zed": .written])
    #expect(engine.undo() == ["flaky": .failed("x")])
    #expect(engine.undo() == ["zed": .written])
    #expect(try zed.read().isEmpty)
    #expect(engine.undoCount == 0)
}

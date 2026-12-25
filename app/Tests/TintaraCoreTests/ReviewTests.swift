import Foundation
import Testing
@testable import TintaraCore

private func folder(_ box: Box, _ name: String) -> URL { box.sandbox.root.appending(path: name) }
private func warp(_ box: Box) -> WarpAdapter {
    var warp = WarpAdapter(folder: folder(box, "warp"), isRunning: { true })
    warp.installDelay = 0
    return warp
}
private func code(_ box: Box) -> VSCodeAdapter { VSCodeAdapter(folder: folder(box, "vscode"), isRunning: { true }) }
private func codex(_ box: Box) -> CodexAdapter { CodexAdapter(folder: folder(box, "codex"), launchedAt: { nil }) }
private let themeFile = "warp/themes/tintara-parchment-light.yaml"

@Test func Warp已有同名主题文件时能还原() throws {
    let box = try Box(), engine = try Engine(sandbox: box.sandbox, adapters: [warp(box)])
    let settings = "[appearance.themes]\ntheme = \"mine\"\n"
    try box.put(settings, "warp/settings.toml")
    try box.put("name: MINE\n", themeFile)
    #expect(engine.apply(Selection(.reading), to: ["warp"]) == ["warp": .written])
    #expect(engine.restore(["warp"]) == ["warp": .written])
    #expect(try box.text(themeFile) == "name: MINE\n")
    #expect(try box.text("warp/settings.toml") == settings)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder(box, "warp/themes").path) == ["tintara-parchment-light.yaml"])
    #expect(engine.managed.isEmpty)
}

@Test func Warp主题文件随版本变化后仍能撤销() throws {
    let box = try Box(), first = try Engine(sandbox: box.sandbox, adapters: [warp(box)])
    _ = first.apply(Selection(.reading), to: ["warp"])
    // 模拟旧版 Tintara 装的文件用了另一种颜色。
    let old = try #require(try box.text(themeFile)).replacingOccurrences(of: "#F4ECD8", with: "#F4ECD0")
    try box.put(old, themeFile)
    try box.put(try #require(try box.text("state/journal.json")).replacingOccurrences(of: "#F4ECD8", with: "#F4ECD0"), "state/journal.json")
    let engine = try Engine(sandbox: box.sandbox, adapters: [warp(box)])
    #expect(engine.apply(Selection(.nature), to: ["warp"]) == ["warp": .written])
    #expect(engine.undo() == ["warp": .written])
    #expect(try box.text(themeFile) == old)
}

@Test func VSCode不覆盖针对同名主题的自定义颜色() throws {
    let box = try Box(), engine = try Engine(sandbox: box.sandbox, adapters: [code(box)])
    let mine = "{ \"workbench.colorCustomizations\": { \"[Light Modern]\": { \"editor.background\": \"#123456\" }, \"[Dark Modern]\": {} } }"
    try box.put(mine, "vscode/settings.json")
    #expect(engine.apply(Selection(.reading), to: ["vscode"]) == ["vscode": .failed(L.hasCustomColors("workbench.colorCustomizations"))])
    #expect(try box.text("vscode/settings.json") == mine)
    #expect(engine.managed.isEmpty)
}

@Test func 目标表里有嵌套数组时不写出重复的键() throws {
    let box = try Box(), engine = try Engine(sandbox: box.sandbox, adapters: [codex(box), warp(box)])
    let array = "extra = [\n  [1, 2], # ]\n  [\"[x]\", \'#\'],\n]\n"
    let codexText = "[desktop.appearanceLightChromeTheme]\n" + array + "surface = \"#FFFFFF\"\n", warpText = "[appearance.themes]\n" + array + "system_theme = false\n"
    try box.put(codexText, "codex/config.toml")
    try box.put(warpText, "warp/settings.toml")
    #expect(engine.apply(Selection(.reading), to: ["codex", "warp"]) == ["codex": .written, "warp": .written])
    let codexNow = try #require(try box.text("codex/config.toml")), warpNow = try #require(try box.text("warp/settings.toml"))
    #expect(codexNow.matches(of: #/(?m)^surface = /#).count == 2 && codexNow.contains(array))
    #expect(warpNow.matches(of: #/(?m)^system_theme = /#).count == 1 && warpNow.contains(array))
    #expect(engine.restore(["codex", "warp"]) == ["codex": .written, "warp": .written])
    #expect(try box.text("codex/config.toml") == codexText)
    #expect(try box.text("warp/settings.toml") == warpText)
}

@Test func 当前主题是最近一次成功的选择() throws {
    let box = try Box(), engine = try Engine(sandbox: box.sandbox, adapters: [codex(box), code(box)])
    _ = engine.apply(Selection(.reading), to: ["codex", "vscode"])
    // Codex 停用后，只切换 VS Code。
    _ = engine.apply(Selection(.nature, .dark), to: ["vscode"])
    #expect(engine.current == Selection(.nature, .dark))
    // Codex 参与但被外部修改。
    let text = try #require(try box.text("codex/config.toml"))
    try box.put(text.replacingOccurrences(of: "#F4ECD8", with: "#111111"), "codex/config.toml")
    #expect(engine.apply(Selection(.retro, .light), to: ["codex", "vscode"]) == ["codex": .conflict, "vscode": .written])
    #expect(engine.current == Selection(.retro, .light))
    #expect(try Engine(sandbox: box.sandbox, adapters: engine.adapters).current == Selection(.retro, .light))
    // 全部失败时不变。
    #expect(engine.apply(Selection(.soft), to: ["codex"]) == ["codex": .conflict])
    #expect(engine.current == Selection(.retro, .light))
    #expect(engine.undo() == ["vscode": .written])
    #expect(engine.current == Selection(.nature, .dark))
    // 恢复后不再有应用使用它，回到其余应用的主题。
    #expect(engine.restore(["vscode"]) == ["vscode": .written])
    #expect(engine.current == Selection(.reading))
}

@Test func 选择没有带来改动时也算当前主题() throws {
    let box = try Box(), engine = try Engine(sandbox: box.sandbox, adapters: [codex(box), code(box)])
    _ = engine.apply(Selection(.nature), to: ["vscode"])
    _ = engine.apply(Selection(.reading), to: ["codex"])
    #expect(engine.apply(Selection(.nature), to: ["vscode"]) == ["vscode": .unchanged])
    #expect(engine.current == Selection(.nature))
}

@Test func 旧记录里拼在一起的Warp主题文件会拆开() throws {
    let box = try Box(), first = try Engine(sandbox: box.sandbox, adapters: [warp(box)])
    let settings = "[appearance.themes]\ntheme = \"mine\"\n"
    try box.put(settings, "warp/settings.toml")
    _ = first.apply(Selection(.reading), to: ["warp"])
    _ = first.apply(Selection(.nature), to: ["warp"])
    // 还原成 0.4.0 的格式：文件拼成一项，也没有单独的选择。
    func old(_ value: Any) -> Any {
        guard var object = value as? [String: Any] else { return (value as? [Any])?.map(old) ?? value }
        let files = WarpTheme.files.compactMap { object.removeValue(forKey: "themes/\($0.name)") as? String }
        if !files.isEmpty { object["themes"] = files.joined() }
        object["selection"] = nil
        return object.mapValues(old)
    }
    let journal = try JSONSerialization.jsonObject(with: Data(try #require(try box.text("state/journal.json")).utf8))
    let text = String(decoding: try JSONSerialization.data(withJSONObject: old(journal)), as: UTF8.self)
    #expect(text.contains("\"themes\":") && !text.contains("tintara-parchment-light.yaml\":"))
    try box.put(text, "state/journal.json")
    let engine = try Engine(sandbox: box.sandbox, adapters: [warp(box)])
    #expect(engine.status(of: engine.adapters[0]) == .saved(L.warpReloads))
    #expect(engine.current == Selection(.nature))
    #expect(engine.undo() == ["warp": .written])
    #expect(engine.current == Selection(.reading))
    #expect(engine.restore(["warp"]) == ["warp": .written])
    #expect(try box.text("warp/settings.toml") == settings)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder(box, "warp/themes").path).isEmpty)
}

@Test func VSCode重新同步可以覆盖改过的Tintara颜色但不覆盖用户另写的() throws {
    let box = try Box(), engine = try Engine(sandbox: box.sandbox, adapters: [code(box)])
    _ = engine.apply(Selection(.reading), to: ["vscode"])
    let text = try #require(try box.text("vscode/settings.json"))
    try box.put(text.replacingOccurrences(of: "\"editor.background\":\"#F4ECD8\"", with: "\"editor.background\":\"#123456\""), "vscode/settings.json")
    #expect(engine.apply(Selection(.reading), to: ["vscode"]) == ["vscode": .conflict])
    #expect(engine.apply(Selection(.reading), to: ["vscode"], force: true) == ["vscode": .written])
    let own = "{ \"workbench.colorCustomizations\": { \"editor.background\": \"#123456\" } }"
    try box.put(own, "vscode/settings.json")
    #expect(engine.apply(Selection(.reading), to: ["vscode"], force: true) == ["vscode": .failed(L.hasCustomColors("workbench.colorCustomizations"))])
    #expect(try box.text("vscode/settings.json") == own)
}

@Test func Warp等待载入期间用户换了主题时不覆盖() async throws {
    let box = try Box()
    var adapter = warp(box)
    adapter.installDelay = 1
    let engine = try Engine(sandbox: box.sandbox, adapters: [adapter])
    try box.put("[appearance.themes]\ntheme = \"old\"\n", "warp/settings.toml")
    let settings = folder(box, "warp/settings.toml"), installed = folder(box, themeFile)
    let mine = "[appearance.themes]\ntheme = \"mine\"\n"
    let user = Thread {
        while !FileManager.default.fileExists(atPath: installed.path) { usleep(5_000) }
        usleep(200_000)
        try? Data(mine.utf8).write(to: settings)
    }
    user.start()
    #expect(engine.apply(Selection(.reading), to: ["warp"]) == ["warp": .conflict])
    #expect(try box.text("warp/settings.toml") == mine)
    // 没有接入成功，不留下主题文件和记录。
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder(box, "warp/themes").path).isEmpty)
    #expect(engine.managed.isEmpty)
    #expect(engine.apply(Selection(.reading), to: ["warp"]) == ["warp": .written])
    #expect(engine.restore(["warp"]) == ["warp": .written])
    #expect(try box.text("warp/settings.toml") == mine)
}

@Test func Warp明暗主题对调算用户改动() throws {
    let box = try Box(), engine = try Engine(sandbox: box.sandbox, adapters: [warp(box)])
    _ = engine.apply(Selection(.reading), to: ["warp"])
    let text = try #require(try box.text("warp/settings.toml"))
    let swapped = text.replacing(#/\{ dark = (.+ \} \}), light = (.+ \} \}) \}/#) { "{ dark = \($0.2), light = \($0.1) }" }
    #expect(swapped != text)
    try box.put(swapped, "warp/settings.toml")
    #expect(engine.status(of: engine.adapters[0]) == .conflict)
    #expect(engine.apply(Selection(.nature), to: ["warp"]) == ["warp": .conflict])
    #expect(try box.text("warp/settings.toml") == swapped)
    // 只换顺序和空格不算。
    let reordered = text.replacing(#/\{ dark = (.+ \} \}), light = (.+ \} \}) \}/#) { "{light=\($0.2),dark = \($0.1)}" }
    #expect(reordered != text)
    try box.put(reordered, "warp/settings.toml")
    #expect(engine.apply(Selection(.nature), to: ["warp"]) == ["warp": .written])
}

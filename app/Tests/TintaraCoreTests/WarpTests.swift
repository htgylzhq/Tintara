import Foundation
import Testing
@testable import TintaraCore

private let original = """
[appearance]

[appearance.themes]
selected_system_themes = { dark = "solarized_dark", light = "snowy" }
system_theme = true
theme = "snowy"

[general]
default_session_mode = "agent"

"""

private func make(_ text: String?) throws -> (Box, WarpAdapter, Engine) {
    let box = try Box()
    if let text { try box.put(text, "warp/settings.toml") }
    var warp = WarpAdapter(folder: box.sandbox.root.appending(path: "warp"), isRunning: { true })
    warp.installDelay = 0
    return (box, warp, try Engine(sandbox: box.sandbox, adapters: [warp]))
}

@Test(arguments: [original, "", "[general]\nx = 1\n"])
func Warp切换明暗撤销并逐字节恢复(text: String) throws {
    let (box, warp, engine) = try make(text)
    #expect(engine.apply(Selection(.reading), to: ["warp"]) == ["warp": .written])
    let theme = try #require(try box.text("warp/themes/tintara-parchment-light.yaml"))
    #expect(theme.contains("background: \'#F4ECD8\'\n") && theme.contains("\n  bright:\n    black: "))
    #expect(engine.apply(Selection(.retro, .dark), to: ["warp"]) == ["warp": .written])
    let written = try #require(try box.text("warp/settings.toml"))
    #expect(written.contains("system_theme = false") && written.contains("theme = { custom = { name = \"Tintara solar dark\""))
    #expect(try box.text("warp/themes/tintara-parchment-light.yaml") == theme)
    #expect(engine.undo() == ["warp": .written])
    #expect(engine.current == Selection(.reading))
    #expect(engine.restore(["warp"]) == ["warp": .written])
    #expect(try box.text("warp/settings.toml") == text)
    #expect(try FileManager.default.contentsOfDirectory(atPath: warp.folder.appending(path: "themes").path).isEmpty)
}

@Test func Warp自己改写格式不算冲突而换主题算() throws {
    let (box, warp, engine) = try make(original)
    _ = engine.apply(Selection(.reading), to: ["warp"])
    let written = try #require(try box.text("warp/settings.toml"))
    let line = try #require(written.split(separator: "\n").first { $0.hasPrefix("theme = ") })
    let path = warp.folder.appending(path: "themes/tintara-parchment-light.yaml").path
    // Warp 不展开 ~，必须写绝对路径。
    #expect(line.contains("path = \"\(path)\"") && path.hasPrefix("/"))
    try box.put(written.replacingOccurrences(of: line, with: "theme = {custom={path=\'tintara-parchment-light.yaml\',name=\"Tintara parchment light\"}}"), "warp/settings.toml")
    #expect(engine.status(of: warp) == .saved(L.warpReloads))
    try box.put(written.replacingOccurrences(of: line, with: "theme = \"dracula\""), "warp/settings.toml")
    #expect(engine.apply(Selection(.nature), to: ["warp"]) == ["warp": .conflict])
}

@Test(arguments: [
    "appearance.themes.theme = \"x\"", "[appearance]\nthemes = { theme = \"x\" }", "[appearance.themes]\ntheme = {\n",
    "[appearance.themes]\ntheme = \"x\" # mine", "[appearance . themes]\ntheme = \"x\"",
])
func Warp设置写法不明时不写入(text: String) throws {
    let (box, _, engine) = try make(text)
    guard case .failed = engine.apply(Selection(.reading), to: ["warp"])["warp"] else { Issue.record("应失败"); return }
    #expect(try box.text("warp/settings.toml") == text)
    #expect(try box.text("warp/themes/tintara-parchment-light.yaml") == nil)
}

@Test func TOML值比较只忽略写法差异() {
    func same(_ first: String, _ second: String) -> Bool { TOMLValue(first) != nil && TOMLValue(first) == TOMLValue(second) }
    #expect(same("{ a = \"x\", b = { c = true } }", "{b={\"c\"=true,},a=\'x\'}"))
    #expect(!same("{ a = \"x\", b = \"y\" }", "{ a = \"y\", b = \"x\" }"))
    #expect(!same("true", "\"true\""))
    #expect(!same("[1, 2]", "[2, 1]"))
    for text in ["{ a = 1, a = 2 }", "{ a = \"x }", "\"a\\n\"", "{ a 1 }", "1 2", ""] { #expect(TOMLValue(text) == nil, "\(text)") }
}

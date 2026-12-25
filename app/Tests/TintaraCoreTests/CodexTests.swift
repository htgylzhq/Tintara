import Foundation
import Testing
@testable import TintaraCore

private let original = """
# keep-me
model = "x"
[desktop]
sansFontSize = 16

  [desktop.appearanceLightChromeTheme]
  accent = "#8B5E3C" # mine
  contrast = 45
  surface = "#F0F0F0"

    [desktop.appearanceLightChromeTheme.fonts]
    ui = "Inter"
[projects."/a [b]"]
trust_level = "trusted"
"""

private func make(_ text: String?, launchedAt: Date? = nil) throws -> (Box, CodexAdapter, Engine) {
    let box = try Box()
    if let text { try box.put(text, "codex/config.toml") }
    let codex = CodexAdapter(folder: box.sandbox.root.appending(path: "codex"), launchedAt: { launchedAt })
    return (box, codex, try Engine(sandbox: box.sandbox, adapters: [codex]))
}

@Test(arguments: [original, original + "\n", "", "model = \"x\"\n"])
func Codex只改外观值且逐字节恢复(text: String) throws {
    let (box, codex, engine) = try make(text)
    #expect(engine.apply(Selection(.reading), to: ["codex"]) == ["codex": .written])
    #expect(engine.apply(Selection(.nature), to: ["codex"]) == ["codex": .written])
    #expect(try codex.read() == codex.target(for: Selection(.nature)))
    let written = try #require(try box.text("codex/config.toml"))
    for line in text.split(separator: "\n") where !line.contains("#8B5E3C") && !line.contains("#F0F0F0") {
        #expect(written.contains(line))
    }
    #expect(engine.restore(["codex"]) == ["codex": .written])
    let restored = try #require(try box.text("codex/config.toml"))
    #expect(restored == text || restored == text + "\n")
}

@Test func Codex界面改大小写不算冲突而改颜色算() throws {
    let (box, codex, engine) = try make(original)
    _ = engine.apply(Selection(.reading), to: ["codex"])
    let written = try #require(try box.text("codex/config.toml"))
    try box.put(written.replacingOccurrences(of: "#F4ECD8", with: "#f4ecd8"), "codex/config.toml")
    #expect(engine.status(of: codex) == .saved(L.onNextLaunch))
    try box.put(written.replacingOccurrences(of: "#F4ECD8", with: "#FFFFFF"), "codex/config.toml")
    #expect(engine.apply(Selection(.nature), to: ["codex"]) == ["codex": .conflict])
}

@Test(arguments: [
    "[desktop\n", "[desktop]\nx = [\n[1],\nappearanceTheme = \"light\"", "[desktop]\nappearanceTheme = [\n\"light\",\n]", "desktop = { a = 1 }", "[desktop]\nappearanceLightChromeTheme = { surface = \"#FFFFFF\" }",
    "[desktop.appearanceLightChromeTheme]\nsurface = \'#FFFFFF\'", "[desktop.appearanceLightChromeTheme]\n[desktop.appearanceLightChromeTheme]",
    "x = \"\"\"\n[desktop.appearanceLightChromeTheme]\n\"\"\"", "[desktop.\"appearanceLightChromeTheme\"]\nsurface = \"#FFFFFF\"",
])
func Codex配置写法不明时不写入(text: String) throws {
    let (box, _, engine) = try make(text)
    guard case .failed = engine.apply(Selection(.reading), to: ["codex"])["codex"] else { Issue.record("应失败"); return }
    #expect(try box.text("codex/config.toml") == text)
}

@Test func Codex重启提示在重启后消失() throws {
    let (box, running, engine) = try make(original, launchedAt: Date(timeIntervalSinceNow: -60))
    #expect(engine.apply(Selection(.reading), to: ["codex"]) == ["codex": .written])
    #expect(engine.status(of: running) == .saved(L.restartCodex))
    let restarted = CodexAdapter(folder: running.folder, launchedAt: { Date(timeIntervalSinceNow: 60) })
    #expect(try Engine(sandbox: box.sandbox, adapters: [restarted]).status(of: restarted) == .saved(L.codexRestarted))
    // 首次接入时配色本来就相同，没有写入，也不必重启。
    let text = try #require(try box.text("codex/config.toml"))
    let (other, same, fresh) = try make(text, launchedAt: Date(timeIntervalSinceNow: -60))
    #expect(fresh.apply(Selection(.reading), to: ["codex"]) == ["codex": .unchanged])
    #expect(fresh.status(of: same) == .saved(L.sameAsBefore))
    #expect(try other.text("codex/config.toml") == text)
}

@Test(.enabled(if: FileManager.default.isExecutableFile(atPath: codexExecutable.path)), arguments: [original, ""])
func Codex官方服务读到的值与写入一致(text: String) throws {
    let (box, codex, engine) = try make(text)
    #expect(engine.apply(Selection(.nature), to: ["codex"]) == ["codex": .written])
    let server = try ConfigServer(executable: codexExecutable, home: codex.folder)
    defer { server.stop() }
    let config = try server.call("config/read", ["includeLayers": false])["config"] as? [String: Any]
    let desktop = try #require(config?["desktop"] as? [String: Any])
    for (key, value) in codex.target(for: Selection(.nature)) {
        let parts = key.split(separator: ".").map(String.init)
        let found = parts.count == 2 ? desktop[parts[1]] : (desktop[parts[1]] as? [String: Any])?[parts[2]]
        #expect(found as? String == value)
    }
    #expect(try text.isEmpty || box.text("codex/config.toml")?.contains("# keep-me") == true)
}

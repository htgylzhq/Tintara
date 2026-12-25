import Foundation
import Testing
@testable import TintaraCore

private let original = """
// keep-me "theme": 1
{
  "agent": { "theme": "nested", "list": [1, 2.5, true,], /* } */ },
  "url": "https://zed.dev/{x}",
  "theme": {
    "mode": "system",
    "light": "Catppuccin Latte", // mine
    "dark": "Tokyo Night Moon",
  },
}

"""

private func make(_ settings: String?) throws -> (Box, ZedAdapter, Engine) {
    let box = try Box()
    if let settings { try box.put(settings, "zed/settings.json") }
    let zed = ZedAdapter(folder: box.sandbox.root.appending(path: "zed"), isRunning: { true })
    return (box, zed, try Engine(sandbox: box.sandbox, adapters: [zed]))
}

@Test(arguments: [original, "{}", "{\n  \"tab_size\": 2\n}\n", "{ \"theme\": \"One Light\" }"])
func Zed设置只改主题项且逐字节恢复(settings: String) throws {
    let (box, zed, engine) = try make(settings)
    #expect(engine.apply(Selection(.reading), to: ["zed"]) == ["zed": .written])
    let connected = try #require(try box.text("zed/settings.json"))
    #expect(connected.contains("Tintara Light"))
    #expect(try JSONCObject(connected, key: "theme").rawValue == ZedAdapter.settingValue(.system))
    // 接入之后切换不再碰设置文件。
    #expect(engine.apply(Selection(.nature), to: ["zed"]) == ["zed": .written])
    #expect(try box.text("zed/settings.json") == connected)
    #expect(engine.status(of: zed) == .saved(L.refreshes("Zed")))
    #expect(engine.restore(["zed"]) == ["zed": .written])
    #expect(try box.text("zed/settings.json") == settings)
    #expect(try box.text("zed/themes/tintara.json") == nil)
}

@Test func Zed在应用内换主题视为用户改动而改其他设置不算() throws {
    let (box, zed, engine) = try make(original)
    _ = engine.apply(Selection(.reading), to: ["zed"])
    let connected = try #require(try box.text("zed/settings.json"))
    try box.put(connected.replacingOccurrences(of: "https://zed.dev", with: "https://example.com"), "zed/settings.json")
    #expect(engine.apply(Selection(.nature), to: ["zed"]) == ["zed": .written])
    try box.put(connected.replacingOccurrences(of: "Tintara Light", with: "One Light"), "zed/settings.json")
    #expect(engine.status(of: zed) == .conflict)
    #expect(engine.apply(Selection(.reading), to: ["zed"]) == ["zed": .conflict])
}

@Test(arguments: ["{", "[]", "{ \"theme\": }", "{ \"theme\": \"a\", \"theme\": \"b\" }", "{} x"])
func Zed设置格式不明时不写入(settings: String) throws {
    let (box, _, engine) = try make(settings)
    guard case .failed = engine.apply(Selection(.reading), to: ["zed"])["zed"] else { Issue.record("应失败"); return }
    #expect(try box.text("zed/settings.json") == settings)
    #expect(try box.text("zed/themes/tintara.json") == nil)
}

@Test func Zed设置为链接时保留链接和权限() throws {
    let (box, _, engine) = try make(nil)
    try box.put(original, "dotfiles/zed.json")
    let link = try box.sandbox.url("zed/settings.json")
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: box.sandbox.root.appending(path: "dotfiles/zed.json"))
    #expect(engine.apply(Selection(.reading), to: ["zed"]) == ["zed": .written])
    #expect(try FileManager.default.attributesOfItem(atPath: link.path)[.type] as? FileAttributeType == .typeSymbolicLink)
    #expect(try FileManager.default.attributesOfItem(atPath: link.resolvingSymlinksInPath().path)[.posixPermissions] as? Int == 0o600)
    #expect(try box.text("dotfiles/zed.json")?.contains("Tintara Light") == true)
}

@Test func Zed文字颜色对比度不低于四点五() {
    for palette in ThemeGroup.all.flatMap({ [$0.light, $0.dark] }) {
        for (name, color) in ZedTheme.textColors(palette) {
            // 编辑区和侧栏、标签栏的底色略有不同，两者都要满足。
            for ground in [palette.surface, ZedTheme.chrome(palette)] {
                let ratio = ZedTheme.contrast(color, ground)
                #expect(ratio >= 4.5, "\(palette.name) \(name) \(ratio)")
            }
        }
    }
}

@Test func Zed换配置目录后使用新目录的原值() throws {
    let box = try Box()
    func engine(_ folder: String) throws -> Engine {
        try Engine(sandbox: box.sandbox, adapters: [ZedAdapter(folder: box.sandbox.root.appending(path: folder), isRunning: { false })])
    }
    #expect(try engine("old").apply(Selection(.reading), to: ["zed"]) == ["zed": .written])
    try box.put(original, "new/settings.json")
    let moved = try engine("new")
    #expect(!moved.canRestore)
    #expect(moved.apply(Selection(.nature), to: ["zed"]) == ["zed": .written])
    #expect(moved.restore(["zed"]) == ["zed": .written])
    #expect(try box.text("new/settings.json") == original)
    #expect(try engine("old").canRestore)
}

@Test func Zed强制明暗与跟随系统的主题名不同() throws {
    let names = try Appearance.allCases.map { mode in
        try #require(JSONSerialization.jsonObject(with: Data(ZedAdapter.settingValue(mode).utf8)) as? [String: String])
    }
    let file = try ZedTheme.file(for: .nature)
    for key in ["light", "dark"] {
        #expect(names[0][key] != names[1][key] && names[0][key] != names[2][key])
        for name in names { #expect(file.contains("\"name\" : \"\(name[key]!)\"")) }
    }
}

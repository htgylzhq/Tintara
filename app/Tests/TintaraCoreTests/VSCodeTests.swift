import Foundation
import Testing
@testable import TintaraCore

private let original = """
{
    // mine
    "workbench.colorTheme": "Quiet Light",
    "files.exclude": { "**/.git": true, },
    "[java]": { "editor.tabSize": 4 },
}

"""

private func make(_ text: String?) throws -> (Box, VSCodeAdapter, Engine) {
    let box = try Box()
    if let text { try box.put(text, "vscode/settings.json") }
    let code = VSCodeAdapter(folder: box.sandbox.root.appending(path: "vscode"), isRunning: { true })
    return (box, code, try Engine(sandbox: box.sandbox, adapters: [code]))
}

@Test(arguments: [original, "{}", "{\n  \"editor.fontSize\": 13\n}\n"])
func VSCode切换撤销并逐字节恢复(text: String) throws {
    let (box, _, engine) = try make(text)
    #expect(engine.apply(.reading, to: ["vscode"]) == ["vscode": .written])
    let connected = try #require(try box.text("vscode/settings.json"))
    #expect(connected.contains("\"window.autoDetectColorScheme\": true") && connected.contains("\"editor.background\":\"#F4ECD8\""))
    #expect(engine.apply(.retro, to: ["vscode"]) == ["vscode": .written])
    let retro = try #require(try box.text("vscode/settings.json"))
    #expect(retro.contains("\"editor.background\":\"#FDF6E3\"") && retro.contains("\"editor.background\":\"#282828\""))
    #expect(engine.undo() == ["vscode": .written])
    #expect(try box.text("vscode/settings.json") == connected)
    #expect(engine.restore(["vscode"]) == ["vscode": .written])
    #expect(try box.text("vscode/settings.json") == text)
}

@Test func VSCode里换主题算用户改动而改其他设置不算() throws {
    let (box, code, engine) = try make(original)
    _ = engine.apply(.reading, to: ["vscode"])
    let connected = try #require(try box.text("vscode/settings.json"))
    try box.put(connected.replacingOccurrences(of: "\"editor.tabSize\": 4", with: "\"editor.tabSize\": 2"), "vscode/settings.json")
    #expect(engine.apply(.nature, to: ["vscode"]) == ["vscode": .written])
    try box.put(connected.replacingOccurrences(of: "Theme\": \"Light Modern", with: "Theme\": \"Monokai"), "vscode/settings.json")
    #expect(engine.status(of: code) == .conflict)
}

@Test(arguments: ["{ \"workbench.colorCustomizations\": { \"editor.background\": \"#000000\" } }", "{", "[]"])
func VSCode已有自定义颜色或格式不明时不写入(text: String) throws {
    let (box, _, engine) = try make(text)
    guard case .failed = engine.apply(.reading, to: ["vscode"])["vscode"] else { Issue.record("应失败"); return }
    #expect(try box.text("vscode/settings.json") == text)
}

@Test(arguments: ThemeGroup.all)
func VSCode按钮文字对比度足够(group: ThemeGroup) {
    for palette in [group.light, group.dark] {
        let colors = VSCodeTheme.workbench(palette).compactMapValues { $0 as? String }
        #expect(ZedTheme.contrast(colors["button.foreground"]!, colors["button.background"]!) >= 4.5, "\(palette.name)")
    }
}

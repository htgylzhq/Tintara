import Foundation
import Testing
@testable import TintaraCore

@Test func 按系统语言选择界面语言() {
    #expect(Language.match(["zh-Hans-CN"]) == .zhHans)
    #expect(Language.match(["ja-JP", "en-US"]) == .ja)
    #expect(Language.match(["en-GB"]) == .en)
    #expect(Language.match(["fr-FR", "ja-JP"]) == .ja)
    #expect(Language.match(["fr-FR"]) == .en)
}

/// 直接检查源码，新增文字时也会被覆盖到。
@Test func 三种译文的插值一致且英文不混入中日文() throws {
    let source = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Sources/TintaraCore/Strings.swift")
    let text = try String(contentsOf: source.standardizedFileURL, encoding: .utf8)
    let literal = #""((?:\\\((?:[^()"]|"[^"]*")*\)|\\.|[^"\\])*)""#
    let calls = text.matches(of: try Regex(#"\bt\(\s*"# + literal + #",\s*"# + literal + #",\s*"# + literal + #"\)"#))
    #expect(calls.count == text.matches(of: /\bt\(\s*"/).count && calls.count > 70)
    for call in calls {
        let parts = (1...3).map { String(call.output[$0].substring!) }
        let values = parts.map { part in Set(part.matches(of: /\\\((\w+)/).map { String($0.1) }) }
        #expect(values[0] == values[1] && values[0] == values[2], "\(parts)")
        #expect(parts[1].unicodeScalars.allSatisfy { !(0x3000...0x9FFF).contains($0.value) && !(0xFF00...0xFFEF).contains($0.value) }, "\(parts[1])")
        #expect(!parts.contains { $0.trimmingCharacters(in: .whitespaces).isEmpty && $0 != "　" }, "\(parts)")
    }
}

@Test func 语言变化时主题名随之变化() {
    let names = Language.allCases.map { language in Language.$override.withValue(language) { ThemeGroup.all.map(\.name) + ThemeGroup.all.map(\.light.name) } }
    #expect(names[0] == ["Reading", "Nature", "Retro", "Soft", "Parchment", "Sage Green", "Solarized Light", "Catppuccin Latte"])
    #expect(Set(names.map { $0[0] }).count == 3)
    // 写进各应用配置的内容不能随语言变化。
    let targets = Language.allCases.map { language in
        Language.$override.withValue(language) { try? WarpAdapter(folder: URL(filePath: "/x"), isRunning: { false }).target(for: .reading) }
    }
    #expect(targets[0] != nil && targets[0] == targets[1] && targets[0] == targets[2])
}

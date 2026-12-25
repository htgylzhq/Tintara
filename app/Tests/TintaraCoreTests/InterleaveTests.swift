import Foundation
import Testing
@testable import TintaraCore

/// 在每次写文件的间隙各插入一次用户修改。无论结果如何，用户刚写的内容都要原样留下；没有成功时，也不留下 Tintara 的内容和记录。
@Test(arguments: ["warp", "zed"], ["connect", "switch", "restore"])
func 写入期间的用户修改不会丢(app: String, operation: String) throws {
    var steps = 0
    while let kinds = try insert(at: steps, app, operation) {
        #expect(kinds > 0)
        steps += 1
    }
    // Warp 首次接入和恢复各涉及 8 个主题文件和设置，之后切换只写设置。Zed 每次都写主题文件和设置。
    #expect(steps == (app == "zed" ? 2 : operation == "switch" ? 1 : 9))
}

private final class Insertion: @unchecked Sendable {
    var count = 0
    /// 用户写下的内容，按路径。
    var mine: [String: String] = [:]
    /// 依次写入的文件。
    var paths: [String] = []
}

/// 返回实际插入了几种修改。已经没有这一步时返回 nil。
private func insert(at step: Int, _ app: String, _ operation: String) throws -> Int? {
    let settings = app == "warp" ? "warp/settings.toml" : "zed/settings.json"
    let themes = app == "warp" ? WarpTheme.files.map { "warp/themes/\($0.name)" }.sorted() : ["zed/themes/tintara.json"]
    var inserted = 0
    for kind in ["other theme", "same value", "unsupported", "theme file", "both"] {
        let box = try Box(), sandbox = box.sandbox, insertion = Insertion()
        try box.put(app == "warp" ? "[appearance.themes]\ntheme = \"old\"\n" : "{\n  \"theme\": \"Old\"\n}\n", settings)
        var warp = WarpAdapter(folder: box.sandbox.root.appending(path: "warp"), isRunning: { true })
        warp.installDelay = 0
        let adapter: any Adapter = app == "warp" ? warp : ZedAdapter(folder: box.sandbox.root.appending(path: "zed"), isRunning: { true })
        let engine = try Engine(sandbox: box.sandbox, adapters: [adapter])
        if operation != "connect" { _ = engine.apply(Selection(.reading), to: [app]) }
        func contents() throws -> [String: String?] { try Dictionary(uniqueKeysWithValues: ([settings] + themes).map { ($0, try box.text($0)) }) }
        let before = try contents(), managed = engine.managed

        let result = ConfigFile.$beforeWrite.withValue({ _ in
            defer { insertion.count += 1 }
            guard insertion.count == step else { return }
            for path in kind == "theme file" ? [themes[0]] : kind == "both" ? [settings, themes[0]] : [settings] {
                let old = (try? sandbox.read(path)).flatMap { $0 }.map { String(decoding: $0, as: UTF8.self) }
                let new = path == settings ? edited(old ?? "", kind, app, operation) : (old ?? "mine") + "\n"
                guard new != old else { continue }
                insertion.mine[path] = new
                try? sandbox.write(Data(new.utf8), to: path)
            }
        }) { operation == "restore" ? engine.restore([app]) : engine.apply(operation == "switch" ? Selection(.nature, .dark) : Selection(.reading), to: [app]) }

        guard insertion.count > step else { return nil }
        guard !insertion.mine.isEmpty else { continue }
        inserted += 1
        let after = try contents()
        for (path, text) in insertion.mine { #expect(after[path] == text, "\(kind) @\(step) \(path)") }
        #expect(result[app] != .written, "\(kind) @\(step)")
        for (path, text) in before where insertion.mine[path] == nil { #expect(after[path] == text, "\(kind) @\(step) \(path)") }
        #expect(engine.managed == managed, "\(kind) @\(step)")
    }
    return inserted
}

private func edited(_ text: String, _ kind: String, _ app: String, _ operation: String) -> String {
    guard app == "warp" else { return kind == "unsupported" ? "{ broken" : "{ \"theme\": \"Mine\" }\n" }
    let theme = #/(?m)^theme = .*$/#, system = "system_theme = true"
    switch (kind, operation) {
    case ("unsupported", _): return text.replacing(theme, with: "theme = \"mine\" # custom")
    // 恰好等于 Tintara 要写的值。
    case ("same value", "connect"): return text + system + "\n"
    case ("same value", "switch"): return text.replacingOccurrences(of: system, with: "system_theme = false")
    case ("same value", _): return text.replacingOccurrences(of: system + "\n", with: "")
    default: return text.replacing(theme, with: "theme = \"mine\"")
    }
}

/// 用户恰好先一步做了 Tintara 正要做的改动，包括删除文件。整份内容都相同，也仍是用户的。
@Test(arguments: ["codex", "zed", "warp", "vscode", "claude"], ["connect", "switch", "restore"])
func 用户先做了同样的改动(app: String, operation: String) throws {
    func prepare() throws -> (Box, Engine) {
        let box = try Box(), root = box.sandbox.root
        try box.put("[desktop]\nappearanceTheme = \"system\"\n", "codex/config.toml")
        try box.put("{\n  \"theme\": \"Old\"\n}\n", "zed/settings.json")
        try box.put("[appearance.themes]\ntheme = \"old\"\n", "warp/settings.toml")
        try box.put("{\n  \"workbench.colorTheme\": \"Old\"\n}\n", "vscode/settings.json")
        var warp = WarpAdapter(folder: root.appending(path: "warp"), isRunning: { true })
        warp.installDelay = 0
        let all: [any Adapter] = [
            CodexAdapter(folder: root.appending(path: "codex"), launchedAt: { nil }), ClaudeAdapter(sandbox: box.sandbox), warp,
            ZedAdapter(folder: root.appending(path: "zed"), isRunning: { true }), VSCodeAdapter(folder: root.appending(path: "vscode"), isRunning: { true }),
        ]
        let engine = try Engine(sandbox: box.sandbox, adapters: all.filter { $0.id == app })
        if operation != "connect" { _ = engine.apply(Selection(.reading), to: [app]) }
        return (box, engine)
    }
    func run(_ engine: Engine) -> Outcome? {
        if operation == "restore" { return engine.restore([app])[app] }
        return engine.apply(operation == "switch" ? Selection(.nature, .dark) : Selection(.reading), to: [app])[app]
    }
    // 先完整跑一次，记下每一步写的文件和结果。
    let (sample, first) = try prepare(), plan = Insertion()
    let root = sample.sandbox.root.path
    #expect(ConfigFile.$beforeWrite.withValue({ plan.paths.append(String($0.path.dropFirst(root.count + 1))) }) { run(first) } == .written)
    let paths = plan.paths
    #expect(!paths.isEmpty)
    for step in paths.indices {
        let (box, engine) = try prepare(), insertion = Insertion(), managed = engine.managed, path = paths[step], sandbox = box.sandbox
        // Warp 设置里有绝对路径，换成这次的目录。
        let final = try sample.text(path)?.replacingOccurrences(of: root, with: sandbox.root.path)
        let before = try paths.map { try box.text($0) }
        let result = ConfigFile.$beforeWrite.withValue({ _ in
            if insertion.count == step {
                if let final { try? sandbox.write(Data(final.utf8), to: path) } else { try? FileManager.default.removeItem(at: sandbox.root.appending(path: path)) }
            }
            insertion.count += 1
        }) { run(engine) }
        #expect(result == .conflict)
        #expect(try box.text(path) == final, "\(path)")
        for (i, other) in paths.enumerated() where other != path { #expect(try box.text(other) == before[i], "\(other)") }
        #expect(engine.managed == managed)
    }
}

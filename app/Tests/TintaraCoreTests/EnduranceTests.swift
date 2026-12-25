import Foundation
import Testing
@testable import TintaraCore

private let settings: [String: String] = [
    "codex/config.toml": "model = \"x\"\n\n[desktop]\nappearanceTheme = \"system\"\nkeep = \"me\"\n",
    "zed/settings.json": "{\n  // mine\n  \"tab_size\": 2,\n  \"theme\": \"One Light\",\n}\n",
    "warp/settings.toml": "[appearance.themes]\nsystem_theme = true\ntheme = \"snowy\"\n\n[general]\nx = 1\n",
    "vscode/settings.json": "{\n    \"workbench.colorTheme\": \"Quiet Light\",\n    \"files.eol\": \"\\n\",\n}\n",
]
private let all: Set<String> = ["codex", "zed", "warp", "vscode"]

private func adapters(_ root: URL) -> [any Adapter] {
    func folder(_ name: String) -> URL { root.appending(path: name) }
    return [
        CodexAdapter(folder: folder("codex"), launchedAt: { nil }), ZedAdapter(folder: folder("zed"), isRunning: { false }),
        WarpAdapter(folder: folder("warp"), isRunning: { false }), VSCodeAdapter(folder: folder("vscode"), isRunning: { false }),
    ]
}

private func prepared() throws -> (Box, Engine) {
    let box = try Box()
    for (path, text) in settings { try box.put(text, path) }
    return (box, try Engine(sandbox: box.sandbox, adapters: adapters(box.sandbox.root)))
}

/// 每个文件的内容和修改时间。
private func files(_ root: URL, except skipped: String = "state/") throws -> [String: String] {
    var result: [String: String] = [:]
    for path in try FileManager.default.subpathsOfDirectory(atPath: root.path) where !path.hasPrefix(skipped) {
        let url = root.appending(path: path)
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .contentModificationDateKey, .fileResourceIdentifierKey])
        guard values.isRegularFile == true else { continue }
        result[path] = "\(try Data(contentsOf: url).hashValue) \(values.contentModificationDate!) \(values.fileResourceIdentifier!)"
    }
    return result
}

@Test(arguments: [1, 2, 3]) func 连续切换一百次后一致且可逐字节恢复(seed: Int) throws {
    let (box, engine) = try prepared()
    let root = box.sandbox.root
    var state = UInt64(seed), last = ThemeGroup.reading
    // 固定种子的线性同余，失败时可以重现。
    func next(_ count: Int) -> Int { state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407; return Int(state >> 33) % count }
    for step in 0..<100 {
        last = ThemeGroup.all[next(ThemeGroup.all.count)]
        let results = engine.apply(last, to: all)
        #expect(results.values.allSatisfy { $0 == .written || $0 == .unchanged }, "第 \(step) 次 \(results)")
    }
    for adapter in engine.adapters { #expect(try adapter.read() == adapter.target(for: last)) }
    #expect(engine.current == last && engine.undoCount == 10)
    // 相同选择不产生写入。
    let before = try files(root)
    #expect(engine.apply(last, to: all).values.allSatisfy { $0 == .unchanged })
    #expect(try files(root) == before)
    // 无重复条目。
    let text = try #require(try box.text("vscode/settings.json"))
    #expect(text.components(separatedBy: "\"workbench.colorTheme\"").count == 2)
    #expect(try #require(try box.text("warp/settings.toml")).components(separatedBy: "\ntheme =").count == 2)
    // 重新打开后恢复，不留下主题文件。
    let reopened = try Engine(sandbox: box.sandbox, adapters: adapters(root))
    #expect(reopened.restore(all).values.allSatisfy { $0 == .written })
    for (path, old) in settings { #expect(try box.text(path) == old) }
    #expect(try files(root).keys.filter { settings[$0] == nil && $0 != Sandbox.marker } == [])
}

@Test(arguments: ["codex/config.toml", "zed/settings.json", "warp/settings.toml", "vscode/settings.json"])
func 只读文件不被替换且只影响这一个应用(path: String) throws {
    let (box, engine) = try prepared()
    let url = box.sandbox.root.appending(path: path), id = String(path.prefix { $0 != "/" })
    try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: url.path)
    let results = engine.apply(.nature, to: all)
    guard case .failed(let reason) = results[id] else { Issue.record("\(id) 应失败，实际 \(results)"); return }
    #expect(!reason.isEmpty)
    #expect(try box.text(path) == settings[path])
    #expect(results.filter { $0.key != id }.values.allSatisfy { $0 == .written })
    // 失败的应用已回滚，不留下新增的主题文件。
    #expect(try files(box.sandbox.root).keys.filter { $0.hasPrefix(id) } == [path])
    #expect(engine.status(of: engine.adapters.first { $0.id == id }!) == .notManaged)
    // 解除只读后重试，只有失败项需要写入。
    try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    let retry = engine.apply(.nature, to: all)
    #expect(retry[id] == .written && retry.filter { $0.key != id }.values.allSatisfy { $0 == .unchanged })
    #expect(engine.restore(all).values.allSatisfy { $0 == .written })
    #expect(try box.text(path) == settings[path])
}

@Test(arguments: ["codex", "zed", "warp", "vscode"]) func 目录只读时失败且原文件不变(id: String) throws {
    let (box, engine) = try prepared()
    let folder = box.sandbox.root.appending(path: id).path, path = settings.keys.first { $0.hasPrefix(id) }!
    try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder) }
    guard case .failed = engine.apply(.nature, to: [id])[id] else { Issue.record("应失败"); return }
    #expect(try box.text(path) == settings[path])
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder).count == 1)
}

/// 在写入前后各拍一份磁盘快照，等同于进程恰好在那一刻被杀掉。
private struct Crashing: Adapter {
    let inner: any Adapter
    let root: URL
    let images: URL
    var id: String { inner.id }
    var name: String { inner.name }
    var recordKey: String { inner.recordKey }
    func target(for group: ThemeGroup) throws -> Fields { try inner.target(for: group) }
    func read() throws -> Fields { try inner.read() }
    func status(writtenAt: Date?) -> Status { inner.status(writtenAt: writtenAt) }
    func edits(to fields: Fields, from expected: Fields) throws -> [Edit] {
        let edits = try inner.edits(to: fields, from: expected)
        func snapshot(_ name: String) throws {
            let image = images.appending(path: name)
            try? FileManager.default.removeItem(at: image)
            try FileManager.default.copyItem(at: root, to: image)
        }
        try snapshot("before")
        // 写完拍下快照就算失败，撤回后交还给引擎重新写一次。
        struct Stop: Error {}
        #expect(throws: Stop.self) {
            try edits.commit {
                try snapshot("after")
                throw Stop()
            }
        }
        return edits
    }
}

@Test(arguments: ["codex", "zed", "warp", "vscode"], ["before", "after", "partial"])
func 写入中途崩溃后可继续切换也可恢复(id: String, moment: String) throws {
    let (box, _) = try prepared(), images = try Box()
    let root = box.sandbox.root, path = settings.keys.first { $0.hasPrefix(id) }!
    let adapter = adapters(root).first { $0.id == id }!
    // 首次接入时 Zed 要写两个文件，才会只写完一半。
    if moment != "partial" { _ = try Engine(sandbox: box.sandbox, adapters: [adapter]).apply(.reading, to: [id]) }
    let crashing = Crashing(inner: adapter, root: root, images: images.sandbox.root)
    _ = try Engine(sandbox: box.sandbox, adapters: [crashing]).apply(.nature, to: [id])
    /// 把快照放回原处，再像重新启动那样打开。
    func reopen() throws -> Engine {
        let image = images.sandbox.root.appending(path: moment == "partial" ? "before" : moment)
        try FileManager.default.removeItem(at: root)
        try FileManager.default.copyItem(at: image, to: root)
        if moment == "partial", id == "zed" {
            // 主题文件已换，设置还没写。
            let file = "zed/themes/tintara.json"
            try FileManager.default.createDirectory(at: root.appending(path: "zed/themes"), withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: images.sandbox.root.appending(path: "after/\(file)"), to: root.appending(path: file))
        }
        return try Engine(sandbox: Sandbox(root: root), adapters: [adapter])
    }
    let resumed = try reopen()
    #expect(resumed.status(of: adapter) != .conflict)
    #expect([.written, .unchanged].contains(resumed.apply(.nature, to: [id])[id]))
    #expect(try adapter.read() == adapter.target(for: .nature))
    let restored = try reopen()
    #expect([.written, .unchanged].contains(restored.restore([id])[id]))
    #expect(try box.text(path) == settings[path])
}

import Foundation
import Testing
@testable import TintaraCore

/// 每个测试使用独立的临时沙盒。
final class Box {
    let sandbox: Sandbox
    init() throws {
        sandbox = try .create(at: FileManager.default.temporaryDirectory.appending(path: "tintara-\(UUID().uuidString)"))
    }
    deinit { try? FileManager.default.removeItem(at: sandbox.root) }
    func text(_ path: String) throws -> String? { try sandbox.read(path).map { String(decoding: $0, as: UTF8.self) } }
    func put(_ text: String, _ path: String) throws { try sandbox.write(Data(text.utf8), to: path) }
    func version() throws -> Int { try JSONDecoder().decode(ClaudeAdapter.Intent.self, from: sandbox.read("claude/intent.json")!).version }
    func receipt(_ session: String, _ state: String, _ version: Int) throws {
        try put(#"{"session":"\#(session)","log":[{"state":"loaded","at":1},{"state":"\#(state)","version":\#(version),"at":2}]}"#, "claude/receipts/\(session).json")
    }
}

@Test func 沙盒拒绝未标记目录和越界路径() throws {
    #expect(throws: Sandbox.Failure.notSandbox) { try Sandbox(root: FileManager.default.homeDirectoryForCurrentUser) }
    let box = try Box()
    #expect(throws: Sandbox.Failure.escapes) { try box.sandbox.url("../x") }
    try FileManager.default.createSymbolicLink(at: box.sandbox.root.appending(path: "link"), withDestinationURL: URL(filePath: "/tmp"))
    #expect(throws: Sandbox.Failure.escapes) { try box.sandbox.url("link/x") }
}

@Test func Zed切换撤销恢复() throws {
    let box = try Box(), zed = ZedAdapter(folder: box.sandbox.root.appending(path: "zed"), isRunning: { true })
    let engine = try Engine(sandbox: box.sandbox, adapters: [zed])
    #expect(engine.status(of: zed) == .notManaged)
    #expect(engine.apply(Selection(.reading), to: ["zed"]) == ["zed": .written])
    #expect(engine.apply(Selection(.reading), to: ["zed"]) == ["zed": .unchanged])
    #expect(engine.apply(Selection(.nature), to: ["zed"]) == ["zed": .written])
    #expect(engine.undo() == ["zed": .written])
    #expect(engine.current == Selection(.reading))
    #expect(engine.undoCount == 1)
    #expect(engine.restore(["zed"]) == ["zed": .written])
    #expect(try zed.read().isEmpty)
    #expect(!engine.canRestore)
}

@Test func 用户改动不被覆盖且重启后仍能识别() throws {
    let box = try Box(), zed = ZedAdapter(folder: box.sandbox.root.appending(path: "zed"), isRunning: { true })
    _ = try Engine(sandbox: box.sandbox, adapters: [zed]).apply(Selection(.reading), to: ["zed"])
    try box.put("user", "zed/themes/tintara.json")
    let engine = try Engine(sandbox: box.sandbox, adapters: [zed])
    #expect(engine.status(of: zed) == .conflict)
    #expect(engine.apply(Selection(.nature), to: ["zed"]) == ["zed": .conflict])
    #expect(engine.undo() == ["zed": .conflict])
    #expect(engine.restore(["zed"]) == ["zed": .conflict])
    #expect(try box.text("zed/themes/tintara.json") == "user")
    #expect(engine.apply(Selection(.nature), to: ["zed"], force: true) == ["zed": .written])
    #expect(engine.undo() == ["zed": .written])
    #expect(try box.text("zed/themes/tintara.json") == "user")
}

final class Flaky: Adapter, @unchecked Sendable {
    let id = "flaky", name = "Flaky"
    let file = ConfigFile(url: FileManager.default.temporaryDirectory.appending(path: "tintara-flaky-\(UUID().uuidString)"))
    var mode = "fail"
    var value: Fields { read() }
    init() { try! Data("old".utf8).write(to: file.url) }
    deinit { try? FileManager.default.removeItem(at: file.url) }
    func target(for selection: Selection) -> Fields { ["c": selection.group.id] }
    func read() -> Fields { ["c": (try? file.text()) ?? ""] }
    func edits(to fields: Fields, from expected: Fields) throws -> [Edit] {
        if mode != "ok" { throw AdapterError.unavailable("x") }
        return [Edit(file: file, old: expected["c"], new: fields["c"])]
    }
    func status(writtenAt _: Date?) -> Status { .saved("") }
}

@Test func 单项失败不影响其他应用且可重试() throws {
    let box = try Box(), flaky = Flaky(), zed = ZedAdapter(folder: box.sandbox.root.appending(path: "zed"), isRunning: { true })
    let engine = try Engine(sandbox: box.sandbox, adapters: [flaky, zed])
    #expect(engine.apply(Selection(.reading), to: ["flaky", "zed"]) == ["flaky": .failed("x"), "zed": .written])
    #expect(engine.status(of: flaky) == .notManaged)
    flaky.mode = "ok"
    #expect(engine.apply(Selection(.reading), to: ["flaky"]) == ["flaky": .written])
    #expect(engine.restore(["flaky"]) == ["flaky": .written])
    #expect(flaky.value == ["c": "old"])
}

/// 撤回时主题写不了，或者读不了、无从确认，都要留着原值，重启后仍能恢复。
@Test(arguments: [("zed/themes", 0o500), ("zed/themes", 0o000), ("zed/themes/tintara.json", 0o400), ("zed/themes/tintara.json", 0o000)])
func 撤回不了时保留原值记录(locked: String, mode: Int) throws {
    let box = try Box(), root = box.sandbox.root, original = "{ \"name\": \"Mine\" }\n"
    func chmod(_ path: String, _ mode: Int) throws {
        try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: root.appending(path: path).path)
    }
    let zed = ZedAdapter(folder: root.appending(path: "zed"), isRunning: { true }), engine = try Engine(sandbox: box.sandbox, adapters: [zed])
    try box.put("{\n}\n", "zed/settings.json")
    try box.put(original, "zed/themes/tintara.json")
    try chmod("zed/settings.json", 0o400)
    // 主题已写入，轮到设置时失败，同时主题被锁住。
    let target = root.appending(path: locked).path
    let result = ConfigFile.$beforeWrite.withValue({ url in
        if url.lastPathComponent == "settings.json" { try? FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: target) }
    }) { engine.apply(Selection(.reading), to: ["zed"]) }
    try chmod(locked, 0o700)
    try chmod("zed/settings.json", 0o600)
    #expect(result == ["zed": .failed(L.readOnly("settings.json"))])
    #expect(try box.text("zed/themes/tintara.json") != original)
    let restarted = try Engine(sandbox: box.sandbox, adapters: [zed])
    #expect(restarted.managed == ["zed"] && restarted.status(of: zed) == .interrupted)
    #expect(restarted.restore(["zed"]) == ["zed": .written])
    #expect(try box.text("zed/themes/tintara.json") == original && box.text("zed/settings.json") == "{\n}\n")
}

@Test func Claude只按当前版本的回执计数() throws {
    let box = try Box(), claude = ClaudeAdapter(sandbox: box.sandbox)
    let engine = try Engine(sandbox: box.sandbox, adapters: [claude])
    _ = engine.apply(Selection(.reading), to: ["claude"])
    let first = try box.version()
    #expect(engine.status(of: claude) == .saved(L.waitingForSessions))
    try box.receipt("a", "drawn", first)
    try box.receipt("b", "pending", first)
    try box.receipt("c", "denied", first)
    #expect(engine.status(of: claude) == .drawn(sessions: 1, note: L.list([L.refused(1), L.waiting(1)])))
    _ = engine.apply(Selection(.nature), to: ["claude"])
    #expect(try box.version() > first)
    #expect(engine.status(of: claude) == .saved(L.waitingForSessions))
    let second = try box.version()
    #expect(engine.undo() == ["claude": .written])
    #expect(try box.version() > second)
    let third = try box.version()
    // 恢复写出 none，由模组清除主题，版本仍然递增。
    #expect(engine.restore(["claude"]) == ["claude": .written])
    #expect(try box.version() > third && box.text("claude/intent.json")!.contains(#""theme":"none""#))
    #expect(engine.status(of: claude) == .notManaged && !engine.canRestore)
    #expect(engine.apply(Selection(.retro), to: ["claude"]) == ["claude": .written])
    #expect(engine.undo() == ["claude": .written] )
    #expect(try claude.read().isEmpty)
}

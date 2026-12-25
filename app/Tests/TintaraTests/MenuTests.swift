import AppKit
import SwiftUI
import Testing
@testable import Tintara
@testable import TintaraCore

@MainActor
@Suite(.serialized)
struct MenuTests {
    /// 代替真实的 macOS 外观，测试不能改动这台电脑。
    private final class FakeMac: @unchecked Sendable {
        var state = MacAppearance.State(isAutomatic: false, isDark: false)
        var ignoresWrites = false
        var control: MacAppearance { MacAppearance(read: { self.state }, write: { if !self.ignoresWrites { self.state = $0 } }) }
    }

    private func start(mac: FakeMac? = nil, prepare: (Sandbox) throws -> Void = { _ in }) async throws -> (AppDelegate, Sandbox) {
        _ = NSApplication.shared
        let root = FileManager.default.temporaryDirectory.appending(path: "tintara-\(UUID().uuidString)")
        let sandbox = try Sandbox.create(at: root)
        try Preferences(enabledApps: ["claude", "zed"]).save(to: sandbox)
        try prepare(sandbox)
        let delegate = try AppDelegate(sandbox: sandbox, mac: mac?.control)
        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        try await wait { delegate.menu.items.contains { $0.title.hasPrefix("Zed") } }
        return (delegate, sandbox)
    }

    private func zedAdapter(_ sandbox: Sandbox) -> ZedAdapter {
        ZedAdapter(folder: sandbox.root.appending(path: "zed"), isRunning: { false })
    }

    private func cleanUp(_ sandbox: Sandbox) { try? FileManager.default.removeItem(at: sandbox.root) }

    private func wait(_ condition: () -> Bool) async throws {
        for _ in 0..<500 where !condition() { try await Task.sleep(for: .milliseconds(10)) }
        try #require(condition())
    }

    private func press(_ title: String, in menu: NSMenu) throws {
        let index = try #require(menu.items.firstIndex { $0.title.hasPrefix(title) })
        #expect(menu.items[index].isEnabled)
        menu.performActionForItem(at: index)
    }

    private func titles(_ delegate: AppDelegate) -> [String] { delegate.menu.items.map(\.title) }

    @Test func 点选连点撤销与逐应用状态() async throws {
        let (delegate, sandbox) = try await start()
        defer { cleanUp(sandbox) }
        #expect(titles(delegate).contains(L.pair("Codex", L.notIncluded)))
        #expect(titles(delegate).contains(L.pair("Zed", L.notApplied)))
        try press(L.reading, in: delegate.menu)
        try await wait { !delegate.isBusy }
        // 连点合并为一次切换，撤销应回到连点之前。
        for title in [L.nature, L.reading, L.nature] { try press(title, in: delegate.menu) }
        try await wait { !delegate.isBusy }
        #expect(delegate.menu.items.first { $0.title.hasPrefix(L.nature) }?.state == .on)
        #expect(titles(delegate).contains { $0.hasPrefix(L.pair("Zed", L.saved(""))) })
        #expect(titles(delegate).contains(L.pair("Claude Code", L.saved(L.waitingForSessions))))
        #expect(try zedAdapter(sandbox).read() == zedAdapter(sandbox).target(for: .nature))
        #expect(try ClaudeAdapter(sandbox: sandbox).read() == ["theme": "sage"])
        #expect(try CodexAdapter(folder: sandbox.root.appending(path: "codex"), launchedAt: { nil }).read().isEmpty)
        #expect(titles(delegate).contains(L.undo(2)))
        try press(L.undo, in: delegate.menu)
        try await wait { !delegate.isBusy }
        #expect(delegate.menu.items.first { $0.title.hasPrefix(L.reading) }?.state == .on)
        #expect(try ClaudeAdapter(sandbox: sandbox).read() == ["theme": "parchment"])
    }

    private func isOn(_ appearance: Appearance, _ delegate: AppDelegate) -> Bool {
        delegate.menu.items.first { $0.title == appearance.name }?.state == .on
    }

    @Test func 外观选项直接切换系统且不写应用() async throws {
        let mac = FakeMac(), (delegate, sandbox) = try await start(mac: mac)
        defer { cleanUp(sandbox) }
        try press(L.reading, in: delegate.menu)
        try await wait { !delegate.isBusy }
        for (title, state) in [(L.dark, MacAppearance.State(isAutomatic: false, isDark: true)), (L.automatic, .init(isAutomatic: true, isDark: true)),
                               (L.light, .init(isAutomatic: false, isDark: false))] {
            try press(title, in: delegate.menu)
            #expect(mac.state == state && !delegate.isBusy)
        }
        #expect(isOn(.light, delegate) && titles(delegate).contains(L.undo(1)))
        // 在系统设置里切换后，菜单显示系统现值。
        mac.state = .init(isAutomatic: true, isDark: true)
        delegate.menuWillOpen(delegate.menu)
        try await wait { isOn(.automatic, delegate) }
        #expect(!isOn(.light, delegate) && !isOn(.dark, delegate))
        // 系统没有照做时要说明，不显示成已切换。
        mac.ignoresWrites = true
        try press(L.light, in: delegate.menu)
        #expect(titles(delegate).contains(L.pair(L.macAppearance, L.failed(L.macUnchanged))) && isOn(.automatic, delegate))
    }

    @Test func 隔离实例不能切换系统外观() async throws {
        let (delegate, sandbox) = try await start()
        defer { cleanUp(sandbox) }
        for appearance in Appearance.allCases { #expect(delegate.menu.items.first { $0.title == appearance.name }?.isEnabled == false) }
    }

    /// 0.4 把 Claude Code 固定为深色时留下的文件和记录。
    private func pinnedDark(_ sandbox: Sandbox) throws {
        try sandbox.write(Data(#"{"format":1,"version":1,"theme":"latte","large":false,"mode":"dark"}"#.utf8), to: "claude/intent.json")
        try sandbox.write(Data(#"""
        {"records":{"claude":{"baseline":{},"written":{"theme":"latte","mode":"dark"},"group":"latte","appearance":"dark","isPending":false}},
         "history":[],"selection":{"group":"latte","appearance":"dark"}}
        """#.utf8), to: "state/journal.json")
    }

    @Test(arguments: [Appearance.light, .dark, nil]) func 旧版固定的应用在选主题时先询问(answer: Appearance?) async throws {
        let mac = FakeMac(), (delegate, sandbox) = try await start(mac: mac, prepare: pinnedDark)
        defer { cleanUp(sandbox) }
        var asked: [[Appearance]] = []
        delegate.askUnpin = { asked.append([$0, $1]); return answer }
        #expect(isOn(.light, delegate))
        try press(L.nature, in: delegate.menu)
        try await wait { !delegate.isBusy }
        #expect(asked == [[.dark, .light]])
        let written = try ClaudeAdapter(sandbox: sandbox).read()
        #expect(written == (answer == nil ? ["theme": "latte", "mode": "dark"] : ["theme": "sage"]))
        #expect(mac.state.look == (answer ?? .light))
        guard answer != nil else { return }
        try press(L.retro, in: delegate.menu)
        try await wait { !delegate.isBusy }
        #expect(asked.count == 1)
    }

    @Test func 旧版固定的应用在选外观后跟随系统() async throws {
        let mac = FakeMac(), (delegate, sandbox) = try await start(mac: mac, prepare: pinnedDark)
        defer { cleanUp(sandbox) }
        delegate.askUnpin = { _, _ in Issue.record("已经明确选择，不应再问"); return nil }
        try press(L.light, in: delegate.menu)
        try await wait { !delegate.isBusy }
        #expect(try ClaudeAdapter(sandbox: sandbox).read() == ["theme": "latte"])
    }

    /// Claude Code 停在旧版的柔和深色，Zed 单独换成了自然。
    private func mixed(_ sandbox: Sandbox) throws {
        try pinnedDark(sandbox)
        let engine = try Engine(sandbox: sandbox, adapters: [ClaudeAdapter(sandbox: sandbox), zedAdapter(sandbox)])
        #expect(engine.apply(.nature, to: ["zed"]) == ["zed": .written])
    }

    @Test func 只切换外观时各应用保留自己的主题() async throws {
        let mac = FakeMac(), (delegate, sandbox) = try await start(mac: mac, prepare: mixed)
        defer { cleanUp(sandbox) }
        try press(L.light, in: delegate.menu)
        try await wait { !delegate.isBusy }
        #expect(try ClaudeAdapter(sandbox: sandbox).read() == ["theme": "latte"])
        #expect(try zedAdapter(sandbox).read() == zedAdapter(sandbox).target(for: .nature))
        #expect(delegate.menu.items.first { $0.title.hasPrefix(L.nature) }?.state == .on)
        try press(L.undo, in: delegate.menu)
        try await wait { !delegate.isBusy }
        #expect(try ClaudeAdapter(sandbox: sandbox).read() == ["theme": "latte", "mode": "dark"])
    }

    @Test func 写入未完成时切换外观不丢刚选的主题() async throws {
        let mac = FakeMac(), (delegate, sandbox) = try await start(mac: mac, prepare: pinnedDark)
        defer { cleanUp(sandbox) }
        delegate.askUnpin = { $1 }
        try press(L.nature, in: delegate.menu)
        #expect(delegate.isBusy)
        try press(L.dark, in: delegate.menu)
        try await wait { !delegate.isBusy }
        #expect(try ClaudeAdapter(sandbox: sandbox).read() == ["theme": "sage"])
        #expect(mac.state.look == .dark)
    }

    @Test func 冲突的应用不会引出切换系统的询问() async throws {
        let mac = FakeMac(), (delegate, sandbox) = try await start(mac: mac) { sandbox in
            try pinnedDark(sandbox)
            try sandbox.write(Data(#"{"format":1,"version":2,"theme":"latte","large":false}"#.utf8), to: "claude/intent.json")
        }
        defer { cleanUp(sandbox) }
        delegate.askUnpin = { _, _ in Issue.record("冲突的应用不会被写入，不应询问"); return nil }
        try await wait { titles(delegate).contains(L.pair("Claude Code", L.conflict)) }
        try press(L.nature, in: delegate.menu)
        try await wait { !delegate.isBusy }
        #expect(try zedAdapter(sandbox).read() == zedAdapter(sandbox).target(for: .nature))
        #expect(mac.state.look == .light)
    }

    @Test func 冲突时默认保留并可手动重新同步() async throws {
        let (delegate, sandbox) = try await start()
        defer { cleanUp(sandbox) }
        try press(L.reading, in: delegate.menu)
        try await wait { !delegate.isBusy }
        try sandbox.write(Data("user".utf8), to: "zed/themes/tintara.json")
        delegate.menuWillOpen(delegate.menu)
        try await wait { titles(delegate).contains(L.pair("Zed", L.conflict)) }
        try press(L.nature, in: delegate.menu)
        try await wait { !delegate.isBusy }
        #expect(try zedAdapter(sandbox).read()["file"] == "user")
        let zed = try #require(delegate.menu.items.first { $0.title.hasPrefix("Zed") }?.submenu)
        try press(L.resync, in: zed)
        try await wait { !delegate.isBusy }
        #expect(try zedAdapter(sandbox).read() == zedAdapter(sandbox).target(for: .nature))
    }

    @Test func 首次打开不写入并在选择后只接入所选应用() async throws {
        _ = NSApplication.shared
        let sandbox = try Sandbox.create(at: FileManager.default.temporaryDirectory.appending(path: "tintara-\(UUID().uuidString)"))
        defer { cleanUp(sandbox) }
        let delegate = try AppDelegate(sandbox: sandbox)
        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        try await wait { delegate.setup != nil }
        #expect(delegate.setup?.connected == nil && delegate.enabled.isEmpty)
        try press(L.nature, in: delegate.menu)
        #expect(!delegate.isBusy)
        #expect(try FileManager.default.contentsOfDirectory(atPath: sandbox.root.path).filter { $0 != Sandbox.marker && $0 != "state" }.isEmpty)
        delegate.connect(["zed"])
        try await wait { delegate.setup?.results["zed"] != nil }
        #expect(try zedAdapter(sandbox).read() == zedAdapter(sandbox).target(for: .reading))
        #expect(try ClaudeAdapter(sandbox: sandbox).read().isEmpty)
        #expect(try Preferences.load(from: sandbox).enabledApps == ["zed"])
        // 单独恢复后不再参与切换。
        delegate.restore(["zed"])
        try await wait { !delegate.isBusy }
        #expect(try zedAdapter(sandbox).read().isEmpty && delegate.enabled.isEmpty)
    }

    @Test func 旧版已接入的应用直接沿用() async throws {
        _ = NSApplication.shared
        let sandbox = try Sandbox.create(at: FileManager.default.temporaryDirectory.appending(path: "tintara-\(UUID().uuidString)"))
        defer { cleanUp(sandbox) }
        _ = try Engine(sandbox: sandbox, adapters: [zedAdapter(sandbox)]).apply(.nature, to: ["zed"])
        let delegate = try AppDelegate(sandbox: sandbox)
        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        try await wait { delegate.enabled == ["zed"] }
        #expect(delegate.setup == nil)
    }

    /// 只在设置 TINTARA_BENCH 时运行，数字要用正式构建测。
    @Test(.enabled(if: ProcessInfo.processInfo.environment["TINTARA_BENCH"] != nil)) func 耗时() async throws {
        let (delegate, sandbox) = try await start()
        defer { cleanUp(sandbox) }
        let engine = try Engine(sandbox: sandbox, adapters: [
            CodexAdapter(folder: sandbox.root.appending(path: "codex"), launchedAt: { nil }), ClaudeAdapter(sandbox: sandbox), zedAdapter(sandbox),
            WarpAdapter(folder: sandbox.root.appending(path: "warp"), isRunning: { false }),
            VSCodeAdapter(folder: sandbox.root.appending(path: "vscode"), isRunning: { false }),
        ])
        let ids = Set(engine.adapters.map(\.id)), clock = ContinuousClock()
        _ = engine.apply(.reading, to: ids)
        func report(_ name: String, _ times: [Duration]) {
            let sorted = times.map { Double($0.components.attoseconds) / 1e15 + Double($0.components.seconds) * 1000 }.sorted()
            print("BENCH \(name) n=\(sorted.count) 中位 \(sorted[sorted.count / 2]) P95 \(sorted[Int(Double(sorted.count) * 0.95)]) 最大 \(sorted.last!) ms")
        }
        report("五个应用一次写入", (0..<30).map { step in
            clock.measure { #expect(engine.apply(ThemeGroup.all[(step + 1) % ThemeGroup.all.count], to: ids).values.allSatisfy { $0 == .written }) }
        })
        var opens: [Duration] = []
        for _ in 0..<30 {
            let old = delegate.menu.items.first, begin = clock.now
            delegate.menuWillOpen(delegate.menu)
            while delegate.menu.items.first === old { await Task.yield() }
            opens.append(clock.now - begin)
        }
        report("打开菜单并刷新状态", opens)
    }

    @Test func 按安装清单识别联动模组() throws {
        let home = FileManager.default.temporaryDirectory.appending(path: "tintara-home-\(UUID().uuidString)")
        let folder = home.appending(path: ".claude/plugins")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }
        #expect(!AppInfo.hasClaudeMod(home: home))
        for (key, expected) in [("other@tintara", false), ("tintara@tintara", true)] {
            try Data(#"{"version":2,"plugins":{"\#(key)":[{"scope":"user"}]}}"#.utf8).write(to: folder.appending(path: "installed_plugins.json"))
            #expect(AppInfo.hasClaudeMod(home: home) == expected)
        }
    }

    @Test(arguments: Language.allCases) func 各语言菜单(language: Language) async throws {
        try await Language.$override.withValue(language) {
            let (delegate, sandbox) = try await start()
            defer { cleanUp(sandbox) }
            try press(L.reading, in: delegate.menu)
            try await wait { !delegate.isBusy && titles(delegate).contains(L.pair("Claude Code", L.saved(L.waitingForSessions))) }
            let all = titles(delegate) + delegate.menu.items.flatMap { $0.submenu?.items.map(\.title) ?? [] }
            #expect(all.contains(L.quit) && all.contains(L.include))
            if language == .en { #expect(!all.joined().unicodeScalars.contains { (0x3000...0x9FFF).contains($0.value) }) }
            if ProcessInfo.processInfo.environment["TINTARA_PREVIEW_DIR"] != nil { print("MENU \(language.rawValue)\n" + titles(delegate).joined(separator: "\n")) }
        }
    }

    @Test(arguments: Language.allCases, ["first", "manage", "result"]) func 接入窗口可渲染(language: Language, state: String) throws {
        try Language.$override.withValue(language) { try renderSetup(state, "setup-\(state)-\(language.rawValue).png") }
    }

    private func renderSetup(_ state: String, _ file: String) throws {
        _ = NSApplication.shared
        let obstacles = ["zed": L.notInstalled]
        let rows = AppInfo.all.map { SetupModel.Row(info: $0, version: "1.0", obstacle: obstacles[$0.id]) }
        let model = SetupModel(rows: rows, connected: state == "manage" ? ["claude", "zed"] : nil)
        #expect(model.chosen.contains("zed") == (state == "manage"))
        if state == "result" { model.results = ["codex": L.saved(L.restartCodex), "claude": L.saved(L.waitingForSessions)] }
        let view = NSHostingView(rootView: SetupView(model: model, submit: { _ in }, close: {}))
        view.appearance = NSAppearance(named: state == "manage" ? .darkAqua : .aqua)
        view.frame.size = view.fittingSize
        #expect(view.fittingSize.width == 520 && view.fittingSize.height < 700)
        let window = NSWindow(contentRect: view.frame, styleMask: .titled, backing: .buffered, defer: false)
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        if let folder = ProcessInfo.processInfo.environment["TINTARA_PREVIEW_DIR"] {
            try #require(bitmap.representation(using: .png, properties: [:])).write(to: URL(filePath: folder).appending(path: file))
        }
    }

    @Test(arguments: Language.allCases, ThemeGroup.all.map(\.id)) func 预览可渲染(language: Language, group: String) throws {
        try Language.$override.withValue(language) { try renderPreview(group, "preview-\(group)-\(language.rawValue).png") }
    }

    private func renderPreview(_ group: String, _ file: String) throws {
        let model = PreviewModel()
        model.selection = group
        let renderer = ImageRenderer(content: PreviewView(model: model) { _ in }.background(.white))
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
        if let folder = ProcessInfo.processInfo.environment["TINTARA_PREVIEW_DIR"] {
            try png.write(to: URL(filePath: folder).appending(path: file))
        }
    }
}

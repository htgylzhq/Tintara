import AppKit
import ServiceManagement
import SwiftUI
import TintaraCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let controller: Controller
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let menu = NSMenu()
    private lazy var opener = MenuOpener(frame: { [statusItem] in statusItem.button?.window?.frame }, open: { [weak self] in self?.openMenu() })
    private var snapshot = Snapshot(rows: [], current: nil, undoCount: 0, canRestore: false)
    private var failures: [String: String] = [:]
    private var pending: ThemeGroup?
    /// 选过 macOS 外观后，要让旧版固定过明暗的应用改为跟随。
    private var needsFollow = false
    private(set) var isBusy = false
    private var previewWindow: NSWindow?

    /// 为 nil 时不能切换 macOS 的外观。
    private let mac: MacAppearance?
    private var macFailed = false
    /// 旧版固定过明暗的应用将要变化时，询问怎么办。返回 nil 表示取消。
    var askUnpin: @MainActor (_ pinned: Appearance, _ mac: Appearance) -> Appearance? = AppDelegate.confirmUnpin

    private let sandbox: Sandbox
    private let isIsolated: Bool
    private var preferences: Preferences
    private(set) var setup: SetupModel?
    private var setupWindow: NSWindow?

    var enabled: Set<String> { Set(preferences.enabledApps ?? []) }

    init(sandbox: Sandbox, folders: Folders = Folders(), isIsolated: Bool = true, mac: MacAppearance? = nil) throws {
        self.sandbox = sandbox
        self.isIsolated = isIsolated
        self.mac = mac
        preferences = try Preferences.load(from: sandbox)
        controller = try Controller(sandbox: sandbox, folders: folders)
    }

    private func enable(_ ids: Set<String>) {
        preferences.enabledApps = ids.sorted()
        do { try preferences.save(to: sandbox) } catch { show(error) }
    }

    private func show(_ error: Error) {
        NSApp.activate()
        NSAlert(error: error).runModal()
    }

    func applicationDidFinishLaunching(_: Notification) {
        statusItem.button?.image = NSImage(systemSymbolName: "circle.lefthalf.filled", accessibilityDescription: "Tintara")
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.button?.target = self
        statusItem.button?.action = #selector(clickIcon)
        statusItem.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        rebuild()
        Task {
            snapshot = await controller.snapshot()
            if preferences.enabledApps == nil {
                // 升级前已经接入过的应用直接沿用，不再询问。
                if snapshot.managed.isEmpty { showSetup() } else { enable(snapshot.managed) }
            }
            rebuild()
        }
    }

    @objc private func clickIcon() {
        let isMouse = [.leftMouseDown, .rightMouseDown].contains(NSApp.currentEvent?.type)
        opener.start(at: isMouse ? NSEvent.mouseLocation : nil)
    }

    /// 只在弹出期间挂上菜单，否则系统会跳过 clickIcon 直接弹出。
    private func openMenu() {
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    func menuWillOpen(_: NSMenu) { refresh() }

    private func refresh() {
        Task {
            snapshot = await controller.snapshot()
            rebuild()
        }
    }

    // MARK: 菜单

    private func rebuild() {
        menu.removeAllItems()
        add(isIsolated ? L.isolated : "Tintara")
        menu.addItem(.separator())
        let selected = pending ?? snapshot.current
        for group in ThemeGroup.all {
            let item = add(L.pair(group.name, "\(group.light.name) / \(group.dark.name)"), #selector(selectGroup), group.id)
            item.state = selected == group ? .on : .off
        }
        menu.addItem(.separator())
        let mode = mac?.read().mode
        // 隔离实例不改 macOS，不算不支持。
        let note = macFailed ? L.failed(L.macUnchanged) : mac == nil && !isIsolated ? L.macUnavailable : nil
        add(note.map { L.pair(L.macAppearance, $0) } ?? L.macAppearance)
        for appearance in Appearance.allCases {
            let item = add(appearance.name, #selector(selectAppearance), appearance.rawValue)
            item.state = mode == appearance ? .on : .off
            item.isEnabled = mac != nil
        }
        menu.addItem(.separator())
        add(isBusy ? L.switching : L.appStatus)
        for row in snapshot.rows { menu.addItem(item(for: row)) }
        menu.addItem(.separator())
        add(L.preview, #selector(showPreview))
        add(L.manageAppsItem, #selector(showSetup)).isEnabled = !isBusy
        add(L.undo(snapshot.undoCount), #selector(undo)).isEnabled = snapshot.undoCount > 0 && !isBusy
        add(L.restoreAllItem, #selector(restoreAll)).isEnabled = snapshot.canRestore && !isBusy
        menu.addItem(.separator())
        let login = add(L.launchAtLogin, #selector(toggleLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        // 隔离实例不改系统登录项。
        login.isEnabled = !isIsolated
        add(L.quit, #selector(quit))
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector? = nil, _ value: String? = nil, to target: NSMenu? = nil) -> NSMenuItem {
        let item = (target ?? menu).addItem(withTitle: title, action: action, keyEquivalent: "")
        item.target = self
        item.representedObject = value
        item.isEnabled = action != nil
        return item
    }

    private func item(for row: AppRow) -> NSMenuItem {
        let isEnabled = enabled.contains(row.id)
        let text = isEnabled ? result(for: row) : L.notIncluded
        let item = NSMenuItem(title: L.pair(row.name, text), action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        add(L.include, #selector(toggleApp), row.id, to: submenu).state = isEnabled ? .on : .off
        if row.status == .conflict {
            add(L.keepMine, to: submenu)
            add(L.resync, #selector(resync), row.id, to: submenu).isEnabled = !isBusy && snapshot.current != nil
        }
        if snapshot.managed.contains(row.id) { add(L.restoreOneItem, #selector(restoreOne), row.id, to: submenu).isEnabled = !isBusy }
        item.submenu = submenu
        return item
    }

    private func result(for row: AppRow) -> String { failures[row.id].map(L.failed) ?? describe(row.status) }

    private func describe(_ status: Status) -> String {
        switch status {
        case .notManaged: L.notApplied
        case .saved(let next): L.saved(next)
        case .generated(let next): L.generated(next)
        case .drawn(let sessions, let note): L.drawn(sessions, note)
        case .conflict: L.conflict
        case .interrupted: L.interrupted
        case .failed(let reason): L.unreadable(reason)
        }
    }

    // MARK: 操作

    @objc private func selectGroup(_ sender: NSMenuItem) {
        guard let group = ThemeGroup.all.first(where: { $0.id == sender.representedObject as? String }) else { return }
        chooseTheme(group)
    }

    /// 旧版固定过明暗的应用会改为跟随 macOS，明暗因此要变时先问。
    private func chooseTheme(_ group: ThemeGroup) {
        if !isBusy, let look = mac?.read().look, let other = pinned.first(where: { $0 != look }) {
            guard let answer = askUnpin(other, look), answer == look || switchMac(to: answer) else { return }
        }
        choose(group)
    }

    @objc private func selectAppearance(_ sender: NSMenuItem) {
        guard let mode = (sender.representedObject as? String).flatMap(Appearance.init), switchMac(to: mode) else { return }
        // 正在写入时快照可能已经过时，等写完再处理。
        needsFollow = isBusy || !pinned.isEmpty
        if !isBusy, needsFollow { performPending() }
    }

    private func switchMac(to mode: Appearance) -> Bool {
        macFailed = mac?.set(mode) != true
        rebuild()
        return !macFailed
    }

    /// 有冲突的应用不会被写入，记录里的明暗也已过时，不算在内。
    private var pinned: [Appearance] {
        snapshot.rows.filter { enabled.contains($0.id) && $0.status != .conflict }.compactMap { snapshot.pinned[$0.id] }
    }

    private static func confirmUnpin(pinned: Appearance, mac: Appearance) -> Appearance? {
        let alert = NSAlert()
        alert.messageText = L.unpinTitle(mac)
        alert.informativeText = L.unpinText
        alert.addButton(withTitle: L.follow)
        alert.addButton(withTitle: L.switchMac(pinned))
        alert.addButton(withTitle: L.cancel)
        NSApp.activate()
        return switch alert.runModal() {
        case .alertFirstButtonReturn: mac
        case .alertSecondButtonReturn: pinned
        default: nil
        }
    }

    /// 连续点选时只执行最后一次选择。
    private func choose(_ group: ThemeGroup) {
        guard !enabled.isEmpty else { return showSetup() }
        pending = group
        performPending()
    }

    private func performPending() {
        perform { [self] in
            var results: [String: Outcome] = [:]
            while pending != nil || needsFollow {
                if let next = pending {
                    results = await controller.apply(next, to: enabled)
                    if pending == next { pending = nil }
                } else {
                    needsFollow = false
                    results.merge(await controller.follow(enabled)) { $1 }
                }
            }
            return results
        }
    }

    @objc private func toggleApp(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        enable(enabled.symmetricDifference([id]))
        rebuild()
    }

    @objc private func resync(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String, let current = snapshot.current else { return }
        perform { await self.controller.apply(current, to: [id], force: true) }
    }

    @objc private func undo() { perform { await self.controller.undo() } }

    @objc private func restoreAll() { confirmRestore(L.restoreAllTitle, Set(snapshot.rows.map(\.id))) }

    @objc private func restoreOne(_ sender: NSMenuItem) {
        guard let row = snapshot.rows.first(where: { $0.id == sender.representedObject as? String }) else { return }
        confirmRestore(L.restoreTitle(row.name), [row.id])
    }

    private func confirmRestore(_ title: String, _ ids: Set<String>) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = L.restoreText
        alert.addButton(withTitle: L.restore)
        alert.addButton(withTitle: L.cancel)
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        restore(ids)
    }

    func restore(_ ids: Set<String>) {
        perform { [self] in
            let results = await controller.restore(ids)
            enable(enabled.subtracting(results.filter { [.written, .unchanged].contains($0.value) }.keys))
            return results
        }
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
        } catch { show(error) }
        rebuild()
    }

    // MARK: 接入

    @objc private func showSetup() {
        if let setupWindow, setupWindow.isVisible {
            NSApp.activate()
            return setupWindow.makeKeyAndOrderFront(nil)
        }
        let model = SetupModel.detect(connected: preferences.enabledApps.map(Set.init))
        let view = SetupView(model: model, submit: { [weak self] in self?.connect($0) }, close: { [weak self] in self?.setupWindow?.close() })
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = "Tintara"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        setup = model
        setupWindow = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    /// 只写入新勾选的应用。取消勾选的停止同步，保留外观。
    func connect(_ chosen: Set<String>) {
        guard !isBusy else { return }
        let added = chosen.subtracting(enabled)
        enable(chosen)
        guard !added.isEmpty else {
            rebuild()
            setupWindow?.close()
            return
        }
        let group = snapshot.current ?? .reading
        perform { [self] in
            let results = await controller.apply(group, to: added)
            snapshot = await controller.snapshot()
            return results
        } then: { [self] in
            setup?.results = Dictionary(uniqueKeysWithValues: snapshot.rows.filter { added.contains($0.id) }.map { ($0.id, result(for: $0)) })
        }
    }

    private func perform(_ operation: @escaping @MainActor () async -> [String: Outcome], then finish: (@MainActor () -> Void)? = nil) {
        guard !isBusy else { return }
        isBusy = true
        rebuild()
        Task {
            for (id, outcome) in await operation() {
                if case .failed(let reason) = outcome { failures[id] = reason } else { failures[id] = nil }
            }
            snapshot = await controller.snapshot()
            isBusy = false
            rebuild()
            finish?()
            if pending != nil || needsFollow { performPending() }
        }
    }

    @objc private func showPreview() {
        if previewWindow == nil {
            let view = PreviewView(model: PreviewModel()) { [weak self] in self?.chooseTheme($0) }
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.title = L.previewTitle
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            previewWindow = window
        }
        NSApp.activate()
        previewWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

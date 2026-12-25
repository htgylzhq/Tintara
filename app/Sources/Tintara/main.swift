import AppKit
import TintaraCore

// 直接打开时使用真实配置，在用户选择应用之前不写入任何内容。
// 带 --sandbox 时是隔离模式，只有显式给出的目录才会被写入，带 --change-macos 才能切换 macOS 的外观。
func option(_ name: String) -> URL? {
    let arguments = CommandLine.arguments
    guard let index = arguments.firstIndex(of: name), arguments.count > index + 1 else { return nil }
    return URL(filePath: arguments[index + 1])
}

let isolated = option("--sandbox")
let app = NSApplication.shared
app.setActivationPolicy(.accessory)

// 两个正式实例会同时改同一份记录。
if isolated == nil, let bundle = Bundle.main.bundleIdentifier,
   NSRunningApplication.runningApplications(withBundleIdentifier: bundle).contains(where: { $0 != .current }) {
    exit(0)
}

do {
    let root = isolated ?? URL.applicationSupportDirectory.appending(path: "Tintara")
    let folders = isolated == nil
        ? Folders.real
        : Folders(codex: option("--codex-home"), zed: option("--zed-config"), warp: option("--warp-home"), vscode: option("--vscode-user"))
    let changesMac = isolated == nil || CommandLine.arguments.contains("--change-macos")
    let delegate = try AppDelegate(sandbox: Sandbox.create(at: root), folders: folders, isIsolated: isolated != nil, mac: changesMac ? .system : nil)
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
} catch {
    let alert = NSAlert()
    alert.messageText = L.cannotStart
    alert.informativeText = "\(L.noDataFolder)\n\(error)"
    app.activate()
    alert.runModal()
    exit(65)
}

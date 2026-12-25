import AppKit

/// 换到另一块屏幕后第一次点击时，系统给的图标位置还是旧的，约 0.1 秒后才更新。
/// 立刻弹出会让菜单偏离图标，所以等图标位置包含点击处再弹出。
@MainActor
final class MenuOpener: NSObject {
    private let frame: () -> NSRect?
    private let open: () -> Void
    private var click = NSPoint.zero
    private var retries = 0

    init(frame: @escaping () -> NSRect?, open: @escaping () -> Void) {
        self.frame = frame
        self.open = open
    }

    /// 不是鼠标点击时（例如旁白）传 nil，直接弹出。
    func start(at click: NSPoint?) {
        NSObject.cancelPreviousPerformRequests(withTarget: self)
        guard let click else { return open() }
        self.click = click
        retries = 30
        check()
    }

    @objc private func check() {
        // 放宽 2 点，点在屏幕最上缘也算点中。
        if let frame = frame(), !frame.insetBy(dx: -2, dy: -2).contains(click), retries > 0 {
            retries -= 1
            // 不能用 Task：从主队列弹出菜单会堵住主队列，菜单打开时就无法刷新状态。
            perform(#selector(check), with: nil, afterDelay: 0.01, inModes: [.common])
        } else {
            open()
        }
    }
}

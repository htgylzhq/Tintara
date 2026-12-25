import AppKit
import Testing
@testable import Tintara

@MainActor
struct MenuOpenerTests {
    private let icon = NSRect(x: 1102, y: 2310, width: 38, height: 30), stale = NSRect(x: 1324, y: 2310, width: 38, height: 30)
    private let click = NSPoint(x: 1121, y: 2322)

    @MainActor private final class Probe {
        var frame: NSRect
        var opened: [NSRect] = []
        var reads = 0
        var onRead: (Probe) -> Void = { _ in }
        init(_ frame: NSRect) { self.frame = frame }
        lazy var opener = MenuOpener(frame: { self.reads += 1; self.onRead(self); return self.frame }, open: { self.opened.append(self.frame) })
    }

    private func wait(_ probe: Probe) async throws {
        for _ in 0..<300 where probe.opened.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
    }

    @Test func 位置正确或不是鼠标点击时立即弹出() {
        let mouse = Probe(icon), keyboard = Probe(stale)
        mouse.opener.start(at: click)
        keyboard.opener.start(at: nil)
        #expect(mouse.opened == [icon] && keyboard.opened == [stale])
    }

    @Test func 图标位置过时时等更新后才弹出() async throws {
        let probe = Probe(stale)
        probe.onRead = { [icon] in if $0.reads == 5 { $0.frame = icon } }
        probe.opener.start(at: click)
        #expect(probe.opened.isEmpty)
        try await wait(probe)
        #expect(probe.opened == [icon])
    }

    @Test func 位置一直不更新时仍会弹出一次() async throws {
        let probe = Probe(stale)
        probe.opener.start(at: click)
        try await wait(probe)
        try await Task.sleep(for: .milliseconds(50))
        #expect(probe.opened == [stale])
    }
}

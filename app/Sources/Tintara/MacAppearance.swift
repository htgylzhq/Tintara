import Foundation
import TintaraCore

/// macOS 自己的外观模式。每次都读系统现值，不另存一份，用户在别处切换也不会不一致。
struct MacAppearance: Sendable {
    struct State: Sendable, Equatable {
        var isAutomatic, isDark: Bool

        var mode: Appearance { isAutomatic ? .automatic : look }
        /// 眼下实际显示的明暗。
        var look: Appearance { isDark ? .dark : .light }
    }

    let read: @Sendable () -> State
    let write: @Sendable (State) -> Void

    /// 返回系统是否真的变成了所选模式。
    func set(_ mode: Appearance) -> Bool {
        write(State(isAutomatic: mode == .automatic, isDark: mode == .automatic ? read().isDark : mode == .dark))
        return read().mode == mode
    }

    /// 公开接口不能设置“自动”，切换明暗还要“自动化”授权，所以用系统私有函数。任何一个找不到就为 nil。
    static let system: MacAppearance? = {
        typealias Get = @convention(c) @Sendable () -> Int32
        typealias GetFlag = @convention(c) @Sendable () -> Bool
        typealias Set = @convention(c) @Sendable (Int32) -> Void
        typealias SetFlag = @convention(c) @Sendable (Bool) -> Void
        guard let library = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
              let theme = dlsym(library, "SLSGetAppearanceThemeLegacy"),
              let automatic = dlsym(library, "SLSGetAppearanceThemeSwitchesAutomatically"),
              let setTheme = dlsym(library, "SLSSetAppearanceThemeLegacy"),
              let setAutomatic = dlsym(library, "SLSSetAppearanceThemeSwitchesAutomatically")
        else { return nil }
        let get = unsafeBitCast(theme, to: Get.self), getFlag = unsafeBitCast(automatic, to: GetFlag.self)
        let set = unsafeBitCast(setTheme, to: Set.self), setFlag = unsafeBitCast(setAutomatic, to: SetFlag.self)
        return MacAppearance(
            read: { State(isAutomatic: getFlag(), isDark: get() == 1) },
            write: { state in
                setFlag(state.isAutomatic)
                // 自动模式下由系统决定明暗。
                if !state.isAutomatic { set(state.isDark ? 1 : 0) }
            })
    }()
}

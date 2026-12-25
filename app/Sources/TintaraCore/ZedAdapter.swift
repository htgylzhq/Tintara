import Foundation

/// 首次接入时把设置中的 theme 指向 Tintara 主题，之后换主题只改主题文件，换明暗才改设置，运行中的 Zed 会即时刷新。
public struct ZedAdapter: Adapter {
    public let id = "zed"
    public let name = "Zed"
    /// 换了配置目录就是另一份记录，不沿用旧目录的原值。
    public var recordKey: String { "zed:\(folder.standardizedFileURL.path)" }
    /// Zed 配置目录，只会读写其中的 settings.json 和 themes/tintara.json。
    let folder: URL
    let isRunning: @Sendable () -> Bool

    private static let theme = "file"
    private static let setting = "settings.theme"
    static func settingValue(_ appearance: Appearance) -> String { """
    {
        "mode": "\(appearance.rawValue)",
        "light": "\(appearance == .system ? ZedTheme.light : ZedTheme.fixedLight)",
        "dark": "\(appearance == .system ? ZedTheme.dark : ZedTheme.fixedDark)"
      }
    """ }

    public init(folder: URL, isRunning: @escaping @Sendable () -> Bool) {
        self.folder = folder
        self.isRunning = isRunning
    }

    private var themeFile: ConfigFile { ConfigFile(url: folder.appending(path: "themes/tintara.json")) }
    private var settingsFile: ConfigFile { ConfigFile(url: folder.appending(path: "settings.json")) }

    public func target(for selection: Selection) throws -> Fields {
        [Self.theme: try ZedTheme.file(for: selection.group), Self.setting: Self.settingValue(selection.appearance)]
    }

    public func read() throws -> Fields { try fields(in: settingsFile.text()) }

    private func fields(in settings: String?) throws -> Fields {
        var fields = Fields()
        fields[Self.theme] = try themeFile.text()
        fields[Self.setting] = try JSONCObject(settings ?? "{\n}\n", key: "theme").rawValue
        return fields
    }

    public func edits(to fields: Fields, from expected: Fields) throws -> [Edit] {
        let old = try settingsFile.text()
        guard try self.fields(in: old) == expected else { throw AdapterError.changedMeanwhile }
        let theme = Edit(file: themeFile, old: expected[Self.theme], new: fields[Self.theme])
        var setting: [Edit] = []
        if fields[Self.setting] != expected[Self.setting] {
            setting = [Edit(file: settingsFile, old: old, new: try JSONCObject(old ?? "{\n}\n", key: "theme").replacing(with: fields[Self.setting]))]
        }
        // 主题先就位再让设置引用它，移除时顺序相反。
        return theme.new == nil ? setting + [theme] : [theme] + setting
    }

    public func status(writtenAt _: Date?) -> Status { .saved(isRunning() ? L.refreshes(name) : L.onNextLaunch) }
}

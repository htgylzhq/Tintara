import Foundation

/// 首次接入时装好全部主题文件，之后每次切换只改 settings.toml 的主题项，Warp 会热加载这份文件。
public struct WarpAdapter: Adapter {
    public let id = "warp"
    public let name = "Warp"
    public var recordKey: String { "warp:\(folder.standardizedFileURL.path)" }
    /// `~/.warp`，只会读写 settings.toml 和 themes/tintara-*.yaml。
    let folder: URL
    let isRunning: @Sendable () -> Bool
    var installDelay: TimeInterval = 2

    /// 0.4.0 及更早把全部主题文件拼成这一项。
    private static let joined = "themes"
    private static let table = "appearance.themes"
    private static let keys = ["theme", "system_theme", "selected_system_themes"]

    public init(folder: URL, isRunning: @escaping @Sendable () -> Bool) {
        self.folder = folder
        self.isRunning = isRunning
    }

    private var settings: ConfigFile { ConfigFile(url: folder.appending(path: "settings.toml")) }

    public func target(for group: ThemeGroup) -> Fields {
        let light = reference(group, .light), dark = reference(group, .dark)
        return Self.files.merging([
            "theme": light,
            "system_theme": "true",
            "selected_system_themes": "{ dark = \(dark), light = \(light) }",
        ]) { $1 }
    }

    private func reference(_ group: ThemeGroup, _ look: Appearance) -> String {
        // Warp 按完整路径匹配主题，并且不展开 ~，找不到时会退回黑色的 dark。
        let path = folder.appending(path: "themes/\(WarpTheme.fileName(group, look))").path
        return "{ custom = { name = \"\(WarpTheme.name(group, look))\", path = \"\(path)\" } }"
    }

    public func read() throws -> Fields {
        var fields = try values(in: settings.text() ?? "")
        for path in Self.files.keys { fields[path] = try file(path).text() }
        return fields
    }

    /// 每个主题文件单独作为一个字段，键是相对路径，这样已有的同名文件也能原样还原。
    private static let files = Dictionary(uniqueKeysWithValues: WarpTheme.files.map { ("themes/\($0.name)", $0.text) })

    private func file(_ path: String) -> ConfigFile { ConfigFile(url: folder.appending(path: path)) }

    public func migrated(_ fields: Fields) -> Fields {
        guard let text = fields[Self.joined] else { return fields }
        var result = fields
        result[Self.joined] = nil
        let starts = text.matches(of: /(?m)^name: Tintara ([a-z]+) (light|dark)$/)
        for (index, start) in starts.enumerated() {
            let end = index + 1 < starts.count ? starts[index + 1].range.lowerBound : text.endIndex
            result["themes/tintara-\(start.1)-\(start.2).yaml"] = String(text[start.range.lowerBound..<end])
        }
        // 旧版本没有记下这些文件原来各是什么，已经无从还原。保留现有文件，不删除。
        if starts.first?.range.lowerBound != text.startIndex { result.merge(Self.files) { $1 } }
        return result
    }

    private func values(in text: String) throws -> Fields {
        let table = try TOMLTable(text, path: Self.table)
        var fields = Fields()
        for key in Self.keys { fields[key] = try table.rawValue(key).map { canonical($0, for: key) } }
        return fields
    }

    /// Warp 保存设置时可能改写空格、键序，或把路径缩成文件名，内容相同就不算用户改动。
    private func canonical(_ raw: String, for key: String) -> String {
        guard raw.contains("Tintara"), let found = meaning(raw) else { return raw }
        // 旧版固定为深色时，theme 指向的是深色主题。
        let known = ThemeGroup.all.flatMap { [target(for: $0)[key], key == "theme" ? reference($0, .dark) : nil] }.compactMap { $0 }
        return known.first { meaning($0) == found } ?? raw
    }

    private func meaning(_ raw: String) -> TOMLValue? {
        TOMLValue(raw)?.mapStrings { [prefix = folder.path + "/themes/"] in $0.hasPrefix(prefix) ? String($0.dropFirst(prefix.count)) : $0 }
    }

    public func edits(to fields: Fields, from expected: Fields) throws -> [Edit] {
        let old = try settings.text()
        guard try read() == expected else { throw AdapterError.changedMeanwhile }
        var table = try TOMLTable(old ?? "", path: Self.table)
        for key in Self.keys.reversed() where fields[key] != expected[key] { try table.setRaw(key, to: fields[key]) }
        guard try values(in: table.text) == fields.filter({ Self.keys.contains($0.key) }) else { throw AdapterError.invalid(L.unexpectedResult) }
        // 主题文件先就位再让设置引用，移除时顺序相反。
        let changes = Self.files.keys.sorted().filter { fields[$0] != expected[$0] }
            .map { Edit(file: file($0), old: expected[$0], new: fields[$0]) }
        var installs = changes.filter { $0.new != nil }
        // Warp 异步载入新文件。设置先生效的话会找不到主题，所以只在首次安装时等一下。
        if !installs.isEmpty, isRunning() { installs[installs.count - 1].settle = installDelay }
        let setting = table.text == old ?? "" ? [] : [Edit(file: settings, old: old, new: table.text)]
        return installs + setting + changes.filter { $0.new == nil }
    }

    public func status(writtenAt _: Date?) -> Status { .saved(isRunning() ? L.warpReloads : L.onNextLaunch) }
}

/// Warp 主题文件。所有组的明暗两套都固定不变。
enum WarpTheme {
    static let files: [(name: String, text: String)] = ThemeGroup.all.flatMap { group in
        [Appearance.light, .dark].map { (fileName(group, $0), text(group, $0)) }
    }

    static func name(_ group: ThemeGroup, _ look: Appearance) -> String { "Tintara \(group.id) \(look.rawValue)" }
    static func fileName(_ group: ThemeGroup, _ look: Appearance) -> String { "tintara-\(group.id)-\(look.rawValue).yaml" }

    private static func text(_ group: ThemeGroup, _ look: Appearance) -> String {
        let isDark = look == .dark, palette = isDark ? group.dark : group.light, hues = palette.hues
        let muted = ZedTheme.muted(palette)
        // 黑白两色也要在背景上看得清，所以不用纯黑纯白。
        func colors(black: String, white: String) -> String {
            [("black", black), ("red", hues.red), ("green", hues.green), ("yellow", hues.yellow),
             ("blue", hues.blue), ("magenta", hues.purple), ("cyan", hues.cyan), ("white", white)]
                .map { "    \($0.0): \'\($0.1)\'\n" }.joined()
        }
        return """
        name: \(name(group, look))
        accent: \'\(palette.accent)\'
        cursor: \'\(palette.accent)\'
        background: \'\(palette.surface)\'
        foreground: \'\(palette.ink)\'
        details: \(isDark ? "darker" : "lighter")
        terminal_colors:
          normal:
        \(colors(black: isDark ? muted : palette.ink, white: isDark ? palette.ink : muted))  bright:
        \(colors(black: muted, white: palette.ink))
        """
    }
}

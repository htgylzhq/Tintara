import Foundation

/// 只替换 config.toml 里的明暗模式，以及两套外观的表面、文字和强调色，其余字节不动。Codex 重启后才会读取。
/// 不启动 Codex 自带的配置服务：它会在 CODEX_HOME 里同步插件，可能干扰正在运行的 Codex。
public struct CodexAdapter: Adapter {
    public let id = "codex"
    public let name = "Codex"
    public var recordKey: String { "codex:\(folder.standardizedFileURL.path)" }
    /// CODEX_HOME，只会读写其中的 config.toml。
    let folder: URL
    /// Codex 桌面版的启动时间，未运行时为 nil。
    let launchedAt: @Sendable () -> Date?

    private static let mode = "appearanceTheme"
    private static let modeKey = "desktop.appearanceTheme"
    private static let looks = ["appearanceLightChromeTheme", "appearanceDarkChromeTheme"]
    private static let names = ["surface", "ink", "accent", "accentSource"]

    public init(folder: URL, launchedAt: @escaping @Sendable () -> Date?) {
        self.folder = folder
        self.launchedAt = launchedAt
    }

    public var addedKeys: [String] { [Self.modeKey] }

    private var file: ConfigFile { ConfigFile(url: folder.appending(path: "config.toml")) }

    public func target(for selection: Selection) -> Fields {
        let group = selection.group
        var fields = [Self.modeKey: selection.appearance.rawValue]
        for (look, palette) in zip(Self.looks, [group.light, group.dark]) {
            for (name, value) in zip(Self.names, [palette.surface, palette.ink, palette.accent, "custom"]) {
                fields["desktop.\(look).\(name)"] = value
            }
        }
        return fields
    }

    public func read() throws -> Fields { try Self.fields(in: file.text() ?? "") }

    public func edits(to fields: Fields, from expected: Fields) throws -> [Edit] {
        let old = try file.text()
        guard try Self.fields(in: old ?? "") == expected else { throw AdapterError.changedMeanwhile }
        var text = old ?? ""
        if fields[Self.modeKey] != expected[Self.modeKey] {
            var table = try TOMLTable(text, path: "desktop")
            try table.set(Self.mode, to: fields[Self.modeKey])
            text = table.text
        }
        for look in Self.looks {
            var table = try TOMLTable(text, path: "desktop.\(look)")
            for name in Self.names.reversed() {
                let key = "desktop.\(look).\(name)"
                if fields[key] != expected[key] { try table.set(name, to: fields[key]) }
            }
            text = table.text
        }
        guard try Self.fields(in: text) == fields else { throw AdapterError.invalid(L.unexpectedResult) }
        return [Edit(file: file, old: old, new: text)]
    }

    public func status(writtenAt: Date?) -> Status {
        guard let launched = launchedAt() else { return .saved(L.onNextLaunch) }
        guard let writtenAt else { return .saved(L.sameAsBefore) }
        return .saved(launched > writtenAt ? L.codexRestarted : L.restartCodex)
    }

    private static func fields(in text: String) throws -> Fields {
        var fields = Fields()
        fields[modeKey] = try TOMLTable(text, path: "desktop").value(mode)
        // 出现在别处说明写法超出预期，再插入一次会重复定义。
        guard fields[modeKey] != nil || !text.contains(mode) else { throw AdapterError.invalid(L.misplaced(mode)) }
        for look in looks {
            let table = try TOMLTable(text, path: "desktop.\(look)")
            for name in names {
                guard let value = try table.value(name) else { continue }
                // Codex 界面会把颜色改成小写，大小写不算用户改动。
                fields["desktop.\(look).\(name)"] = value.hasPrefix("#") ? value.uppercased() : value
            }
        }
        return fields
    }
}

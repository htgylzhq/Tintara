import Foundation

/// 只改用户 settings.json 里与主题有关的顶层键，一次写完，运行中的 VS Code 会即时刷新。
public struct VSCodeAdapter: Adapter {
    public let id = "vscode"
    public let name = "VS Code"
    public var recordKey: String { "vscode:\(folder.standardizedFileURL.path)" }
    /// VS Code 的 User 目录，只会读写其中的 settings.json。
    let folder: URL
    let isRunning: @Sendable () -> Bool

    private static let custom = ["workbench.colorCustomizations", "editor.tokenColorCustomizations", "editor.semanticTokenColorCustomizations"]
    private static let keys = [
        "workbench.colorTheme", "window.autoDetectColorScheme", "workbench.preferredLightColorTheme", "workbench.preferredDarkColorTheme",
    ] + custom

    public init(folder: URL, isRunning: @escaping @Sendable () -> Bool) {
        self.folder = folder
        self.isRunning = isRunning
    }

    private var settings: ConfigFile { ConfigFile(url: folder.appending(path: "settings.json")) }

    public func target(for selection: Selection) throws -> Fields {
        let group = selection.group, light = "\"\(VSCodeTheme.light)\"", dark = "\"\(VSCodeTheme.dark)\""
        return [
            Self.keys[0]: selection.appearance == .dark ? dark : light,
            Self.keys[1]: selection.appearance == .system ? "true" : "false",
            Self.keys[2]: light,
            Self.keys[3]: dark,
            Self.custom[0]: try VSCodeTheme.colors(for: group),
            Self.custom[1]: try VSCodeTheme.tokens(for: group),
            Self.custom[2]: try VSCodeTheme.semantic(for: group),
        ]
    }

    public func read() throws -> Fields { try values(in: settings.text() ?? "{\n}\n") }

    private func values(in text: String) throws -> Fields {
        var fields = Fields()
        for key in Self.keys { fields[key] = try JSONCObject(text, key: key).rawValue }
        return fields
    }

    /// 不合并用户自己写的颜色，也不覆盖它们。
    public func admit(_ current: Fields, written: Fields?) throws {
        let known = try ThemeGroup.all.map { try target(for: $0) } + [written].compactMap { $0 }
        for key in Self.custom {
            guard let value = current[key], !known.contains(where: { $0[key] == value }) else { continue }
            // 用户在 Tintara 写的颜色上做过修改，并明确选择重新同步时可以覆盖，之后能撤销。
            let isEdited = written != nil && value.contains("[\(VSCodeTheme.light)]") && value.contains("[\(VSCodeTheme.dark)]")
            guard isEdited else { throw AdapterError.invalid(L.hasCustomColors(key)) }
        }
    }

    public func edits(to fields: Fields, from expected: Fields) throws -> [Edit] {
        let old = try settings.text()
        var text = old ?? "{\n}\n"
        guard try values(in: text) == expected else { throw AdapterError.changedMeanwhile }
        // 新键都插在开头，移除时从最靠前的开始，才能逐字节还原。
        for key in Self.keys.reversed() where fields[key] != nil && fields[key] != expected[key] {
            text = try JSONCObject(text, key: key).replacing(with: fields[key])
        }
        for key in Self.keys where fields[key] == nil && expected[key] != nil {
            text = try JSONCObject(text, key: key).replacing(with: nil)
        }
        guard try values(in: text) == fields else { throw AdapterError.invalid(L.unexpectedResult) }
        return [Edit(file: settings, old: old, new: text)]
    }

    public func status(writtenAt _: Date?) -> Status { .saved(isRunning() ? L.refreshes(name) : L.onNextLaunch) }
}

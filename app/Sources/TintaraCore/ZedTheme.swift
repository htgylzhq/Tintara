import Foundation

/// 由三个基准色和语法色推导 Zed 主题。未列出的键由 Zed 使用默认值。
enum ZedTheme {
    static let light = "Tintara Light"
    static let dark = "Tintara Dark"
    /// 强制明暗时用另一组名字，内容相同。Zed 1.33 按主题名判断要不要重画，
    /// 同名时“深色 → 跟随系统 → 深色”会漏掉最后一次。
    static let fixedLight = "Tintara Light (Fixed)"
    static let fixedDark = "Tintara Dark (Fixed)"

    static func file(for group: ThemeGroup) throws -> String {
        let root: [String: Any] = [
            "$schema": "https://zed.dev/schema/themes/v0.2.0.json", "name": "Tintara", "author": "Tintara",
            "themes": [
                ["name": light, "appearance": "light", "style": style(group.light)],
                ["name": dark, "appearance": "dark", "style": style(group.dark)],
                ["name": fixedLight, "appearance": "light", "style": style(group.light)],
                ["name": fixedDark, "appearance": "dark", "style": style(group.dark)],
            ],
        ]
        let data = try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return String(decoding: data, as: UTF8.self) + "\n"
    }

    /// 在背景上直接显示的文字颜色，测试会检查对比度。
    static func textColors(_ palette: Palette) -> [String: String] {
        let hues = palette.hues
        return [
            "text": palette.ink, "muted": muted(palette), "accent": palette.accent,
            "red": hues.red, "green": hues.green, "yellow": hues.yellow, "blue": hues.blue, "purple": hues.purple, "cyan": hues.cyan,
        ]
    }

    static func chrome(_ palette: Palette) -> String { mix(palette.surface, palette.ink, 0.03) }

    /// 最多向背景减淡 18%，正文对比度本来就低的配色少减一些。
    static func muted(_ palette: Palette) -> String {
        let steps = stride(from: 18, through: 0, by: -1).lazy.map { mix(palette.ink, palette.surface, Double($0) / 100) }
        return steps.first { contrast($0, chrome(palette)) >= 4.5 } ?? palette.ink
    }

    static func contrast(_ a: String, _ b: String) -> Double {
        let pair = [a, b].map { hex in
            let parts = channels(hex).map { $0 / 255 }.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2]
        }.sorted()
        return (pair[1] + 0.05) / (pair[0] + 0.05)
    }

    private static func style(_ palette: Palette) -> [String: Any] {
        let surface = palette.surface, ink = palette.ink, accent = palette.accent, hues = palette.hues
        let muted = muted(palette), faint = mix(ink, surface, 0.45)
        let chrome = chrome(palette), raised = mix(surface, ink, 0.07)
        let border = mix(surface, ink, 0.18), line = mix(surface, ink, 0.05)

        var style: [String: Any] = [
            "background": chrome, "surface.background": chrome, "elevated_surface.background": surface,
            "border": border, "border.variant": mix(surface, ink, 0.11), "border.focused": accent, "border.selected": accent,
            "element.background": raised, "element.hover": ink + "14", "element.active": ink + "24", "element.selected": ink + "1F",
            "ghost_element.hover": ink + "12", "ghost_element.active": ink + "24", "ghost_element.selected": ink + "1F",
            "drop_target.background": accent + "33",
            "text": ink, "text.muted": muted, "text.placeholder": faint, "text.disabled": faint, "text.accent": accent,
            "icon": ink, "icon.muted": muted, "icon.accent": accent, "link_text.hover": accent,
            "title_bar.background": chrome, "title_bar.inactive_background": chrome, "status_bar.background": chrome,
            "toolbar.background": surface, "panel.background": chrome, "panel.focused_border": accent,
            "tab_bar.background": chrome, "tab.inactive_background": chrome, "tab.active_background": surface,
            "search.match_background": hues.yellow + "4D",
            "scrollbar.thumb.background": ink + "33", "scrollbar.thumb.hover_background": ink + "4D",
            "scrollbar.track.background": "#00000000",
            "editor.background": surface, "editor.gutter.background": surface, "editor.foreground": ink,
            "editor.subheader.background": chrome, "editor.active_line.background": line,
            "editor.line_number": faint, "editor.active_line_number": ink, "editor.wrap_guide": border,
            "terminal.background": surface, "terminal.foreground": ink,
            "players": [["cursor": accent, "background": accent, "selection": accent + "3D"]],
            "syntax": syntax(palette, muted: muted),
        ]
        let ansi = [
            ("black", ink), ("red", hues.red), ("green", hues.green), ("yellow", hues.yellow),
            ("blue", hues.blue), ("magenta", hues.purple), ("cyan", hues.cyan), ("white", muted),
        ]
        for (name, color) in ansi {
            style["terminal.ansi.\(name)"] = color
            style["terminal.ansi.bright_\(name)"] = color
        }
        let states = [
            ("created", hues.green), ("success", hues.green), ("modified", hues.yellow), ("warning", hues.yellow),
            ("deleted", hues.red), ("error", hues.red), ("conflict", hues.purple), ("renamed", hues.blue), ("info", hues.blue),
            ("hint", muted), ("ignored", faint), ("hidden", faint), ("predictive", faint), ("unreachable", faint),
        ]
        for (name, color) in states {
            style[name] = color
            style["\(name).background"] = color + "26"
            style["\(name).border"] = color + "66"
        }
        return style
    }

    private static func syntax(_ palette: Palette, muted: String) -> [String: Any] {
        let hues = palette.hues
        let roles: [(String, [String])] = [
            (hues.purple, ["keyword", "preproc"]),
            (hues.green, ["string", "string.escape", "string.regex", "string.special", "text.literal"]),
            (hues.yellow, ["number", "boolean", "constant", "attribute"]),
            (hues.blue, ["function", "constructor", "link_uri", "title"]),
            (hues.cyan, ["type", "enum", "variant", "namespace", "label"]),
            (hues.red, ["tag", "variable.special"]),
            (palette.accent, ["link_text", "emphasis", "emphasis.strong"]),
            (palette.ink, ["variable", "property", "primary", "embedded", "operator"]),
            (muted, ["punctuation", "punctuation.bracket", "punctuation.delimiter", "punctuation.list_marker", "punctuation.special"]),
        ]
        var result: [String: Any] = [:]
        for (color, names) in roles { for name in names { result[name] = ["color": color] } }
        for name in ["comment", "comment.doc"] { result[name] = ["color": muted, "font_style": "italic"] }
        return result
    }

    static func mix(_ from: String, _ to: String, _ share: Double) -> String {
        let (a, b) = (channels(from), channels(to))
        return "#" + zip(a, b).map { String(format: "%02X", Int(($0 + ($1 - $0) * share).rounded())) }.joined()
    }

    static func channels(_ hex: String) -> [Double] {
        let value = Int(hex.dropFirst().prefix(6), radix: 16) ?? 0
        return [value >> 16 & 255, value >> 8 & 255, value & 255].map(Double.init)
    }
}

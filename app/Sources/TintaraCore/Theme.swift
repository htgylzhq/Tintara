public struct Palette: Sendable, Equatable {
    /// 专有名称不翻译，其余按界面语言显示。
    enum Label: Sendable, Equatable { case proper(String), parchment, sage }

    let label: Label
    public let surface, ink, accent: String
    /// 语法、终端和 Git 状态用色。
    let hues: Hues

    public var name: String {
        switch label {
        case .proper(let name): name
        case .parchment: L.parchment
        case .sage: L.sage
        }
    }
}

struct Hues: Sendable, Equatable {
    let red, green, yellow, blue, purple, cyan: String

    static let onLight = Hues(
        red: "#A42528", green: "#23601F", yellow: "#774D15", blue: "#1F5687", purple: "#5437B8", cyan: "#0F5F5B")
    static let everforest = Hues(
        red: "#EA9193", green: "#A7C080", yellow: "#DBBC7F", blue: "#7FBBB3", purple: "#D699B6", cyan: "#83C092")
    static let nord = Hues(
        red: "#DB8F97", green: "#A3BE8C", yellow: "#EBCB8B", blue: "#8FB0D2", purple: "#C8A5C2", cyan: "#8FBCBB")
    // 以下四套取自各主题家族，浅色和 Gruvbox 的红色为满足对比度做过加深或提亮。
    static let solarized = Hues(
        red: "#CD2E2C", green: "#647300", yellow: "#886700", blue: "#1F71AA", purple: "#6166B0", cyan: "#1F7770")
    static let gruvbox = Hues(
        red: "#FC6857", green: "#B8BB26", yellow: "#FABD2F", blue: "#83A598", purple: "#D3869B", cyan: "#8EC07C")
    static let latte = Hues(
        red: "#D00F38", green: "#2F7620", yellow: "#915C13", blue: "#1C5FE4", purple: "#8538EA", cyan: "#127379")
    static let tokyoNight = Hues(
        red: "#F7768E", green: "#9ECE6A", yellow: "#E0AF68", blue: "#7AA2F7", purple: "#BB9AF7", cyan: "#7DCFFF")
}

/// 外观模式。强制浅色或深色只作用于各应用，不改系统外观。
public enum Appearance: String, Sendable, CaseIterable {
    case system, light, dark

    public var name: String {
        switch self {
        case .system: L.system
        case .light: L.light
        case .dark: L.dark
        }
    }
}

public struct Selection: Sendable, Equatable {
    public var group: ThemeGroup
    public var appearance: Appearance

    public init(_ group: ThemeGroup, _ appearance: Appearance = .system) {
        self.group = group
        self.appearance = appearance
    }

    static let all = ThemeGroup.all.flatMap { group in Appearance.allCases.map { Selection(group, $0) } }
}

public struct ThemeGroup: Sendable, Equatable, Identifiable {
    /// 同时是 Claude 桥接白名单中的主题名。
    public let id: String
    public let light, dark: Palette

    public var name: String {
        switch id {
        case Self.nature.id: L.nature
        case Self.retro.id: L.retro
        case Self.soft.id: L.soft
        default: L.reading
        }
    }

    public static let reading = ThemeGroup(
        id: "parchment",
        light: Palette(label: .parchment, surface: "#F4ECD8", ink: "#50483B", accent: "#8B5E3C", hues: .onLight),
        dark: Palette(label: .proper("Everforest Dark"), surface: "#2D353B", ink: "#D3C6AA", accent: "#A7C080", hues: .everforest))
    public static let nature = ThemeGroup(
        id: "sage",
        light: Palette(label: .sage, surface: "#CCE8CF", ink: "#304535", accent: "#23634D", hues: .onLight),
        dark: Palette(label: .proper("Nord"), surface: "#2E3440", ink: "#D8DEE9", accent: "#88C0D0", hues: .nord))
    public static let retro = ThemeGroup(
        id: "solar",
        light: Palette(label: .proper("Solarized Light"), surface: "#FDF6E3", ink: "#586E75", accent: "#196BA2", hues: .solarized),
        dark: Palette(label: .proper("Gruvbox Dark"), surface: "#282828", ink: "#EBDBB2", accent: "#FABD2F", hues: .gruvbox))
    public static let soft = ThemeGroup(
        id: "latte",
        light: Palette(label: .proper("Catppuccin Latte"), surface: "#EFF1F5", ink: "#4C4F69", accent: "#783BC1", hues: .latte),
        dark: Palette(label: .proper("Tokyo Night"), surface: "#1A1B26", ink: "#C0CAF5", accent: "#7AA2F7", hues: .tokyoNight))
    public static let all = [reading, nature, retro, soft]
}

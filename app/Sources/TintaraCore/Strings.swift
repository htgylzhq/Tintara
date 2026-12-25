import Foundation

public enum Language: String, Sendable, CaseIterable {
    // 都不匹配时用第一个。
    case en, zhHans = "zh-Hans", ja

    /// 测试时临时指定语言。
    @TaskLocal static var override: Language?

    /// 跟随 macOS 的语言设置，包括“系统设置”里给单个应用指定的语言。
    static let preferred = match(Locale.preferredLanguages)

    static var current: Language { override ?? preferred }

    static func match(_ preferences: [String]) -> Language {
        Bundle.preferredLocalizations(from: allCases.map(\.rawValue), forPreferences: preferences).first.flatMap(Language.init) ?? .en
    }
}

/// 界面上的全部文字。每条都要同时给出三种语言，漏掉任何一种都无法编译。
/// 应用名、文件名和配置项的名字不翻译。
public enum L {
    private static func t(_ zhHans: String, _ en: String, _ ja: String) -> String {
        switch Language.current {
        case .zhHans: zhHans
        case .en: en
        case .ja: ja
        }
    }

    /// 菜单项里的“名称 + 说明”。
    public static func pair(_ name: String, _ detail: String) -> String { name + t("　", " — ", "　") + detail }
    static func list(_ parts: [String]) -> String { parts.joined(separator: t("，", ", ", "、")) }

    // MARK: 主题

    static var reading: String { t("阅读", "Reading", "読書") }
    static var nature: String { t("自然", "Nature", "自然") }
    static var retro: String { t("复古", "Retro", "レトロ") }
    static var soft: String { t("柔和", "Soft", "ソフト") }
    static var parchment: String { t("羊皮纸", "Parchment", "羊皮紙") }
    static var sage: String { t("豆沙绿", "Sage Green", "セージグリーン") }
    public static var automatic: String { t("自动", "Auto", "自動") }
    public static var light: String { t("浅色", "Light", "ライト") }
    public static var dark: String { t("深色", "Dark", "ダーク") }

    // MARK: 菜单

    public static var isolated: String { t("Tintara · 隔离模式", "Tintara · Isolated Mode", "Tintara · 隔離モード") }
    public static var macAppearance: String { t("macOS 外观", "macOS Appearance", "macOS の外観モード") }
    public static var macUnavailable: String { t("此版本的 macOS 不支持", "not supported on this version of macOS", "この macOS では利用できません") }
    public static var macUnchanged: String { t("macOS 没有切换", "macOS did not change", "macOS が切り替わりませんでした") }
    public static var switching: String { t("正在切换到最新选择…", "Switching to your latest choice…", "最新の選択に切り替えています…") }
    public static var appStatus: String { t("应用状态", "App Status", "アプリの状態") }
    public static var preview: String { t("预览…", "Preview…", "プレビュー…") }
    public static var manageAppsItem: String { t("管理应用…", "Manage Apps…", "アプリを管理…") }
    public static var undo: String { t("撤销本次切换", "Undo Last Switch", "直前の切り替えを取り消す") }
    public static func undo(_ count: Int) -> String {
        count > 1 ? pair(undo, t("共可撤销 \(count) 次", "\(count) available", "残り \(count) 回")) : undo
    }
    public static var restoreAllItem: String { t("恢复原始配色…", "Restore Original Colors…", "元の配色に戻す…") }
    public static var launchAtLogin: String { t("登录时启动", "Launch at Login", "ログイン時に起動") }
    public static var quit: String { t("退出 Tintara", "Quit Tintara", "Tintara を終了") }
    public static var notIncluded: String { t("未参与", "Not included", "対象外") }
    public static var include: String { t("参与切换", "Include When Switching", "切り替えの対象にする") }
    public static var keepMine: String { t("保留我的修改（默认）", "Keep My Changes (Default)", "自分の変更を残す（デフォルト）") }
    public static var resync: String { t("用当前主题重新同步", "Resync with Current Theme", "現在のテーマで再同期") }
    public static var restoreOneItem: String { t("恢复接入前的配色…", "Restore Original Colors…", "接続前の配色に戻す…") }

    // MARK: 状态

    public static func failed(_ reason: String) -> String { t("失败：\(reason)", "Failed: \(reason)", "失敗：\(reason)") }
    public static var notApplied: String { t("尚未应用", "Not applied yet", "未適用") }
    public static func saved(_ next: String) -> String { t("已保存，\(next)", "Saved, \(next)", "保存済み（\(next)）") }
    public static func generated(_ next: String) -> String { t("已生成，\(next)", "Generated, \(next)", "生成済み（\(next)）") }
    public static func drawn(_ sessions: Int, _ note: String) -> String {
        let text = t("\(sessions) 个会话已变色", "\(sessions) \(sessions == 1 ? "session" : "sessions") updated", "\(sessions) 件のセッションに反映済み")
        return list([text, note].filter { !$0.isEmpty })
    }
    public static var conflict: String { t("外部修改，已暂停", "Paused, theme changed outside Tintara", "外部での変更により同期を一時停止中") }
    public static var interrupted: String {
        t("上次写入中断，重新选择主题即可", "Switch interrupted, choose a theme again", "前回の書き込みが中断されました。テーマを選び直してください")
    }
    public static func unreadable(_ reason: String) -> String { t("无法读取：\(reason)", "Can’t read: \(reason)", "読み取れません：\(reason)") }

    static var onNextLaunch: String { t("下次启动时生效", "takes effect at next launch", "次回起動時に反映") }
    static func refreshes(_ app: String) -> String { t("运行中的 \(app) 会即时刷新", "\(app) updates right away", "\(app) にすぐ反映") }
    static var warpReloads: String { t("运行中的 Warp 会重新加载设置", "Warp reloads its settings", "Warp が設定を再読み込み") }
    static var sameAsBefore: String { t("与原有配色相同", "same as your previous colors", "以前の配色と同じ") }
    static var codexRestarted: String { t("Codex 已在写入后重启", "Codex restarted after the change", "保存後に Codex を再起動済み") }
    static var restartCodex: String { t("请自行重启 Codex 后查看", "restart Codex to see it", "Codex の再起動後に反映") }
    static var waitingForSessions: String { t("等待会话回报", "waiting for sessions to respond", "セッションの応答待ち") }
    static func refused(_ count: Int) -> String { t("\(count) 个失败", "\(count) failed", "\(count) 件は失敗") }
    static func waiting(_ count: Int) -> String { t("\(count) 个等待变色", "\(count) waiting to update", "\(count) 件は反映待ち") }

    // MARK: 错误

    static var unclearFile: String { t("设置文件格式不明", "the settings file has an unknown format", "設定ファイルの形式を判別できません") }
    static var notObject: String { t("设置文件的内容不是 JSON 对象", "the settings file must contain a JSON object", "設定ファイルの内容が JSON オブジェクトではありません") }
    static var notUTF8: String { t("文件不是 UTF-8", "the file is not UTF-8", "ファイルが UTF-8 ではありません") }
    static func readOnly(_ file: String) -> String { t("\(file) 是只读文件", "\(file) is read-only", "\(file) は読み取り専用です") }
    static var unexpectedResult: String { t("改写结果与预期不符", "the edited settings were not as expected", "書き換え結果が想定と異なります") }
    static var readBackDiffers: String { t("写入后读回不一致", "the saved settings do not match what was written", "書き込んだ内容と読み戻した内容が一致しません") }
    static var wouldAffectOthers: String { t("改动影响了其他设置", "the change would affect other settings", "ほかの設定に影響する変更です") }
    static func duplicated(_ key: String) -> String { t("设置中有重复的 \(key)", "\(key) appears more than once in the settings", "設定内で \(key) が重複しています") }
    static func cannotRemove(_ key: String) -> String {
        t("设置结构已变，无法安全移除 \(key)", "the settings changed, so \(key) can’t be removed safely", "設定の構造が変わったため、\(key) を安全に削除できません")
    }
    static func misplaced(_ key: String) -> String { t("配置中 \(key) 的位置不明", "can’t locate \(key) in the settings", "設定内の \(key) の位置を特定できません") }
    static func unsupported(_ key: String) -> String { t("配置中 \(key) 的写法不支持", "unsupported format for \(key)", "\(key) の記述形式に対応していません") }
    static func hasCustomColors(_ key: String) -> String { t("已有自定义颜色 \(key)", "\(key) already has custom colors", "\(key) にカスタムカラーが設定されています") }
    static func recordNotSaved(_ reason: String) -> String {
        t("恢复记录未保存：\(reason)", "the restore record was not saved: \(reason)", "復元用の記録を保存できませんでした：\(reason)")
    }

    // MARK: 接入窗口

    public static var setupTitle: String { t("选择要接入的应用", "Choose Apps to Connect", "接続するアプリを選択") }
    public static var manageTitle: String { t("管理应用", "Manage Apps", "アプリを管理") }
    public static var doneTitle: String { t("接入结果", "Results", "接続結果") }
    public static var setupText: String {
        t("接入后会使用「阅读」主题，浅色或深色跟随 macOS。之后可在菜单栏随时更换。原来的设置会先记录下来，可以恢复。未选中的应用不会改动。",
          "Connected apps start with the Reading theme and follow the macOS appearance. You can change this anytime from the menu bar. Your current settings are recorded first so you can restore them. Apps you leave unchecked are not changed.",
          "接続すると「読書」テーマが適用され、ライトとダークは macOS に合わせて切り替わります。メニューバーからいつでも変更できます。元の設定は先に記録されるので、後で戻せます。選択していないアプリは変更しません。")
    }
    public static var manageText: String {
        t("取消勾选的应用保留当前外观，不再参与切换，但撤销和恢复仍会影响它们。要换回原来的配色，请在菜单里该应用的子菜单中恢复。",
          "Unchecked apps keep their current look and are skipped when you switch. Undo and restore still affect them. To bring back an app’s original colors, use its submenu in the menu bar.",
          "チェックを外したアプリは現在の外観のまま、切り替えの対象から外れます。取り消しと復元の対象には残ります。元の配色に戻すには、メニューの各アプリのサブメニューを使ってください。")
    }
    public static var doneText: String {
        t("之后在菜单栏图标里选主题，所选应用会一起切换。", "Choose a theme from the menu bar icon to switch these apps together.", "メニューバーのアイコンからテーマを選ぶと、選択したアプリがまとめて切り替わります。")
    }
    public static func changes(_ what: String) -> String { t("会改动：\(what)", "Changes: \(what)", "変更対象：\(what)") }
    public static var later: String { t("稍后", "Later", "後で") }
    public static var cancel: String { t("取消", "Cancel", "キャンセル") }
    public static var connect: String { t("应用到所选应用", "Apply to Selected Apps", "選択したアプリに適用") }
    public static var save: String { t("保存", "Save", "保存") }
    public static var done: String { t("完成", "Done", "完了") }
    public static var notInstalled: String { t("未安装", "Not installed", "未インストール") }
    public static var modMissing: String { t("缺少联动模组", "Companion mod not installed", "連携モジュールが未インストールです") }

    public static var immediate: String { t("即时生效", "Takes effect right away", "すぐに反映") }
    public static var codexEffect: String { t("每次切换后需要你自行重启 Codex", "Restart Codex after each switch", "切り替えるたびに Codex の再起動が必要") }
    public static var immediateSynced: String {
        t("即时生效。开着设置同步时会同步到其他电脑", "Takes effect right away. With Settings Sync on, it syncs to other computers", "すぐに反映。設定の同期がオンの場合、ほかのパソコンにも同期されます")
    }
    public static var codexChanges: String {
        t("~/.codex/config.toml 中的明暗模式和配色", "appearance mode and colors in ~/.codex/config.toml", "~/.codex/config.toml の外観モードと配色")
    }
    public static var claudeChanges: String {
        t("只写 Tintara 的数据目录，由联动模组读取", "only Tintara’s own data folder, which the companion mod reads", "Tintara のデータフォルダのみ（連携モジュールが読み取ります）")
    }
    public static var zedChanges: String {
        t("~/.config/zed 中的主题设置，以及 1 个 Tintara 主题文件", "the theme setting in ~/.config/zed, plus 1 Tintara theme file", "~/.config/zed のテーマ設定と、Tintara のテーマファイル 1 個")
    }
    public static var warpChanges: String {
        t("~/.warp/settings.toml 中的主题三项，以及 8 个 Tintara 主题文件", "3 theme settings in ~/.warp/settings.toml, plus 8 Tintara theme files", "~/.warp/settings.toml のテーマ設定 3 項目と、Tintara のテーマファイル 8 個")
    }
    public static var vscodeChanges: String {
        t("用户 settings.json 中 7 个主题相关的设置", "7 theme settings in your user settings.json", "ユーザーの settings.json のテーマ関連 7 項目")
    }

    // MARK: 恢复确认

    public static var restoreAllTitle: String { t("恢复接入前的配色？", "Restore your original colors?", "接続前の配色に戻しますか？") }
    public static func restoreTitle(_ app: String) -> String {
        t("恢复 \(app) 接入前的配色？", "Restore the original colors in \(app)?", "\(app) を接続前の配色に戻しますか？")
    }
    public static var restoreText: String {
        t("只改回 Tintara 写过的字段，恢复后的应用不再参与切换。被你改过的应用会跳过。Codex 正在运行时，需要你自行重启才会看到。",
          "Only settings written by Tintara are restored. Restored apps are no longer included when you switch. Apps you changed yourself are skipped. If Codex is running, restart it to see the change.",
          "Tintara が書き込んだ設定だけを元に戻します。戻したアプリは、以後の切り替えの対象から外れます。自分で変更したアプリはスキップします。Codex が実行中の場合は、再起動すると反映されます。")
    }
    public static var restore: String { t("恢复", "Restore", "元に戻す") }

    // MARK: 旧版固定过明暗

    public static func unpinTitle(_ mac: Appearance) -> String {
        mac == .dark
            ? t("应用将跟随 macOS 变为深色", "Your apps will follow macOS and turn dark", "アプリが macOS に合わせてダークになります")
            : t("应用将跟随 macOS 变为浅色", "Your apps will follow macOS and turn light", "アプリが macOS に合わせてライトになります")
    }
    public static var unpinText: String {
        t("这些应用之前单独固定了浅色或深色。从 0.5.0 起，它们一律跟随 macOS。也可以改为切换 macOS，让应用保持现在的明暗。",
          "These apps were set to light or dark separately from macOS. Starting with 0.5.0, they always follow macOS. To keep their current look, you can switch macOS instead.",
          "これらのアプリは、macOS とは別にライトまたはダークに固定されていました。0.5.0 以降は常に macOS に合わせます。現在の外観を保つには、macOS 側を切り替えてください。")
    }
    public static var follow: String { t("跟随 macOS", "Follow macOS", "macOS に合わせる") }
    public static func switchMac(_ look: Appearance) -> String {
        look == .dark
            ? t("把 macOS 切换为深色", "Switch macOS to Dark", "macOS をダークに切り替える")
            : t("把 macOS 切换为浅色", "Switch macOS to Light", "macOS をライトに切り替える")
    }

    // MARK: 预览窗口

    public static var previewTitle: String { t("Tintara 预览", "Tintara Preview", "Tintara プレビュー") }
    public static var themes: String { t("主题组合", "Theme", "テーマ") }
    public static var sample: String {
        t("把长文读完，再回到代码。\n看得清楚，也看得久。", "Finish the long read, then get back to the code.\nEasy on the eyes, all day.", "長い文章を読み終えたら、コードに戻る。\n読みやすい配色で、作業を続ける。")
    }
    public static var sampleLink: String { t("打开设计说明", "Open the design notes", "デザインノートを開く") }
    public static var previewText: String {
        t("预览不写入任何配置。应用主题不会改变 macOS 的外观。", "Previewing won’t change your settings. Applying a theme doesn’t change the macOS appearance.", "プレビューでは設定を変更しません。テーマを適用しても macOS の外観モードは変わりません。")
    }
    public static var applyPreview: String { t("应用到已选应用", "Apply to Included Apps", "対象のアプリに適用") }

    // MARK: 启动失败

    public static var cannotStart: String { t("Tintara 无法启动", "Tintara can’t start", "Tintara を起動できません") }
    public static var noDataFolder: String {
        t("数据目录不可用，没有改动任何应用。", "The data folder isn’t available. No apps were changed.", "データフォルダを使用できません。アプリは何も変更されていません。")
    }
}

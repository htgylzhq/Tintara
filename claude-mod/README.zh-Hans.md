# Tintara for Claude Code

[English](README.md) · 简体中文 · [日本語](README.ja.md)

让 Claude Code 跟随你在 Tintara 菜单栏应用里选的主题。不需要任何命令：已打开的会话会一起变色，新会话沿用当前主题。桌面版的新会话在发出第一条消息后变色。

- 只读取 `~/Library/Application Support/Tintara/claude/intent.json`，只接受内置的四组主题。
- 只在同一文件夹的 `receipts/` 里写切换结果，供 Tintara 显示状态。不联网，不读取对话。
- 在 Tintara 里恢复原始配色时，只清除模组自己设的主题，不动其他模组设的主题。要重新看到那些主题，可能需要重新打开会话。

安装、更新和移除见 Tintara 的 README。

# 卸载 Tintara

[English](uninstall.md) · 简体中文 · [日本語](uninstall.ja.md)

适用于 0.3.0 及更高版本。请按顺序做：**先恢复配色，再删除应用和数据**。恢复所需的记录都在数据目录里，先删掉就只能手动改回。

这些步骤用真实设置的副本测试过：Codex、Zed、Warp 和 VS Code 的设置与原来完全一致。还没有在真实设置上完整卸载过。

## 1. 恢复各应用的配色

点菜单栏图标 → **恢复原始配色…** → **恢复**。

| 应用 | 恢复后 |
|---|---|
| Codex | 需要你自己重启 Codex 才变回来 |
| Zed、Warp、VS Code | 应即时变回来 |
| Claude Code | 已打开的会话清除 Tintara 设的主题，应回到应用自带外观 |

如果某个应用显示“外部修改，已暂停”，说明你在接入后自己改过它的主题，Tintara 不会覆盖。请在那个应用的设置里自己选主题，再看[核对残留](#核对残留)。

先看一眼各应用的颜色是否正确，再继续。

## 2. 关闭登录时启动

如果菜单里的 **登录时启动** 有勾，点一下取消。要在删除应用之前做。之后可在“系统设置 → 通用 → 登录项与扩展”里确认没有 Tintara。

## 3. 退出 Tintara

点菜单里的 **退出 Tintara**。

## 4. 移除 Claude Code 的联动模组

没有装过就跳过这一步。

```bash
claude plugin uninstall tintara@tintara
```

```bash
claude plugin marketplace remove tintara
```

## 5. 删除应用和数据

确认前四步都正常后，把应用移到废纸篓：

```bash
mv "$HOME/Applications/Tintara.app" "$HOME/.Trash/"
```

数据目录里有接入前的记录，建议过几天再删：

```bash
mv "$HOME/Library/Application Support/Tintara" "$HOME/.Trash/Tintara-data"
```

## 核对残留

下面的命令查找应用、数据和主题文件，没有输出就说明都已移除。它不检查各应用设置里的内容：

```bash
find ~/Applications/Tintara.app ~/Library/Application\ Support/Tintara ~/.config/zed/themes/tintara.json ~/.warp/themes -maxdepth 1 -iname "tintara*" 2>/dev/null
```

- `~/.warp/themes` 和 `~/.config/zed/themes` 可能留下空文件夹，不影响使用，也可以自己删掉。
- 第 1 步因“外部修改”跳过的应用，设置里可能还有 Tintara 的内容：VS Code 要看 `settings.json` 里的主题，以及针对 Light Modern 和 Dark Modern 的颜色；Zed 和 Warp 要看主题设置和主题文件。

## 菜单打不开时手动恢复

接入前的值记录在 `~/Library/Application Support/Tintara/state/journal.json` 的 `baseline` 里。对照它，只把主题相关的几项改回各应用的设置。

**不要用旧的整份配置覆盖现有配置**，那会丢掉之后的其他改动。

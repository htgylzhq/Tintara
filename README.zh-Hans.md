# Tintara

[English](README.md) · 简体中文 · [日本語](README.ja.md)

在 macOS 菜单栏里，一次切换 Codex、Claude Code、Zed、Warp 和 VS Code 的配色。

![Tintara 的四组主题，每组都有浅色和深色](docs/images/themes-zh-Hans.png)

- **四组主题，每组都有浅色和深色：** 阅读、自然、复古、柔和。在同一个菜单里把 macOS 切换为自动、浅色或深色，各应用会一起跟随。
- **大多数应用即时变色。** Codex 需要重启后才会显示新主题。
- **不乱动你的设置。** 只改主题相关的设置，改之前先记录原来的值。你自己改过某个应用的主题后，Tintara 会暂停该应用，不会覆盖。
- **随时可以退回。** 可以逐次撤销最近 10 次切换，也可以恢复接入前的配色。
- **不联网。** Tintara 本身不建立任何网络连接。

> [!NOTE]
> Tintara 还处于早期阶段。不提供签名的安装包，请从源码构建。

## 支持的应用

| 应用 | 何时变色 | 测试过的版本 |
|---|---|---|
| Claude Code（桌面版） | 即时，需要安装[联动模组](#联动-claude-code) | 20.3155.1 |
| Zed | 即时 | 1.33.0 |
| Warp | 即时 | 0.2026.12.16.08.18.00 |
| VS Code | 即时 | 1.151.1 |
| Codex（桌面版） | 重启 Codex 后 | 26.1218.51550 |

[发布说明](docs/release-notes.zh-Hans.md)里还列了几个测试过的版本。除此之外的版本也许能用，但没有测试过。

## 安装

需要 macOS 14 或更高版本，以及 Swift 6 命令行工具（`xcode-select --install`），不需要 Xcode。目前只在搭载 Apple 芯片的 macOS 27.3 上运行过。

下载源码：

```bash
git clone https://github.com/htgylzhq/Tintara.git && cd Tintara
```

构建：

```bash
./app/build.sh
```

复制到你的“应用程序”文件夹：

```bash
mkdir -p ~/Applications && ditto app/build/Tintara.app ~/Applications/Tintara.app
```

打开：

```bash
open ~/Applications/Tintara.app
```

首次打开时选择要接入的应用。在你选择之前，不会改动任何设置。

<img src="docs/images/setup-zh-Hans.png" width="480" alt="选择要接入哪些应用的窗口">

更新时，先从菜单退出 Tintara，再重复以上步骤。

### 联动 Claude Code

Claude Code 需要一个小的联动模组，已附带在 Tintara.app 里，用 Claude Code 自己的插件命令安装：

```bash
claude plugin marketplace add ~/Applications/Tintara.app/Contents/Resources/claude-mod
```

```bash
claude plugin install tintara@tintara
```

然后在 Tintara 菜单里点 **管理应用…**，勾选 Claude Code，再点 **保存**。安装前已经打开的会话需要重新打开。

模组是从 Tintara.app 里读取的。移动了应用，就要先卸载模组再重新安装。

## 使用

点菜单栏里左半边实心的圆形图标。

<img src="docs/images/menu-zh-Hans.png" width="400" alt="Tintara 的菜单，可以选主题和外观，也能看到各应用的状态">

| 菜单项 | 作用 |
|---|---|
| 阅读、自然、复古、柔和 | 切换所有参与的应用 |
| 自动、浅色、深色 | 设置 macOS 的外观，与在“系统设置”里切换相同。参与的应用会跟随。撤销和恢复不影响这一项 |
| 预览… | 只看效果，不改动任何设置 |
| 管理应用… | 选择哪些应用参与切换。移除的应用保留当前外观，但撤销和恢复仍会影响它们 |
| 撤销本次切换 | 退回上一次切换之前 |
| 恢复原始配色… | 恢复接入 Tintara 之前的配色，并停止管理这些应用 |
| 登录时启动 | 默认关闭 |

每个应用都有子菜单，可以看状态，也可以用 **恢复接入前的配色…** 只恢复这一个。

界面跟随 macOS 的语言，支持简体中文、英文和日文。

## Tintara 会改动什么

| 应用 | 改动 |
|---|---|
| macOS | 外观设置，只在你从菜单里选择自动、浅色或深色时改动 |
| Codex | `~/.codex/config.toml` 中的明暗模式和配色 |
| Claude Code | 不改 Claude 的设置，由模组读取 Tintara 的数据目录 |
| Zed | `~/.config/zed/settings.json` 中的 `theme`，以及 `themes/tintara.json` |
| Warp | `~/.warp/settings.toml` 中的三项主题设置，以及 8 个 `themes/tintara-*.yaml` 文件 |
| VS Code | 用户 `settings.json` 中 7 项主题相关的设置 |

Tintara 自己的记录在 `~/Library/Application Support/Tintara`。

## 已知限制

- Claude Code 桌面版的新会话，发出第一条消息后才会变色。
- Claude 自己的设置里，外观要选跟随系统，Claude Code 才会跟随 macOS。
- macOS 没有公开的方法可以设置“自动”，所以 Tintara 用系统私有函数切换外观。macOS 更新后可能失效，届时菜单会说明。
- Warp 或 VS Code 开着设置同步时，主题设置也会同步到你的其他电脑。Warp 在没有主题文件的电脑上，很可能显示黑色主题。
- VS Code 里已经有自己的 `workbench.colorCustomizations` 等颜色设置时，Tintara 不会改动它。
- 应用更新后，设置格式可能变化。遇到不认识的格式，Tintara 不会写入，并会告诉你。

## 卸载

1. 在 Tintara 菜单里选 **恢复原始配色…**，再点 **恢复**。用 Codex 的话先重启它，然后确认各应用的颜色正常。这一步要最先做，因为恢复所需的记录会在第 4 步删除。
2. 如果开着 **登录时启动**，先关掉，再退出 Tintara。
3. 装过联动模组的话，移除它：

   ```bash
   claude plugin uninstall tintara@tintara
   ```

   ```bash
   claude plugin marketplace remove tintara
   ```

4. 把 `~/Applications/Tintara.app` 和 `~/Library/Application Support/Tintara` 移到废纸篓。

更详细的步骤见[卸载指引](docs/uninstall.zh-Hans.md)，测试结果见[发布说明](docs/release-notes.zh-Hans.md)。

## 参与开发

见 [CONTRIBUTING.zh-Hans.md](CONTRIBUTING.zh-Hans.md)。Tintara 是独立项目，与所支持应用的开发商没有关系。

## 许可证

采用 [MIT 许可证](LICENSE)，但有两个来自 Claude Code 的文件不在其内。详见[第三方声明](THIRD_PARTY_NOTICES.md)（英文），其中也列出了所用配色的来源。

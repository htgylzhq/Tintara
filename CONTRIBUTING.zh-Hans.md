# 参与开发 Tintara

[English](CONTRIBUTING.md) · 简体中文

代码注释和测试名使用中文。

## 目录

```
app/          Swift 菜单栏程序、核心库和测试
claude-mod/   Claude Code 联动模组，打包进 Tintara.app
docs/         发布说明、卸载指引和图片
scripts/      在真实会话里检查装好的模组
```

## 构建和测试

需要 Swift 6 命令行工具，不需要 Xcode。

```bash
swift test --package-path app
```

```bash
claude plugin test claude-mod
```

在临时主目录里安装模组，检查真实的终端会话能否收到每次切换。不登录，也不发消息：

```bash
scripts/test_installed_mod.py
```

`app/build.sh` 生成临时签名的 `app/build/Tintara.app`。

## 运行时不碰自己的设置

只带 `--sandbox` 时，Tintara 只写你指定的文件夹，可以和已安装的版本同时运行：

```bash
app/build/Tintara.app/Contents/MacOS/Tintara --sandbox /tmp/tintara-test
```

想看其他语言，加上 `-AppleLanguages "(ja)"`。要写某个应用的设置目录（例如一份副本），再加 `--codex-home`、`--zed-config`、`--warp-home` 或 `--vscode-user`，Tintara 也会写入那个目录。

带 `--sandbox` 时，macOS 外观的选项不可用。要使用它们，加上 `--change-macos`，这时会改变整台 Mac 的外观。

## 改动用户设置的规则

- 写入前先记录原值，写入后读回核对。
- 现值与 Tintara 上次写入的不同，就视为用户自己的改动，暂停该应用，不覆盖。
- 只改主题相关的设置。格式不明时不写入。
- 适配器只算出要改哪些文件，用一组 `Edit` 表示。写入和撤回只在 `Edit.swift` 里进行，只撤回这一次真正写过、而且整份内容至今没变的文件。不要从内容推断是谁写的。
- 不替换只读文件。
- 不重启任何应用。只有用户在菜单或弹窗里选择时，才改 macOS 的外观。
- 写入成功不等于窗口已经变色。把应用或版本列为“测试过”之前，要在屏幕上确认。

## 文字和翻译

界面文字全部在 `app/Sources/TintaraCore/Strings.swift`。每条都要有简体中文、英文和日文，否则无法编译。应用名、文件名和设置项的名字不翻译。

改动 `README.md` 时，`README.zh-Hans.md` 和 `README.ja.md` 也要一起更新。`docs/` 和 `claude-mod/` 里有三种语言版本的文件同理。

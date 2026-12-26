# Tintara

English · [简体中文](README.zh-Hans.md) · [日本語](README.ja.md)

Switch the color theme of Codex, Claude Code, Zed, Warp and VS Code together, from the macOS menu bar.

![The four Tintara themes, each in light and dark](docs/images/themes-en.png)

- **Four themes, each with a light and a dark look:** Reading, Nature, Retro and Soft. Switch macOS itself between Auto, Light and Dark from the same menu, and the apps follow.
- **Most apps change right away.** Codex picks up the new theme after you restart it.
- **Your settings stay yours.** Tintara changes only theme settings and records the previous values first. If you change a theme yourself, Tintara pauses that app instead of overwriting it.
- **Easy to undo.** Step back through your last 10 switches, or restore the colors you had before Tintara.
- **No network access.** Tintara itself makes no network connections.

> [!NOTE]
> Tintara is at an early stage. It does not come as a signed download; you build it from source.

## Supported apps

| App | When the theme changes | Tested version |
|---|---|---|
| Claude Code (desktop) | Right away, with the [companion mod](#connect-claude-code) | 20.3155.1 |
| Zed | Right away | 1.33.0 |
| Warp | Right away | 0.2026.12.16.08.18.00 |
| VS Code | Right away | 1.151.1 |
| Codex (desktop) | After you restart Codex | 26.1218.51550 |

The [release notes](docs/release-notes.md) list a few other tested versions. Any other version may work but has not been tested.

## Install

You need macOS 14 or later and the Swift 6 command line tools (`xcode-select --install`). Xcode is not required. Tintara has only been run on macOS 27.3 with Apple silicon.

Download the source code:

```bash
git clone https://github.com/htgylzhq/Tintara.git && cd Tintara
```

Build the app:

```bash
./app/build.sh
```

Copy it to your Applications folder:

```bash
mkdir -p ~/Applications && ditto app/build/Tintara.app ~/Applications/Tintara.app
```

Open it:

```bash
open ~/Applications/Tintara.app
```

On first launch, choose which apps to connect. Nothing is changed until you do.

<img src="docs/images/setup-en.png" width="480" alt="The window for choosing which apps to connect">

To update, quit Tintara from its menu, then repeat these steps.

### Connect Claude Code

Claude Code needs a small companion mod, which comes with Tintara.app. Install it with Claude Code’s own plugin commands:

```bash
claude plugin marketplace add ~/Applications/Tintara.app/Contents/Resources/claude-mod
```

```bash
claude plugin install tintara@tintara
```

Then choose **Manage Apps…** in the Tintara menu, select Claude Code and click **Save**. Sessions that were already open need to be reopened.

The mod is read from inside Tintara.app. If you move the app, uninstall the mod and install it again.

## Use

Click the half-filled circle in the menu bar.

<img src="docs/images/menu-en.png" width="400" alt="The Tintara menu, with the themes, the appearance and the status of each app">

| Menu item | What it does |
|---|---|
| Reading, Nature, Retro, Soft | Switches all included apps |
| Auto, Light, Dark | Sets the macOS appearance, like System Settings does. The included apps follow it. Undo and restore do not affect it |
| Preview… | Shows the themes without changing anything |
| Manage Apps… | Chooses which apps are included. Apps you remove keep their current look, but undo and restore still affect them |
| Undo Last Switch | Goes back one switch |
| Restore Original Colors… | Brings back the colors from before Tintara and stops managing the apps |
| Launch at Login | Off by default |

Each app has a submenu with its status and its own **Restore Original Colors…**.

Tintara uses your macOS language and supports English, Simplified Chinese and Japanese.

## What Tintara changes

| App | Changes |
|---|---|
| macOS | The appearance setting, only when you choose Auto, Light or Dark in the menu |
| Codex | Appearance mode and colors in `~/.codex/config.toml` |
| Claude Code | Nothing in Claude’s settings. The mod reads Tintara’s data folder |
| Zed | `theme` in `~/.config/zed/settings.json`, and `themes/tintara.json` |
| Warp | Three theme settings in `~/.warp/settings.toml`, and eight `themes/tintara-*.yaml` files |
| VS Code | Seven theme settings in your user `settings.json` |

Tintara’s own records are in `~/Library/Application Support/Tintara`.

## Known limitations

- In Claude Code desktop, a new session shows the theme only after you send the first message.
- Claude Code follows macOS only if the appearance in Claude’s own settings is set to match the system.
- macOS has no public way to set Auto, so Tintara uses private system functions to change the appearance. A macOS update can break them. The menu then tells you.
- If Settings Sync is on in Warp or VS Code, the theme settings also reach your other computers. In Warp, a computer without the theme files will probably show a black theme.
- Tintara does not change VS Code if you already have your own `workbench.colorCustomizations` or similar color settings.
- An app update can change its settings format. If Tintara does not recognize the format, it leaves the file alone and tells you.

## Uninstall

1. Choose **Restore Original Colors…** in the Tintara menu, then click **Restore**. If you use Codex, restart it. Then check that your apps look right. Do this first: the records needed to restore are deleted in step 4.
2. Turn off **Launch at Login** if it is on, then quit Tintara.
3. If you installed the companion mod, remove it:

   ```bash
   claude plugin uninstall tintara@tintara
   ```

   ```bash
   claude plugin marketplace remove tintara
   ```

4. Move `~/Applications/Tintara.app` and `~/Library/Application Support/Tintara` to the Trash.

For more detail, see [Uninstall Tintara](docs/uninstall.md). Test results are in the [release notes](docs/release-notes.md).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Tintara is an independent project and is not affiliated with the makers of the apps it supports.

## License

[MIT](LICENSE), except for two files from Claude Code. See [third-party notices](THIRD_PARTY_NOTICES.md), which also credit the color palettes.

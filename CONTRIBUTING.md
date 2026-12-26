# Contributing to Tintara

English · [简体中文](CONTRIBUTING.zh-Hans.md)

Code comments and test names are in Chinese.

## Layout

```
app/          Swift menu bar app, core library and tests
claude-mod/   Companion mod for Claude Code, bundled into Tintara.app
docs/         Release notes, uninstall guide and images
scripts/      Check of the installed mod in real sessions
```

## Build and test

You need the Swift 6 command line tools. Xcode is not required.

```bash
swift test --package-path app
```

```bash
claude plugin test claude-mod
```

Install the mod in temporary home folders and check that real terminal sessions receive each switch. It does not sign in or send messages:

```bash
scripts/test_installed_mod.py
```

`app/build.sh` creates `app/build/Tintara.app` with an ad hoc signature.

## Run without touching your settings

With only `--sandbox`, Tintara writes only to the folder you give it. It can run next to the installed app:

```bash
app/build/Tintara.app/Contents/MacOS/Tintara --sandbox /tmp/tintara-test
```

To see another language, add `-AppleLanguages "(ja)"`. To write to a specific app’s settings folder, for example a copy, add `--codex-home`, `--zed-config`, `--warp-home` or `--vscode-user`. Tintara then writes to that folder too.

The macOS appearance items are turned off with `--sandbox`. To turn them on, add `--change-macos`. They then change your whole Mac.

## Rules for changing people’s settings

- Record the previous value before writing, and read the file back afterwards.
- If the current value is not what Tintara last wrote, treat it as the person’s own change. Pause that app and do not overwrite it.
- Change only the theme settings. If the format is not clear, do not write.
- Adapters only determine which files to change, as a list of `Edit` values. `Edit.swift` is the only place that writes and undoes them. It undoes only the files it actually wrote in this run, and only if the whole file still holds what it wrote. Do not guess who wrote something from its contents.
- Do not replace read-only files.
- Never restart an app. Change the macOS appearance only when the person chooses it in the menu or in a dialog.
- A successful write is not proof that a window changed color. Confirm it on screen before listing an app or version as tested.

## Text and translations

All interface text is in `app/Sources/TintaraCore/Strings.swift`. Each entry must have Simplified Chinese, English and Japanese text, or the app does not compile. App names, file names and setting names are not translated.

When you change `README.md`, update `README.zh-Hans.md` and `README.ja.md` too. The same goes for the files in `docs/` and `claude-mod/` that have these three versions.

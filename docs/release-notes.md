# Tintara release notes

English · [简体中文](release-notes.zh-Hans.md) · [日本語](release-notes.ja.md)

To install Tintara, see the [README](../README.md). To remove it, see [Uninstall Tintara](uninstall.md).

## 0.5.1 (2026-12-25)

- With two displays, the menu now opens under its icon when you click it right after moving from the other display. It used to open beside the icon the first time.

## 0.5.0 (2026-12-25)

- **Auto**, **Light** and **Dark** in the menu now change the appearance of macOS itself, so other apps on your Mac change too. No extra permission is needed.
- The connected apps now always follow macOS. You can no longer keep them dark while macOS is light, or the other way round.
- If you had set the apps to light or dark, they stay that way after the update. When you next choose a theme and that would change their look, Tintara asks whether the apps should follow macOS or macOS should switch.
- Undo and restore change only the apps, not the macOS appearance.

## 0.4.6 (2026-12-25)

- When a switch fails, the menu now says “Failed” instead of “Not changed”. In rare cases, some settings may already have been written.
- The window for choosing apps now also says that VS Code theme settings reach your other computers if Settings Sync is on.
- The command in the uninstall guide that looks for leftover files now works in zsh, the default shell on macOS. Before, it could miss files.
- Clearer wording in the menu and windows. **Restore Previous Colors…** in each app’s submenu is now **Restore Original Colors…**.

## 0.4.5 (2026-12-25)

- If a switch fails and Tintara cannot read a file to confirm that it was undone, it now keeps the record of your original settings, so you can still restore them.

## 0.4.4 (2026-12-25)

- If you make exactly the same change that Tintara is about to make, it is now kept. Tintara undoes only files that it wrote itself.

## 0.4.3 (2026-12-25)

- If you change an app’s settings or theme files while Tintara is writing to them, your changes are now kept. Tintara undoes only files that still hold exactly what it wrote.
- While Tintara connects Warp for the first time, which takes about 2 seconds, any change to Warp’s settings now cancels the connection. Your settings stay as they are, and you can connect again.

## 0.4.2 (2026-12-25)

- Warp: if you change the theme while Tintara is connecting Warp for the first time, your choice is now kept.
- Warp: swapping the light and dark themes in Warp’s settings now counts as your own change, so Tintara pauses instead of overwriting it.

## 0.4.1 (2026-12-25)

- Warp: if you already had theme files with the same names as Tintara’s, they are now recorded and restored one by one. Before, restoring or undoing could fail.
- VS Code: Tintara no longer replaces your own colors for the Light Modern and Dark Modern themes. It leaves the settings alone and tells you why.
- Codex and Warp: settings with nested lists inside the theme tables no longer end up with duplicate keys, which made the file invalid.
- The menu now shows the theme you chose last, even if one of the apps was paused or not included. Before, changing the appearance could bring back an older theme.

## 0.4.0 (2026-12-25)

- The menu, windows, status text and error messages are now available in English, Simplified Chinese and Japanese. Tintara follows your macOS language.

## 0.3.0 (2026-12-25)

- The Claude Code integration is now a separate companion mod that comes with the app. It does not depend on other mods and adds no commands.
- **Restore Original Colors…** and undoing the first switch now include Claude Code.
- Claude Code text is no longer enlarged by default. If you already used the larger text, it stays that way.

## 0.2.1 (2026-12-25)

- Read-only settings files are no longer replaced. Tintara skips the app and tells you why.
- If a change is interrupted partway, Tintara no longer reports it as a change made outside Tintara. You can keep switching or restore.

## Tested versions

Everything was tested on one Mac with Apple silicon, running macOS 27.3. The app is set to allow macOS 14 or later, but it has not been run on other versions. `app/build.sh` has only been used to build for Apple silicon.

“Seen on screen” counts the four themes in light and dark, eight looks in total. All 40 looks have been confirmed. Eleven of them were seen only in a separate test copy of the app.

| App | Tested version | When the theme changes | Seen on screen |
|---|---|---|---|
| Claude Code (desktop) | 19.56994.1 | Right away, with the companion mod | 8 of 8 |
| Zed | 1.33.0 | Right away | 8 of 8 |
| Warp | 0.2026.12.16.08.18.00 | Right away | 8 of 8 |
| VS Code | 1.151.0, 1.151.1 | Right away | 8 of 8 |
| Codex (desktop) | 26.1218.51550 | After you restart Codex | 8 of 8 |

The Claude Code looks were seen before the mod became separate in 0.3.0. With the separate mod, theme changes were confirmed in Claude Code desktop 20.3155.1, but not for each theme.

With 0.5.0, all five apps were also seen changing after macOS was switched from the Tintara menu. This was not repeated for each theme.

## Performance

| Measurement | Goal | Result |
|---|---|---|
| Launch (median of 10, system cache not cleared) | Under 1 s | 0.24 s |
| Open the menu (P95 of 30) | Under 100 ms | 22 ms |
| Write to all five apps (P95 of 30) | Under 200 ms | 83 ms |
| Idle CPU (0.2.0, over 11 minutes) | Under 0.1% | 0.006% |
| Idle memory (0.2.0) | Under 30 MB | 17 MB |

## Known limitations

- Codex does not read color changes while it is running. Restart it to see them.
- In Claude Code desktop, a new session shows the app’s own look until you send the first message. The app connects the window to the session only then, so the mod cannot do it sooner.
- After you restore Claude Code, it shows its own look. If another mod set your theme before, reopen the session to bring that theme back.
- If a Claude Code session started before Tintara had set any theme, or the mod was installed while the session was open, that session reads one small file every half second until you reopen it.
- If Settings Sync is on in Warp or VS Code, the theme settings also reach your other computers. Warp syncs only the path to the theme file, so a computer without that file will probably show a black theme.
- If Warp is running when Tintara adds its theme files, Tintara waits about 2 seconds to give Warp time to load them.
- An app update can change its settings format. Each new version needs to be tested again.
- There is no signed or notarized download.

## Not tested yet

- How Claude Code desktop looks after you restore the original colors.
- Turning Launch at Login on and off, and whether it still works after an update.
- Several VS Code or Codex windows at once, and VS Code projects with their own color settings.
- A full uninstall with real settings. It was tested with copies.
- The macOS per-app language setting for Tintara.

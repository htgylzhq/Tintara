# Uninstall Tintara

English · [简体中文](uninstall.zh-Hans.md) · [日本語](uninstall.ja.md)

For Tintara 0.3.0 and later. Follow the steps in order: **restore your colors first, then delete the app and its data.** The records needed to restore are in the data folder. If you delete it first, you have to change the settings back by hand.

These steps were tested with copies of real settings: Codex, Zed, Warp and VS Code settings matched the originals exactly. A full uninstall with real settings has not been tested.

## 1. Restore your colors

Click the menu bar icon, choose **Restore Original Colors…**, then **Restore**.

| App | After restoring |
|---|---|
| Codex | Restart Codex to see the change |
| Zed, Warp, VS Code | Should change back right away |
| Claude Code | Open sessions should go back to the app’s own look |

If an app shows “Paused, theme changed outside Tintara”, its theme was changed after you connected it, and Tintara does not overwrite that. Choose a theme in that app’s own settings, then see [Check for leftovers](#check-for-leftovers).

Check that each app looks right before you go on.

## 2. Turn off Launch at Login

If **Launch at Login** is checked in the menu, click it to turn it off. Do this before you delete the app. You can check in System Settings → General → Login Items & Extensions that Tintara is not listed.

## 3. Quit Tintara

Choose **Quit Tintara** in the menu.

## 4. Remove the Claude Code companion mod

Skip this step if you did not install it.

```bash
claude plugin uninstall tintara@tintara
```

```bash
claude plugin marketplace remove tintara
```

## 5. Delete the app and its data

When the steps above are done, move the app to the Trash:

```bash
mv "$HOME/Applications/Tintara.app" "$HOME/.Trash/"
```

The data folder holds your original settings, so consider keeping it for a few days. Then move it to the Trash:

```bash
mv "$HOME/Library/Application Support/Tintara" "$HOME/.Trash/Tintara-data"
```

## Check for leftovers

This command looks for the app, its data and its theme files. If it prints nothing, they are gone. It does not check the settings inside your apps:

```bash
find ~/Applications/Tintara.app ~/Library/Application\ Support/Tintara ~/.config/zed/themes/tintara.json ~/.warp/themes -maxdepth 1 -iname "tintara*" 2>/dev/null
```

- Empty `~/.warp/themes` and `~/.config/zed/themes` folders may remain. They do no harm, and you can delete them.
- Apps that were skipped in step 1 may still have Tintara’s settings. In VS Code, check the theme and the colors for Light Modern and Dark Modern in `settings.json`. In Zed and Warp, check the theme setting and the theme files.

## If the menu does not open

Your original values are under `baseline` in `~/Library/Application Support/Tintara/state/journal.json`. Use them to change back only the theme settings in each app.

**Do not replace a whole settings file with an old copy.** You would lose every other change made since then.

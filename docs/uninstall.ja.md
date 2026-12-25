# Tintara のアンインストール

[English](uninstall.md) · [简体中文](uninstall.zh-Hans.md) · 日本語

Tintara 0.3.0 以降が対象です。必ず順番どおりに進めてください。**先に配色を元に戻し、その後でアプリとデータを削除します。** 復元に必要な記録はデータフォルダにあります。先に削除すると、設定を手作業で戻すことになります。

この手順は、実際の設定のコピーで確認しました。Codex、Zed、Warp、VS Code の設定は、元の内容と完全に一致しました。実際の設定での完全なアンインストールは、まだ確認していません。

## 1. 配色を元に戻す

メニューバーのアイコンをクリックし、**元の配色に戻す…** → **元に戻す** を選びます。

| アプリ | 戻した後 |
|---|---|
| Codex | Codex を再起動すると反映されます |
| Zed、Warp、VS Code | すぐに戻るはずです |
| Claude Code | 開いているセッションがアプリ標準の外観に戻るはずです |

「外部での変更により同期を一時停止中」と表示されたアプリは、接続後に別の方法でテーマが変更されています。Tintara はその変更を上書きしません。そのアプリの設定で自分でテーマを選び、[残っているものを確認する](#残っているものを確認する)をご覧ください。

各アプリの表示が正しいことを確かめてから、次に進んでください。

## 2. 「ログイン時に起動」をオフにする

メニューの **ログイン時に起動** にチェックが付いている場合は、クリックしてオフにします。アプリを削除する前に行ってください。「システム設定」→「一般」→「ログイン項目と機能拡張」に Tintara がないことを確認できます。

## 3. Tintara を終了する

メニューで **Tintara を終了** を選びます。

## 4. Claude Code の連携モジュールを削除する

インストールしていない場合は、この手順を飛ばしてください。

```bash
claude plugin uninstall tintara@tintara
```

```bash
claude plugin marketplace remove tintara
```

## 5. アプリとデータを削除する

ここまでの手順が済んだら、アプリをゴミ箱に入れます。

```bash
mv "$HOME/Applications/Tintara.app" "$HOME/.Trash/"
```

データフォルダには元の設定の記録があるため、数日残しておくことをおすすめします。その後、ゴミ箱に入れます。

```bash
mv "$HOME/Library/Application Support/Tintara" "$HOME/.Trash/Tintara-data"
```

## 残っているものを確認する

次のコマンドで、アプリ、データ、テーマファイルが残っていないか調べます。何も表示されなければ、すべて削除されています。各アプリの設定の中身は確認しません。

```bash
find ~/Applications/Tintara.app ~/Library/Application\ Support/Tintara ~/.config/zed/themes/tintara.json ~/.warp/themes -maxdepth 1 -iname "tintara*" 2>/dev/null
```

- 空の `~/.warp/themes` と `~/.config/zed/themes` フォルダが残ることがあります。そのままでも問題なく、削除してもかまいません。
- 手順 1 でスキップされたアプリには、Tintara の設定が残っている場合があります。VS Code では `settings.json` のテーマと、Light Modern と Dark Modern 用の色を確認してください。Zed と Warp では、テーマ設定とテーマファイルを確認してください。

## メニューが開かない場合

元の値は `~/Library/Application Support/Tintara/state/journal.json` の `baseline` に記録されています。これを見ながら、各アプリのテーマ関連の設定だけを元に戻してください。

**設定ファイル全体を古いコピーで置き換えないでください。** その後に行ったほかの変更がすべて失われます。

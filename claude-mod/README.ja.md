# Tintara for Claude Code

[English](README.md) · [简体中文](README.zh-Hans.md) · 日本語

メニューバーアプリ Tintara で選んだテーマを、Claude Code に反映します。コマンドは不要です。開いているセッションはまとめて切り替わり、新しいセッションには現在のテーマが使われます。デスクトップ版の新しいセッションでは、最初のメッセージを送った後に反映されます。

- 読み取るのは `~/Library/Application Support/Tintara/claude/intent.json` だけで、内蔵の 4 つのテーマだけを受け付けます。
- 書き込むのは同じフォルダの `receipts/` への結果だけで、Tintara の状態表示に使われます。ネットワークには接続せず、会話も読み取りません。
- Tintara で元の配色に戻すと、このモジュールが設定したテーマだけを消去します。ほかのモジュールが設定したテーマは変更しません。

インストール、更新、削除の方法は、Tintara の README をご覧ください。

# Tintara

[English](README.md) · [简体中文](README.zh-Hans.md) · 日本語

macOS のメニューバーから、Codex、Claude Code、Zed、Warp、VS Code の配色をまとめて切り替えます。

![Tintara の 4 つのテーマ。それぞれライトとダークがあります](docs/images/themes-ja.png)

- **4 つのテーマに、それぞれライトとダーク：** 読書、自然、レトロ、ソフト。システムに合わせることも、ライトやダークに固定することもできます。
- **ほとんどのアプリですぐに反映されます。** Codex は再起動後に反映されます。
- **設定を勝手に上書きしません。** 変更するのはテーマ関連の設定だけで、元の値を先に記録します。自分でテーマを変更したアプリは一時停止し、上書きしません。
- **いつでも元に戻せます。** 直近 10 回の切り替えを順に取り消すことも、接続前の配色に戻すこともできます。
- **ネットワークに接続しません。** Tintara 自体は通信を行いません。

> [!NOTE]
> Tintara は開発の初期段階です。署名済みの配布版はまだないため、自分でビルドする必要があります。

## 対応アプリ

| アプリ | 反映のタイミング | 確認済みのバージョン |
|---|---|---|
| Claude Code（デスクトップ版） | すぐに反映（[連携モジュール](#claude-code-と連携する)が必要） | 20.3155.1 |
| Zed | すぐに反映 | 1.33.0 |
| Warp | すぐに反映 | 0.2026.12.16.08.18.00 |
| VS Code | すぐに反映 | 1.151.1 |
| Codex（デスクトップ版） | Codex の再起動後 | 26.1218.51550 |

ほかのバージョンでも動く可能性はありますが、確認していません。Codex の「読書」のダーク、「レトロ」のライト、「ソフト」のライトとダークは、まだ実際の画面で確認していません。

## インストール

macOS 14 以降と、Swift 6 のコマンドラインツール（`xcode-select --install`）が必要です。Xcode は不要です。動作を確認しているのは、Apple シリコン搭載 Mac の macOS 27.3 だけです。

ソースコードをダウンロードし、ターミナルでそのフォルダに移動してビルドします。

```bash
./app/build.sh
```

自分の「アプリケーション」フォルダにコピーします。

```bash
mkdir -p ~/Applications && ditto app/build/Tintara.app ~/Applications/Tintara.app
```

起動します。

```bash
open ~/Applications/Tintara.app
```

初回起動時に、接続するアプリを選びます。選ぶまでは何も変更されません。

<img src="docs/images/setup-ja.png" width="480" alt="接続するアプリを選ぶウインドウ">

更新するときは、メニューから Tintara を終了し、同じ手順を繰り返してください。

### Claude Code と連携する

Claude Code には小さな連携モジュールが必要です。Tintara.app に含まれているので、Claude Code のプラグインコマンドでインストールします。

```bash
claude plugin marketplace add ~/Applications/Tintara.app/Contents/Resources/claude-mod
```

```bash
claude plugin install tintara@tintara
```

その後、Tintara のメニューで **アプリを管理…** を選び、Claude Code にチェックを入れます。すでに開いていたセッションは開き直してください。

モジュールは Tintara.app の中から読み込まれます。アプリを移動した場合は、モジュールをアンインストールしてから入れ直してください。

## 使い方

メニューバーの半円アイコンをクリックします。

<img src="docs/images/menu-ja.png" width="400" alt="Tintara のメニュー。テーマと外観を選び、各アプリの状態を確認できます">

| メニュー項目 | 動作 |
|---|---|
| 読書、自然、レトロ、ソフト | 対象のアプリをまとめて切り替えます |
| システムに合わせる、ライト、ダーク | 対象アプリの外観を設定します。macOS の外観は変わりません |
| プレビュー… | 設定を変更せずにテーマを確認します |
| アプリを管理… | 切り替えの対象にするアプリを選びます。外したアプリの外観はそのまま残ります |
| 直前の切り替えを取り消す | 1 回前の状態に戻します |
| 元の配色に戻す… | Tintara に接続する前の配色に戻し、アプリの管理を終了します |
| ログイン時に起動 | 初期設定はオフです |

各アプリのサブメニューでは、状態の確認や、**接続前の配色に戻す…** でそのアプリだけを戻すことができます。

表示言語は macOS の設定に従います。日本語、英語、簡体字中国語に対応しています。

## Tintara が変更するもの

| アプリ | 変更内容 |
|---|---|
| Codex | `~/.codex/config.toml` の外観モードと配色 |
| Claude Code | Claude の設定は変更しません。モジュールが Tintara のデータフォルダを読み取ります |
| Zed | `~/.config/zed/settings.json` の `theme` と、`themes/tintara.json` |
| Warp | `~/.warp/settings.toml` のテーマ設定 3 項目と、`themes/tintara-*.yaml` 8 ファイル |
| VS Code | ユーザーの `settings.json` のテーマ関連 7 項目 |

Tintara 自体の記録は `~/Library/Application Support/Tintara` にあります。

## 既知の制限

- Claude Code デスクトップ版の新しいセッションでは、最初のメッセージを送った後にテーマが反映されます。
- Warp や VS Code で設定の同期がオンの場合、テーマ設定はほかのパソコンにも同期されます。Warp では、テーマファイルのないパソコンで黒いテーマが表示される可能性が高いです。
- VS Code に自分の `workbench.colorCustomizations` などの色設定がすでにある場合、Tintara は変更しません。
- アプリの更新で設定の形式が変わることがあります。判別できない形式の場合、Tintara は書き込まずに知らせます。

## アンインストール

1. Tintara のメニューで **元の配色に戻す…** を選び、各アプリの表示を確認します。Codex を使っている場合は再起動してください。復元に必要な記録は手順 4 で削除されるため、必ず最初に行ってください。
2. **ログイン時に起動** がオンの場合はオフにしてから、Tintara を終了します。
3. 連携モジュールをインストールした場合は削除します。

   ```bash
   claude plugin uninstall tintara@tintara
   ```

   ```bash
   claude plugin marketplace remove tintara
   ```

4. `~/Applications/Tintara.app` と `~/Library/Application Support/Tintara` をゴミ箱に入れます。

詳しい手順は[アンインストールガイド](docs/uninstall.ja.md)、テスト結果は[リリースノート](docs/release-notes.ja.md)をご覧ください。

## 開発に参加する

[CONTRIBUTING.md](CONTRIBUTING.md)（英語）をご覧ください。Tintara は独立したプロジェクトで、対応アプリの開発元とは関係ありません。

## ライセンス

[MIT ライセンス](LICENSE)です。ただし、Claude Code に由来する 2 つのファイルは対象外です。詳しくは[第三者に関する表示](THIRD_PARTY_NOTICES.md)（英語）をご覧ください。使用した配色の出典も記載しています。

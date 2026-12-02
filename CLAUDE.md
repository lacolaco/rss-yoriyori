# CLAUDE.md

## Principles

### t_wada style TDD

**このプロジェクトでは機能追加・変更時にt_wadaスタイルのTDDを必ず適用する。例外なし。**

参考: [テスト駆動開発の定義 - t-wadaのブログ](https://t-wada.hatenablog.jp/entry/canon-tdd-by-kent-beck)

#### TDDの5ステップ（Kent Beck定義）

1. **テストリスト作成**: テストしたいシナリオのリストを書く
2. **1つ選んでテスト**: リストから1つだけ選び、失敗するテストを書く
3. **テストを通す**: 最小限の実装でテストを成功させる
4. **リファクタリング**: 設計を改善する（毎サイクル必須）
5. **繰り返し**: リストが空になるまで2に戻る

#### 計画の記録

**PLAN.local.md を常に参照・更新する。** テストリスト、サブタスク進捗、設計メモなど動的な計画はすべてここに記録。

#### 計画テンプレート（PLAN.local.mdに書く）

```markdown
## タスク: [タスク名]

### テストリスト
- [ ] 1. [振る舞いシナリオ1]
- [ ] 2. [振る舞いシナリオ2]
- [ ] 3. [振る舞いシナリオ3]

**ステータス: 承認待ち**

### 実行ログ

#### テスト1: [シナリオ名]
- RED: [失敗内容]
- GREEN: [実装内容]
- REFACTOR:
  - 命名: [確認結果・改善内容]
  - 重複: [確認結果・改善内容]
  - 責務: [確認結果・改善内容]
  - 抽出: [関数/変数の抽出有無]
```

#### 厳守事項

- **テストリストを先に作る**: コードを書く前にシナリオを洗い出す
- **承認を得てから実行**: テストリスト作成後、ユーザー承認なしに実行フェーズに進まない
- **1つずつ**: 複数のテストを一度に書かない
- **失敗を確認**: REDで `make test` 実行、失敗を見届けてからGREEN
- **毎回リファクタ**: 以下4項目を必ず確認し、結果を記録する
  - 命名: 変数名・関数名は意図を表しているか
  - 重複: 同じロジックが複数箇所にないか
  - 責務: 1つの関数が複数のことをしていないか
  - 抽出: ヘルパー関数や変数への抽出が必要か

#### TDDでないもの（t_wada指摘）

- テストを先にたくさん書いてしまう
- リファクタリングが行われていない
- テストを書く過程で設計が変わらない

ユーザーが実装する場合:
- Claudeはスキャフォールディング（ファイル特定、TODO(human)配置）のみ
- テスト・実装コードはユーザーが書く
- RED/GREEN/REFACTORの各フェーズはユーザーの報告を待つ

### 作業前確認

作業前に「何をどうするか」を宣言し、ユーザーの確認を得てから実行する。

### 確認不要事項

- TDDの適用（確認せず適用する）

### コミット前チェック（必須）

**コミット前に以下を必ず実行し、両方パスすることを確認する。省略禁止。**

```sh
make format-check  # フォーマット確認
make test          # テスト実行
```

CIは `make format-check` と `make test` の両方を実行する。ローカルで片方しか確認しないと、CIで失敗する。

## プロジェクト概要

rss_yoriyoriはGleam（JavaScriptターゲット）で書かれたRSSフィードアグリゲーター。Cloudflare Workers上で動作し、Cron Triggerで外部フィードを取得・統合してR2へ保存し、HTTPリクエストに対して配信する。

## ビルドコマンド

```sh
make build        # GleamをJavaScriptへコンパイル
make test         # GleamテストとWorkerテストを実行
make format       # コードフォーマット
make format-check # フォーマット確認
make deploy       # Cloudflare Workersへデプロイ（npx wrangler deploy）
```

## テスト

`make test`（`npm test`）で以下を順番に実行する。

1. `gleam test`（JavaScriptターゲット、`gleeunit`フレームワーク、テスト関数は`_test`サフィックスが必須）
2. `node --test test/worker.test.mjs`（Workerの`fetch`/`scheduled`ハンドラをインメモリR2と`fetch`スタブで検証）

ローカル環境で`mise`を使う場合は`mise exec gleam@1.14.0 -- make test`のように実行する。

## プロジェクト構成

```
├── src/                      # Gleamソースコード（JSターゲット）
│   ├── rss_yoriyori.gleam    # JS境界API（source_urls, build_feed, output_file）
│   ├── config.gleam          # feeds.json文字列のパース
│   └── feed/                 # フィード処理
│       ├── parser.gleam      # RSS/Atomパーサー
│       ├── aggregator.gleam  # フィード集約
│       ├── generator.gleam   # RSS生成
│       ├── date.gleam        # 日付処理
│       ├── html.gleam        # HTMLタグ除去
│       ├── xml.gleam         # XMLヘルパー
│       └── types.gleam       # 型定義
├── worker/
│   └── index.js              # Cloudflare Workersエントリーポイント（fetch / scheduled）
├── test/                     # GleamテストとWorkerテスト（worker.test.mjs）
├── terraform/                # GCPインフラ定義（撤去予定のため残置）
├── docs/                     # ドキュメント
├── gleam.toml                # Gleamプロジェクト設定（target = "javascript"）
├── package.json              # Node / Wrangler設定・テストスクリプト
├── wrangler.jsonc            # Cloudflare Workers / R2 / Cron Trigger設定
├── feeds.json                # フィード設定（Git管理）
└── Makefile                  # コマンド統一
```

## Gleam言語

詳細は [docs/gleam-tour.md](docs/gleam-tour.md) を参照。

## 開発ワークフロー

### ローカル開発

```sh
npm ci
make test
npx wrangler deploy --dry-run
```

### IaC・デプロイ構成

- `wrangler.jsonc` - Cloudflare Workers、R2バケット（`FEEDS`）、Cron Trigger（`*/10 * * * *`）設定
- `Makefile` - コマンド統一
- `.github/workflows/test.yml` - CI（`make test`、`make format-check`、`terraform plan`）
- `.github/workflows/deploy.yml` - CD（`main`へのpushまたは`workflow_dispatch`で`cloudflare/wrangler-action`を実行）
- `terraform/` - 既存GCPインフラ定義（撤去作業まで変更しない）

### CI/CDフロー

1. PRを作成 → `test.yml`（`test`/`lint`/`terraform`ジョブ）
2. `main`へマージ（または`workflow_dispatch`）→ `deploy.yml`がビルドしてCloudflare Workersへデプロイ

## ストレージ連携

Cloudflare R2バケット（バインディング名: `FEEDS`、バケット名: `rss-yoriyori`）を使用する。

- `scheduled`ハンドラが10分毎のCron Triggerで全フィードを並列取得し、`build_feed`で統合したRSS XMLを`env.FEEDS.put(output_file, xml, { httpMetadata: { contentType: "application/rss+xml" } })`で保存する
- `GET /feed.xml`ハンドラが`env.FEEDS.get(output_file)`で取得して配信する（未保存時は`404`）

## フィード設定

フィードURLや出力設定は`feeds.json`でGit管理：

```json
{
  "title": "RSS Yoriyori",
  "link": "https://example.com",
  "output_file": "feed.xml",
  "max_items": 100,
  "max_items_per_feed": 10,
  "max_age_days": 14,
  "feeds": [
    "https://example.com/feed.xml",
    { "url": "https://github.com/org/repo/releases.atom", "prefix": "[releases]" }
  ]
}
```

### feeds配列の形式

| 形式 | prefix | 結果 |
|------|--------|------|
| `"https://..."` | フィードタイトル | `[Feed Title] Article` |
| `{ "url": "...", "prefix": "[Custom]" }` | カスタム | `[Custom] Article` |
| `{ "url": "...", "prefix": "" }` | なし | `Article` |

## エンドポイント・スケジュール

- `GET /health` - ヘルスチェック（`200 OK`）
- `GET /feed.xml` - 集約済みフィード配信（R2から取得、未保存時は`404`）
- Cron Trigger (`*/10 * * * *`) - 全ソースを並列取得・統合し、R2へ`feed.xml`を保存

## 本番環境

- Cloudflare Workers: `rss-yoriyori`（`workers_dev: true`、R2バケット: `rss-yoriyori`）


# rss-yoriyori

複数のRSS/Atomフィードを1つに集約するGleam（JavaScriptターゲット）製フィードアグリゲーター。Cloudflare WorkersとR2上で動作する。

## 機能

- RSS 2.0/Atomフィードの自動判定・パース
- 複数フィードの統合（日付降順ソート、件数制限、経過日数フィルタ）
- Cloudflare R2への出力（`feed.xml`）
- Cloudflare Workers Cron Triggerによる定期実行（10分毎）

## エンドポイント・トリガー

| パス / トリガー | メソッド | 説明 |
|-----------------|----------|------|
| `/health` | GET | ヘルスチェック（`200 OK`） |
| `/feed.xml` | GET | 集約済みフィード取得（R2から配信） |
| `*/10 * * * *` | Cron Trigger | 外部フィードの並列取得・統合・R2保存 |

## 開発

### 前提条件

- Gleam 1.14.0
- Node.js 22以上/npm

### テスト

```sh
npm ci
make test    # Gleamテスト (JS) + Workerテストを実行
```

### コード品質・ビルド

```sh
make build                      # GleamをJavaScriptへコンパイル
make format-check               # フォーマットチェック
npx wrangler deploy --dry-run   # Workersバンドル・設定検証
```

## 設定

### フィード設定（feeds.json）

```json
{
  "title": "RSS Yoriyori",
  "link": "https://example.com",
  "output_file": "feed.xml",
  "max_items": 100,
  "max_items_per_feed": 5,
  "max_age_days": 7,
  "feeds": [
    "https://example.com/feed.xml",
    { "url": "https://github.com/org/repo/releases.atom", "prefix": "[releases]" }
  ]
}
```

### Workers設定（wrangler.jsonc）

- `r2_buckets`: バインディング名`FEEDS`、バケット名`rss-yoriyori`
- `triggers.crons`: `["*/10 * * * *"]`
- `build.command`: `gleam build`

## デプロイ

`main`ブランチへのpushおよび`workflow_dispatch`で、GitHub Actions（`cloudflare/wrangler-action`）によりCloudflare Workersへ自動デプロイする（シークレット: `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`）。

### インフラ構成

- **Cloudflare Workers**: HTTP配信（`fetch`）と定期集約（`scheduled`）
- **Cloudflare R2**: 集約済み`feed.xml`の保存
- **Cron Trigger**: 10分毎に全ソースを取得・統合

### 手動デプロイ

```sh
make deploy  # npx wrangler deploy
```

## アーキテクチャ

```
┌──────────────────────────┐
│  Cron Trigger (10分毎)   │
└────────────┬─────────────┘
             ▼
┌──────────────────────────┐     ┌──────────────────────────┐
│    Cloudflare Workers    │────▶│      外部フィード        │
│  (worker/index.js +      │     │       (RSS / Atom)       │
│   Gleam JSコア)          │     └──────────────────────────┘
└────────────┬─────────────┘
             │ put / get
             ▼
┌──────────────────────────┐
│      Cloudflare R2       │
│       (feed.xml)         │
└──────────────────────────┘
```

## ドキュメント

- [Gleam言語ツアー](docs/gleam-tour.md) - このプロジェクトのコードで学ぶGleam入門
- [CLAUDE.md](CLAUDE.md) - 開発ガイドライン

## ライセンス

MIT

// feed/aggregator.gleam - フィード統合ロジック
//
// 取得済みフィードをパースして1つのRSS XMLに統合

import config.{type FeedConfig, type FeedSource}
import feed/date.{type Time}
import feed/generator
import feed/html
import feed/parser
import feed/types.{type Feed, type FeedItem, Feed, FeedItem}
import gleam/list
import gleam/option.{None, Some}
import gleam/order

/// 取得済みフィード一覧をパース・統合し、RSS 2.0 XMLを生成する
/// 取得失敗（Error）やパース失敗のソースはスキップする
pub fn build(
  config: FeedConfig,
  fetched: List(#(FeedSource, Result(String, String))),
) -> String {
  let feeds =
    fetched
    |> list.filter_map(fn(entry) {
      let #(source, body_result) = entry
      case body_result {
        Error(_) -> Error(Nil)
        Ok(body) ->
          case parser.parse(body) {
            Ok(feed) -> Ok(#(feed, source.prefix))
            Error(_) -> Error(Nil)
          }
      }
    })

  let threshold_date = date.threshold_from_max_age_days(config.max_age_days)

  merge_feeds(
    feeds,
    config.title,
    config.link,
    config.max_items,
    config.max_items_per_feed,
    threshold_date,
  )
  |> generator.to_rss
}

/// 複数のフィードを1つに統合
/// - 全フィードのアイテムを結合
/// - 日付降順でソート
/// - max_items件に制限
pub fn merge_feeds(
  feeds: List(#(Feed, option.Option(String))),
  title: String,
  link: String,
  max_items: Int,
  max_items_per_feed: Int,
  threshold_date: option.Option(Time),
) -> Feed {
  let items =
    feeds
    |> list.flat_map(fn(feed_with_prefix) {
      let #(feed, prefix_config) = feed_with_prefix
      process_feed_items(
        feed,
        prefix_config,
        threshold_date,
        max_items_per_feed,
      )
    })
    |> sort_by_date_desc
    |> list.take(max_items)
    |> list.map(sanitize_title)

  Feed(title: title, link: link, description: None, items: items)
}

/// 1つのフィードのアイテムを処理
/// - 日付でフィルタ
/// - max_items_per_feed件に制限
/// - prefixを適用
fn process_feed_items(
  feed: Feed,
  prefix_config: option.Option(String),
  threshold_date: option.Option(Time),
  max_items_per_feed: Int,
) -> List(FeedItem) {
  feed.items
  |> list.filter(fn(item) { is_recent(item, threshold_date) })
  |> list.take(max_items_per_feed)
  |> list.map(fn(item) {
    FeedItem(..item, title: apply_prefix(item.title, feed.title, prefix_config))
  })
}

/// アイテムが閾値より新しいか判定
fn is_recent(item: FeedItem, threshold_date: option.Option(Time)) -> Bool {
  case threshold_date {
    None -> True
    Some(threshold) ->
      case item.pub_date {
        Some(pub_date) -> date.is_after(pub_date, threshold)
        None -> False
      }
  }
}

/// タイトルからHTMLタグを除去
fn sanitize_title(item: FeedItem) -> FeedItem {
  FeedItem(..item, title: html.strip_tags(item.title))
}

/// タイトルにprefixを適用
fn apply_prefix(
  item_title: String,
  feed_title: String,
  prefix_config: option.Option(String),
) -> String {
  case prefix_config {
    None -> "[" <> feed_title <> "] " <> item_title
    Some("") -> item_title
    Some(custom) -> custom <> " " <> item_title
  }
}

/// アイテムを日付降順でソート（新しいものが先）
fn sort_by_date_desc(items: List(FeedItem)) -> List(FeedItem) {
  list.sort(items, fn(a, b) {
    case a.pub_date, b.pub_date {
      Some(date_a), Some(date_b) -> date.compare_desc(date_a, date_b)
      Some(_), None -> order.Lt
      None, Some(_) -> order.Gt
      None, None -> order.Eq
    }
  })
}

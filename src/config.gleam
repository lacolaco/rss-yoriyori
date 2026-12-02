// config.gleam - アプリケーション設定
//
// feeds.json文字列のパースを担当

import gleam/dynamic/decode
import gleam/json
import gleam/option.{type Option, None, Some}
import gleam/result

/// フィードソース（URLとオプションのprefix）
pub type FeedSource {
  FeedSource(url: String, prefix: Option(String))
}

/// フィード設定（feeds.jsonから読み込み）
pub type FeedConfig {
  FeedConfig(
    title: String,
    link: String,
    output_file: String,
    max_items: Int,
    max_items_per_feed: Int,
    max_age_days: Int,
    feed_sources: List(FeedSource),
  )
}

/// feeds.json文字列をパースしてFeedConfigを返す
pub fn parse(json_str: String) -> Result(FeedConfig, String) {
  let decoder = {
    use title <- decode.field("title", decode.string)
    use link <- decode.field("link", decode.string)
    use output_file <- decode.field("output_file", decode.string)
    use max_items <- decode.field("max_items", decode.int)
    use max_items_per_feed <- decode.field("max_items_per_feed", decode.int)
    use max_age_days <- decode.field("max_age_days", decode.int)
    use feed_sources <- decode.field(
      "feeds",
      decode.list(feed_source_decoder()),
    )
    decode.success(FeedConfig(
      title: title,
      link: link,
      output_file: output_file,
      max_items: max_items,
      max_items_per_feed: max_items_per_feed,
      max_age_days: max_age_days,
      feed_sources: feed_sources,
    ))
  }

  json.parse(json_str, decoder)
  |> result.replace_error("Failed to parse feeds.json")
}

/// FeedSourceのデコーダー（文字列またはオブジェクト）
pub fn feed_source_decoder() -> decode.Decoder(FeedSource) {
  // 文字列の場合: URLのみ、prefix=None
  let string_decoder =
    decode.string
    |> decode.map(fn(url) { FeedSource(url: url, prefix: None) })

  // オブジェクトの場合: url必須、prefixオプション
  let object_decoder = {
    use url <- decode.field("url", decode.string)
    use prefix <- decode.optional_field(
      "prefix",
      None,
      decode.map(decode.string, Some),
    )
    decode.success(FeedSource(url: url, prefix: prefix))
  }

  decode.one_of(string_decoder, [object_decoder])
}

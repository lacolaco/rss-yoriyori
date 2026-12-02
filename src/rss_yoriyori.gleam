// rss_yoriyori.gleam - JavaScript (Cloudflare Workers) 向けエントリーポイント

import config
import feed/aggregator
import gleam/dict
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/option.{None, Some}
import gleam/result

/// feeds.jsonの文字列からソースURL一覧をJSON配列文字列として返す
pub fn source_urls(feeds_json: String) -> Result(String, String) {
  use cfg <- result.try(config.parse(feeds_json))

  cfg.feed_sources
  |> list.map(fn(source) { source.url })
  |> json.array(json.string)
  |> json.to_string
  |> Ok
}

/// feeds.jsonと取得結果JSON（url -> bodyまたはnull）からRSS XMLを生成して返す
pub fn build_feed(
  feeds_json: String,
  fetched_json: String,
) -> Result(String, String) {
  use cfg <- result.try(config.parse(feeds_json))
  use fetched_map <- result.try(
    json.parse(
      fetched_json,
      decode.dict(decode.string, decode.optional(decode.string)),
    )
    |> result.replace_error("Failed to parse fetched feeds JSON"),
  )

  let fetched =
    cfg.feed_sources
    |> list.map(fn(source) {
      let body_result = case dict.get(fetched_map, source.url) {
        Ok(Some(body)) -> Ok(body)
        Ok(None) -> Error("Fetch failed")
        Error(Nil) -> Error("Missing fetch result")
      }
      #(source, body_result)
    })

  Ok(aggregator.build(cfg, fetched))
}

/// feeds.jsonの文字列からoutput_fileを返す
pub fn output_file(feeds_json: String) -> Result(String, String) {
  use cfg <- result.try(config.parse(feeds_json))
  Ok(cfg.output_file)
}

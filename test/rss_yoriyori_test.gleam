import gleam/string
import gleeunit
import rss_yoriyori

pub fn main() -> Nil {
  gleeunit.main()
}

const sample_feeds_json = "{
  \"title\": \"Combined Feed\",
  \"link\": \"https://example.com/feed.xml\",
  \"output_file\": \"feed.xml\",
  \"max_items\": 100,
  \"max_items_per_feed\": 5,
  \"max_age_days\": 0,
  \"feeds\": [
    \"https://a.example/rss\",
    {\"url\": \"https://b.example/atom\", \"prefix\": \"[B]\"}
  ]
}"

pub fn source_urls_returns_json_array_in_order_test() {
  let result = rss_yoriyori.source_urls(sample_feeds_json)
  assert result == Ok("[\"https://a.example/rss\",\"https://b.example/atom\"]")
}

pub fn source_urls_invalid_json_returns_error_test() {
  let result = rss_yoriyori.source_urls("{invalid")
  assert result == Error("Failed to parse feeds.json")
}

pub fn output_file_returns_configured_output_file_test() {
  let result = rss_yoriyori.output_file(sample_feeds_json)
  assert result == Ok("feed.xml")
}

pub fn output_file_invalid_json_returns_error_test() {
  let result = rss_yoriyori.output_file("{invalid")
  assert result == Error("Failed to parse feeds.json")
}

pub fn build_feed_builds_rss_skipping_failed_sources_test() {
  let valid_rss =
    "<?xml version=\\\"1.0\\\" encoding=\\\"UTF-8\\\"?><rss version=\\\"2.0\\\"><channel><title>Blog A</title><link>https://a.example</link><item><title>Post A</title><link>https://a.example/1</link></item></channel></rss>"
  let fetched_json =
    "{\"https://a.example/rss\":\""
    <> valid_rss
    <> "\",\"https://b.example/atom\":null}"

  let assert Ok(xml) = rss_yoriyori.build_feed(sample_feeds_json, fetched_json)
  assert string.contains(xml, "<title>Combined Feed</title>")
  assert string.contains(xml, "<title>[Blog A] Post A</title>")
}

pub fn build_feed_invalid_json_returns_error_test() {
  let result = rss_yoriyori.build_feed(sample_feeds_json, "{invalid")
  assert result == Error("Failed to parse fetched feeds JSON")
}

// aggregator_test.gleam - フィード統合ロジックのテスト

import config.{FeedConfig, FeedSource}
import feed/aggregator
import feed/types.{type Feed, Feed, FeedItem}
import gleam/list
import gleam/option.{None, Some}
import gleam/string
import test_helper.{feed, item, some_date}

// ----------------------------------------------------------------------------
// merge_feeds テスト
// ----------------------------------------------------------------------------

pub fn merge_empty_feeds_test() {
  let result =
    aggregator.merge_feeds([], "Combined", "https://example.com", 100, 10, None)

  assert result.title == "Combined"
  assert result.link == "https://example.com"
  assert result.items == []
}

// 既存テスト用ヘルパー: prefixなしでフィードをラップ
fn with_no_prefix(f: Feed) -> #(Feed, option.Option(String)) {
  #(f, Some(""))
}

pub fn merge_single_feed_test() {
  let test_feed =
    feed(fn(f) {
      Feed(..f, items: [item(fn(i) { FeedItem(..i, title: "Article 1") })])
    })

  let result =
    aggregator.merge_feeds(
      [with_no_prefix(test_feed)],
      "Combined",
      "https://example.com",
      100,
      10,
      None,
    )

  assert result.title == "Combined"
  assert list.length(result.items) == 1
  let assert [merged_item] = result.items
  assert merged_item.title == "Article 1"
}

pub fn merge_multiple_feeds_test() {
  let feed_a =
    feed(fn(f) {
      Feed(..f, items: [
        item(fn(i) {
          FeedItem(
            ..i,
            title: "Old Article",
            pub_date: some_date("2025-01-01T12:00:00Z"),
          )
        }),
      ])
    })
  let feed_b =
    feed(fn(f) {
      Feed(..f, items: [
        item(fn(i) {
          FeedItem(
            ..i,
            title: "New Article",
            pub_date: some_date("2025-01-02T12:00:00Z"),
          )
        }),
      ])
    })

  let result =
    aggregator.merge_feeds(
      [with_no_prefix(feed_a), with_no_prefix(feed_b)],
      "Combined",
      "https://example.com",
      100,
      10,
      None,
    )

  assert list.length(result.items) == 2
}

pub fn merge_feeds_limits_test() {
  let items =
    list.range(1, 150)
    |> list.map(fn(n) {
      item(fn(i) { FeedItem(..i, title: "Article " <> string.inspect(n)) })
    })

  let test_feed = feed(fn(f) { Feed(..f, items: items) })

  let result =
    aggregator.merge_feeds(
      [with_no_prefix(test_feed)],
      "Combined",
      "https://example.com",
      5,
      10,
      None,
    )

  assert list.length(result.items) == 5
}

pub fn merge_feeds_sorts_by_date_desc_test() {
  let test_feed =
    feed(fn(f) {
      Feed(..f, items: [
        item(fn(i) {
          FeedItem(
            ..i,
            title: "Old",
            pub_date: some_date("2025-01-01T12:00:00Z"),
          )
        }),
        item(fn(i) {
          FeedItem(
            ..i,
            title: "New",
            pub_date: some_date("2025-01-15T12:00:00Z"),
          )
        }),
      ])
    })

  let result =
    aggregator.merge_feeds(
      [with_no_prefix(test_feed)],
      "Combined",
      "https://example.com",
      100,
      10,
      None,
    )

  let assert [first, second] = result.items
  assert first.title == "New"
  assert second.title == "Old"
}

// ----------------------------------------------------------------------------
// merge_feeds でのタイトルサニタイズ テスト
// ----------------------------------------------------------------------------

pub fn merge_feeds_strips_html_from_title_test() {
  let test_feed =
    feed(fn(f) {
      Feed(..f, items: [
        item(fn(i) { FeedItem(..i, title: "<b>Bold Title</b>") }),
      ])
    })

  let result =
    aggregator.merge_feeds(
      [with_no_prefix(test_feed)],
      "Combined",
      "https://example.com",
      100,
      10,
      None,
    )

  let assert [merged_item] = result.items
  assert merged_item.title == "Bold Title"
}

// ----------------------------------------------------------------------------
// max_age_days テスト
// ----------------------------------------------------------------------------

pub fn merge_feeds_filters_old_items_test() {
  let test_feed =
    feed(fn(f) {
      Feed(..f, items: [
        item(fn(i) {
          FeedItem(
            ..i,
            title: "Recent",
            pub_date: some_date("2025-01-25T12:00:00Z"),
          )
        }),
        item(fn(i) {
          FeedItem(
            ..i,
            title: "Old",
            pub_date: some_date("2024-12-26T12:00:00Z"),
          )
        }),
      ])
    })

  let result =
    aggregator.merge_feeds(
      [with_no_prefix(test_feed)],
      "Combined",
      "https://example.com",
      100,
      10,
      some_date("2025-01-15T12:00:00Z"),
    )

  assert list.length(result.items) == 1
  let assert [only_item] = result.items
  assert only_item.title == "Recent"
}

pub fn merge_feeds_keeps_all_when_no_max_age_test() {
  let test_feed =
    feed(fn(f) {
      Feed(..f, items: [
        item(fn(i) {
          FeedItem(
            ..i,
            title: "Article 1",
            pub_date: some_date("2025-01-01T12:00:00Z"),
          )
        }),
        item(fn(i) {
          FeedItem(
            ..i,
            title: "Article 2",
            pub_date: some_date("2024-01-01T12:00:00Z"),
          )
        }),
      ])
    })

  let result =
    aggregator.merge_feeds(
      [with_no_prefix(test_feed)],
      "Combined",
      "https://example.com",
      100,
      10,
      None,
    )

  assert list.length(result.items) == 2
}

pub fn merge_feeds_excludes_items_without_date_test() {
  let test_feed =
    feed(fn(f) {
      Feed(..f, items: [
        item(fn(i) {
          FeedItem(
            ..i,
            title: "Recent",
            pub_date: some_date("2025-01-20T12:00:00Z"),
          )
        }),
        item(fn(i) { FeedItem(..i, title: "No Date") }),
      ])
    })

  let result =
    aggregator.merge_feeds(
      [with_no_prefix(test_feed)],
      "Combined",
      "https://example.com",
      100,
      10,
      some_date("2025-01-15T12:00:00Z"),
    )

  assert list.length(result.items) == 1
  let assert [only_item] = result.items
  assert only_item.title == "Recent"
}

// ----------------------------------------------------------------------------
// max_items_per_feed テスト
// ----------------------------------------------------------------------------

pub fn merge_feeds_limits_per_feed_test() {
  let make_items = fn(prefix: String) {
    list.range(1, 6)
    |> list.map(fn(n) {
      item(fn(i) { FeedItem(..i, title: prefix <> string.inspect(n)) })
    })
  }

  let feed1 =
    feed(fn(f) {
      Feed(..f, title: "Feed 1", items: make_items("Feed1 Article "))
    })
  let feed2 =
    feed(fn(f) {
      Feed(..f, title: "Feed 2", items: make_items("Feed2 Article "))
    })

  let result =
    aggregator.merge_feeds(
      [with_no_prefix(feed1), with_no_prefix(feed2)],
      "Combined",
      "https://example.com",
      100,
      2,
      None,
    )

  assert list.length(result.items) == 4
  let assert [first, second, third, fourth] = result.items
  assert first.title == "Feed1 Article 1"
  assert second.title == "Feed1 Article 2"
  assert third.title == "Feed2 Article 1"
  assert fourth.title == "Feed2 Article 2"
}

// ----------------------------------------------------------------------------
// prefix テスト
// ----------------------------------------------------------------------------

pub fn merge_feeds_prefix_none_uses_feed_title_test() {
  // prefix=Noneのとき、フィードタイトルがprefixとして付く
  let test_feed =
    feed(fn(f) {
      Feed(..f, title: "My Blog", items: [
        item(fn(i) { FeedItem(..i, title: "Article") }),
      ])
    })

  let result =
    aggregator.merge_feeds(
      [#(test_feed, None)],
      "Combined",
      "https://example.com",
      100,
      10,
      None,
    )

  let assert [merged_item] = result.items
  assert merged_item.title == "[My Blog] Article"
}

pub fn merge_feeds_prefix_empty_string_no_prefix_test() {
  // prefix=Some("")のとき、prefixが付かない
  let test_feed =
    feed(fn(f) {
      Feed(..f, title: "My Blog", items: [
        item(fn(i) { FeedItem(..i, title: "Article") }),
      ])
    })

  let result =
    aggregator.merge_feeds(
      [#(test_feed, Some(""))],
      "Combined",
      "https://example.com",
      100,
      10,
      None,
    )

  let assert [merged_item] = result.items
  assert merged_item.title == "Article"
}

pub fn merge_feeds_prefix_custom_value_test() {
  // prefix=Some("[ng]")のとき、カスタムprefixが付く
  let test_feed =
    feed(fn(f) {
      Feed(..f, title: "My Blog", items: [
        item(fn(i) { FeedItem(..i, title: "Article") }),
      ])
    })

  let result =
    aggregator.merge_feeds(
      [#(test_feed, Some("[ng]"))],
      "Combined",
      "https://example.com",
      100,
      10,
      None,
    )

  let assert [merged_item] = result.items
  assert merged_item.title == "[ng] Article"
}

pub fn merge_feeds_multiple_feeds_with_different_prefixes_test() {
  // 複数フィードを統合したとき、各記事に出典元のprefix設定が反映される
  let feed_a =
    feed(fn(f) {
      Feed(..f, title: "Blog A", items: [
        item(fn(i) {
          FeedItem(
            ..i,
            title: "Article A",
            pub_date: some_date("2025-01-02T12:00:00Z"),
          )
        }),
      ])
    })
  let feed_b =
    feed(fn(f) {
      Feed(..f, title: "Blog B", items: [
        item(fn(i) {
          FeedItem(
            ..i,
            title: "Article B",
            pub_date: some_date("2025-01-01T12:00:00Z"),
          )
        }),
      ])
    })

  let result =
    aggregator.merge_feeds(
      [
        #(feed_a, None),
        #(feed_b, Some("[custom]")),
      ],
      "Combined",
      "https://example.com",
      100,
      10,
      None,
    )

  assert list.length(result.items) == 2
  let assert [first, second] = result.items
  // feed_aはprefix=None → フィードタイトルがprefix
  assert first.title == "[Blog A] Article A"
  // feed_bはprefix=Some("[custom]") → カスタムprefix
  assert second.title == "[custom] Article B"
}

// ----------------------------------------------------------------------------
// build テスト
// ----------------------------------------------------------------------------

pub fn build_skips_fetch_and_parse_failures_and_generates_rss_test() {
  let feed_config =
    FeedConfig(
      title: "Combined Feed",
      link: "https://example.com",
      output_file: "feed.xml",
      max_items: 100,
      max_items_per_feed: 10,
      max_age_days: 0,
      feed_sources: [
        FeedSource(url: "https://a.example/rss", prefix: None),
        FeedSource(url: "https://b.example/rss", prefix: Some("[B]")),
        FeedSource(url: "https://c.example/rss", prefix: None),
      ],
    )

  let valid_rss =
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?>
    <rss version=\"2.0\">
      <channel>
        <title>Blog A</title>
        <link>https://a.example</link>
        <item>
          <title>Valid Post</title>
          <link>https://a.example/1</link>
        </item>
      </channel>
    </rss>"

  let fetched = [
    #(FeedSource(url: "https://a.example/rss", prefix: None), Ok(valid_rss)),
    #(
      FeedSource(url: "https://b.example/rss", prefix: Some("[B]")),
      Error("HTTP 500"),
    ),
    #(FeedSource(url: "https://c.example/rss", prefix: None), Ok("<invalid>")),
  ]

  let xml = aggregator.build(feed_config, fetched)

  assert string.contains(xml, "<title>Combined Feed</title>")
  assert string.contains(xml, "<title>[Blog A] Valid Post</title>")
  assert string.contains(xml, "<link>https://a.example/1</link>")
}

import { describe, it } from "node:test";
import assert from "node:assert/strict";
import feeds from "../feeds.json" with { type: "json" };
import worker from "../worker/index.js";

function createFakeR2() {
  const store = new Map();
  return {
    async get(key) {
      if (!store.has(key)) return null;
      const entry = store.get(key);
      return {
        body: entry.body,
        httpMetadata: entry.httpMetadata,
        async text() {
          return entry.body;
        },
      };
    },
    async put(key, value, options = {}) {
      store.set(key, { body: value, httpMetadata: options.httpMetadata });
    },
  };
}

function createCtx() {
  const pending = [];
  return {
    waitUntil(promise) {
      pending.push(Promise.resolve(promise));
    },
    async drain() {
      await Promise.all(pending);
    },
  };
}

function getExpectedUrls() {
  return feeds.feeds.map((entry) => (typeof entry === "string" ? entry : entry.url));
}

function makeRssFeed(index, pubDate) {
  return `<?xml version="1.0" encoding="UTF-8"?>
    <rss version="2.0">
      <channel>
        <title>Source ${index}</title>
        <link>https://example.com/${index}</link>
        <item>
          <title>Item ${index}</title>
          <link>https://example.com/item/${index}</link>
          <pubDate>${pubDate}</pubDate>
        </item>
      </channel>
    </rss>`;
}

describe("worker", () => {
  it("GET /health returns 200 OK", async () => {
    const env = { FEEDS: createFakeR2() };
    const ctx = createCtx();
    const res = await worker.fetch(new Request("https://example.com/health"), env, ctx);

    assert.equal(res.status, 200);
    assert.equal(await res.text(), "OK");
  });

  it("GET /feed.xml returns stored feed with XML content-type and cache-control", async () => {
    const r2 = createFakeR2();
    const xml = '<?xml version="1.0"?><rss><channel><title>Test</title></channel></rss>';
    await r2.put("feed.xml", xml);
    const env = { FEEDS: r2 };
    const ctx = createCtx();

    const res = await worker.fetch(new Request("https://example.com/feed.xml"), env, ctx);

    assert.equal(res.status, 200);
    assert.equal(res.headers.get("content-type"), "application/xml; charset=utf-8");
    assert.equal(res.headers.get("cache-control"), "public, max-age=300, s-maxage=600");
    assert.equal(await res.text(), xml);
  });

  it("GET /feed.xml returns 404 when not stored", async () => {
    const env = { FEEDS: createFakeR2() };
    const ctx = createCtx();

    const res = await worker.fetch(new Request("https://example.com/feed.xml"), env, ctx);

    assert.equal(res.status, 404);
  });

  it("returns 405 for unsupported methods on known paths and 404 for unknown paths", async () => {
    const env = { FEEDS: createFakeR2() };
    const ctx = createCtx();

    const postHealth = await worker.fetch(
      new Request("https://example.com/health", { method: "POST" }),
      env,
      ctx,
    );
    const postFeed = await worker.fetch(
      new Request("https://example.com/feed.xml", { method: "POST" }),
      env,
      ctx,
    );
    const unknown = await worker.fetch(new Request("https://example.com/unknown"), env, ctx);

    assert.equal(postHealth.status, 405);
    assert.equal(postFeed.status, 405);
    assert.equal(unknown.status, 404);
  });

  it("scheduled fetches every source in feeds.json, builds merged feed, and saves to R2", async (t) => {
    const r2 = createFakeR2();
    const env = { FEEDS: r2 };
    const ctx = createCtx();
    const expectedUrls = getExpectedUrls();
    const fetchedUrls = [];
    const nowRfc2822 = new Date().toUTCString();

    const originalFetch = globalThis.fetch;
    t.after(() => {
      globalThis.fetch = originalFetch;
    });

    globalThis.fetch = async (url, init) => {
      fetchedUrls.push(url);
      assert.ok(init?.signal instanceof AbortSignal);
      const index = expectedUrls.indexOf(url);
      return new Response(makeRssFeed(index, nowRfc2822), { status: 200 });
    };

    await worker.scheduled({ cron: "*/10 * * * *" }, env, ctx);
    await ctx.drain();

    assert.deepEqual(fetchedUrls.sort(), [...expectedUrls].sort());
    const stored = await r2.get("feed.xml");
    assert.ok(stored);
    assert.equal(stored.httpMetadata?.contentType, "application/rss+xml");
    const body = await stored.text();
    assert.ok(body.includes(`<title>${feeds.title}</title>`));
    for (let i = 0; i < expectedUrls.length; i++) {
      assert.ok(body.includes(`Item ${i}</title>`));
    }
  });

  it("scheduled still builds feed.xml when some sources fail to fetch", async (t) => {
    const r2 = createFakeR2();
    const env = { FEEDS: r2 };
    const ctx = createCtx();
    const expectedUrls = getExpectedUrls();
    const nowRfc2822 = new Date().toUTCString();

    const originalFetch = globalThis.fetch;
    t.after(() => {
      globalThis.fetch = originalFetch;
    });

    globalThis.fetch = async (url) => {
      const index = expectedUrls.indexOf(url);
      if (index === 0) {
        throw new Error("Network error");
      }
      if (index === 1) {
        return new Response("Internal Server Error", { status: 500 });
      }
      return new Response(makeRssFeed(index, nowRfc2822), { status: 200 });
    };

    await worker.scheduled({ cron: "*/10 * * * *" }, env, ctx);
    await ctx.drain();

    const stored = await r2.get("feed.xml");
    assert.ok(stored);
    const body = await stored.text();
    assert.ok(!body.includes("Item 0</title>"));
    assert.ok(!body.includes("Item 1</title>"));
    for (let i = 2; i < expectedUrls.length; i++) {
      assert.ok(body.includes(`Item ${i}</title>`));
    }
  });
});

import feeds from "../feeds.json" with { type: "json" };
import {
  build_feed,
  output_file,
  source_urls,
} from "../build/dev/javascript/rss_yoriyori/rss_yoriyori.mjs";

const feedsJson = JSON.stringify(feeds);

function unwrapResult(result) {
  if (!result.isOk()) {
    throw new Error(result[0]);
  }
  return result[0];
}

function getOutputKey() {
  return unwrapResult(output_file(feedsJson));
}

function methodNotAllowed() {
  return new Response("Method Not Allowed", {
    status: 405,
    headers: { allow: "GET" },
  });
}

async function fetchFeed(url) {
  const response = await fetch(url, { signal: AbortSignal.timeout(10000) });
  if (response.status !== 200) {
    throw new Error(`HTTP ${response.status} for ${url}`);
  }
  return await response.text();
}

async function aggregateFeeds(env) {
  const urls = JSON.parse(unwrapResult(source_urls(feedsJson)));
  const settled = await Promise.allSettled(urls.map(fetchFeed));
  const fetched = Object.fromEntries(
    urls.map((url, index) => [
      url,
      settled[index].status === "fulfilled" ? settled[index].value : null,
    ]),
  );
  const xml = unwrapResult(build_feed(feedsJson, JSON.stringify(fetched)));
  await env.FEEDS.put(getOutputKey(), xml, {
    httpMetadata: { contentType: "application/rss+xml" },
  });
}

export async function handleFetch(request, env, _ctx) {
  const url = new URL(request.url);

  if (url.pathname === "/health") {
    return request.method === "GET"
      ? new Response("OK", { status: 200 })
      : methodNotAllowed();
  }

  if (url.pathname === "/feed.xml") {
    if (request.method !== "GET") {
      return methodNotAllowed();
    }
    const object = await env.FEEDS.get(getOutputKey());
    if (!object) {
      return new Response("Not Found", { status: 404 });
    }
    return new Response(await object.text(), {
      status: 200,
      headers: {
        "content-type": "application/xml; charset=utf-8",
        "cache-control": "public, max-age=300, s-maxage=600",
      },
    });
  }

  return new Response("Not Found", { status: 404 });
}

export async function handleScheduled(_event, env, ctx) {
  ctx.waitUntil(aggregateFeeds(env));
}

export default {
  fetch: handleFetch,
  scheduled: handleScheduled,
};

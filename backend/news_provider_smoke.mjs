
import assert from "node:assert/strict";
import {
  filterAndNormalizeItems,
  handleNews,
  parsePublishedDate,
  parseRssItems,
} from "./src/content/news.js";

const originalFetch = globalThis.fetch;
const now = Date.now();

const recentDate = new Date(now - 2 * 60 * 60 * 1000).toUTCString();
const oldDate = new Date(now - 9 * 24 * 60 * 60 * 1000).toUTCString();
const veryOldDate = new Date(now - 40 * 24 * 60 * 60 * 1000).toUTCString();
const farFutureDate = new Date(now + 3 * 24 * 60 * 60 * 1000).toUTCString();

try {
  const normalized = filterAndNormalizeItems(
    [
      {
        title: "خبر حديث",
        link: "https://example.com/fresh",
        pubDate: recentDate,
      },
      {
        title: "خبر قديم",
        link: "https://example.com/old",
        pubDate: oldDate,
      },
      {
        title: "خبر بتاريخ مستقبلي",
        link: "https://example.com/future",
        pubDate: farFutureDate,
      },
      {
        title: "خبر بلا تاريخ",
        link: "https://example.com/undated",
        pubDate: "",
      },
    ],
    { now, maxAgeDays: 7 }
  );

  assert.deepEqual(
    normalized.items.map((item) => item.title),
    ["خبر حديث"]
  );

  assert.equal(normalized.stats.staleDiscarded, 1);
  assert.equal(normalized.stats.futureDiscarded, 1);
  assert.equal(normalized.stats.undatedDiscarded, 1);
  assert.equal(normalized.stats.maxAgeDays, 7);

  const parsed = parseRssItems(
    `
    <rss><channel><item>
      <title><![CDATA[عنوان تجريبي]]></title>
      <link>https://example.com/story?utm_source=test</link>
      <pubDate>${recentDate}</pubDate>
      <description><![CDATA[وصف الخبر]]></description>
    </item></channel></rss>
    `,
    "مصدر تجريبي"
  );

  assert.equal(parsed.length, 1);
  assert.equal(parsed[0].title, "عنوان تجريبي");
  assert.equal(parsed[0].link, "https://example.com/story");
  assert.equal(parsed[0].source, "مصدر تجريبي");

  const atomParsed = parseRssItems(
    `
    <feed xmlns="http://www.w3.org/2005/Atom"><entry>
      <title>خبر Atom</title>
      <link rel="alternate" href="https://example.com/atom" />
      <updated>${recentDate}</updated>
      <summary>ملخص Atom</summary>
    </entry></feed>
    `,
    "مصدر Atom"
  );

  assert.equal(atomParsed.length, 1);
  assert.equal(atomParsed[0].link, "https://example.com/atom");
  assert.equal(atomParsed[0].pubDate, recentDate);
  assert.equal(parsePublishedDate("1795950000"), 1795950000000);

  const rss = `
    <rss><channel>
      <item>
        <title>خبر حديث من الاختبار</title>
        <link>https://example.com/live-fresh</link>
        <pubDate>${recentDate}</pubDate>
        <description>خبر حديث</description>
      </item>
      <item>
        <title>خبر احتياطي عمره تسعة أيام</title>
        <link>https://example.com/live-old</link>
        <pubDate>${oldDate}</pubDate>
        <description>خبر احتياطي</description>
      </item>
      <item>
        <title>خبر أقدم من شهر</title>
        <link>https://example.com/live-very-old</link>
        <pubDate>${veryOldDate}</pubDate>
      </item>
      <item>
        <title>خبر بلا تاريخ في المصدر</title>
        <link>https://example.com/live-undated</link>
      </item>
    </channel></rss>
  `;

  let feedCalls = 0;

  globalThis.fetch = async (_url, options = {}) => {
    feedCalls++;

    assert.equal(options.method, "GET");
    assert.match(options.headers["Cache-Control"], /no-store/);
    assert.match(options.headers.Pragma, /no-cache/);
    assert.equal(options.cf.cacheTtl, 0);

    return new Response(rss, {
      status: 200,
      headers: {
        "Content-Type": "application/rss+xml",
      },
    });
  };

  const response = await handleNews();
  const body = await response.json();

  assert.equal(response.status, 200);
  assert.equal(body.ok, true);
  assert.ok(feedCalls >= 8);

  assert.ok(
    body.items.some(
      (item) => item.title === "خبر حديث من الاختبار"
    )
  );

  assert.ok(
    !body.items.some(
      (item) => item.title === "خبر احتياطي عمره تسعة أيام"
    )
  );

  assert.ok(
    !body.items.some(
      (item) => item.title === "خبر أقدم من شهر"
    )
  );

  assert.ok(
    !body.items.some(
      (item) => item.title === "خبر بلا تاريخ في المصدر"
    )
  );

  assert.equal(body.freshness.usedOlderFallback, false);
  assert.equal(body.freshness.fallbackWindowDays, 7);
  assert.equal(body.freshness.olderFallbackItems, 0);

  assert.ok(
    body.items.every(
      (item) => parsePublishedDate(item.pubDate) != null
    )
  );

  assert.ok(body.sourceStatus.every((source) => source.ok));

  assert.match(
    response.headers.get("Cache-Control") || "",
    /no-store/
  );

  globalThis.fetch = async () =>
    new Response("upstream unavailable", { status: 503 });

  const unavailable = await handleNews();
  const unavailableBody = await unavailable.json();

  assert.equal(unavailable.status, 502);
  assert.equal(unavailableBody.ok, false);
  assert.equal(
    unavailableBody.error,
    "NEWS_SOURCES_UNAVAILABLE"
  );
  assert.deepEqual(unavailableBody.items, []);
  assert.ok(unavailableBody.sourceStatus.length >= 8);

  const categoryRequests = [];

  globalThis.fetch = async (url, options = {}) => {
    categoryRequests.push(String(url));

    assert.equal(options.method, "GET");

    return new Response(rss, {
      status: 200,
      headers: {
        "Content-Type": "application/rss+xml",
      },
    });
  };

  for (const category of [
    "sports",
    "entertainment",
    "technology",
  ]) {
    const categoryResponse = await handleNews(
      new Request(
        `https://worker.example/v1/news?category=${category}`
      )
    );

    const categoryBody = await categoryResponse.json();

    assert.equal(categoryResponse.status, 200);
    assert.equal(categoryBody.ok, true);
    assert.equal(categoryBody.category, category);
    assert.ok(categoryBody.items.length >= 1);
  }

  assert.ok(
    categoryRequests.some((url) =>
      decodeURIComponent(url).includes("رياضة")
    )
  );

  assert.ok(
    categoryRequests.some((url) =>
      decodeURIComponent(url).includes("السينما")
    )
  );

  assert.ok(
    categoryRequests.some((url) =>
      decodeURIComponent(url).includes("الذكاء الاصطناعي")
    )
  );

  const invalidCategory = await handleNews(
    new Request(
      "https://worker.example/v1/news?category=not-a-category"
    )
  );

  assert.equal(invalidCategory.status, 400);

  assert.equal(
    (await invalidCategory.json()).error,
    "UNSUPPORTED_NEWS_CATEGORY"
  );

  let directArabicSourceCalled = false;

  globalThis.fetch = async (url) => {
    const address = String(url);

    if (
      address.includes("news.google.com") ||
      address.includes("bing.com")
    ) {
      return new Response(
        "search provider unavailable",
        { status: 503 }
      );
    }

    if (
      address.includes(
        "feeds.bbci.co.uk/arabic/rss.xml"
      )
    ) {
      directArabicSourceCalled = true;

      return new Response(rss, {
        status: 200,
        headers: {
          "Content-Type": "application/rss+xml",
        },
      });
    }

    return new Response("feed unavailable", {
      status: 503,
    });
  };

  const resilient = await handleNews();
  const resilientBody = await resilient.json();

  assert.equal(resilient.status, 200);
  assert.equal(resilientBody.ok, true);
  assert.ok(directArabicSourceCalled);

  assert.ok(
    resilientBody.items.some(
      (item) => item.source === "BBC News عربي"
    )
  );

  assert.ok(
    resilientBody.items.every(
      (item) => parsePublishedDate(item.pubDate) != null
    )
  );

  console.log("news provider smoke test: PASS");
} finally {
  globalThis.fetch = originalFetch;
}

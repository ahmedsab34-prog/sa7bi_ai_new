import {
  json,
  firstMatch,
  stripHtml,
  extractNewsImage,
} from "../utils.js";

const BACKEND_VERSION = "6.4.2";
const MAX_ITEMS = 40;
const MAX_NEWS_AGE_DAYS = 7;
const FALLBACK_NEWS_AGE_DAYS = 30;
const MIN_RECENT_ITEMS_BEFORE_FALLBACK = 10;
const MAX_FUTURE_SKEW_MS = 24 * 60 * 60 * 1000;
const RSS_TIMEOUT_MS = 8000;
const USER_AGENT = "Sa7bi-AI-News/6.4.2";
const DAY_MS = 24 * 60 * 60 * 1000;

function decodeXml(value) {
  return String(value || "")
    .replace(/<!\[CDATA\[([\s\S]*?)\]\]>/gi, "$1")
    .replace(/&amp;/gi, "&")
    .replace(/&quot;/gi, '"')
    .replace(/&#39;/gi, "'")
    .replace(/&apos;/gi, "'")
    .replace(/&lt;/gi, "<")
    .replace(/&gt;/gi, ">")
    .replace(/&#(\d+);/g, (_, value) => {
      const point = Number(value);
      return Number.isFinite(point) && point >= 0 && point <= 0x10ffff
        ? String.fromCodePoint(point)
        : "";
    })
    .replace(/&#x([0-9a-f]+);/gi, (_, value) => {
      const point = Number.parseInt(value, 16);
      return Number.isFinite(point) && point >= 0 && point <= 0x10ffff
        ? String.fromCodePoint(point)
        : "";
    });
}

function cleanUrl(value) {
  const raw = decodeXml(value).trim();
  if (!raw) return "";

  try {
    const uri = new URL(raw);
    if ((uri.protocol !== "https:" && uri.protocol !== "http:") || uri.username || uri.password) {
      return "";
    }

    uri.hash = "";
    for (const key of [...uri.searchParams.keys()]) {
      const lower = key.toLowerCase();
      if (
        lower.startsWith("utm_") ||
        ["fbclid", "gclid", "dclid", "mc_cid", "mc_eid", "igshid", "ref", "ref_src", "source", "si"].includes(lower)
      ) {
        uri.searchParams.delete(key);
      }
    }

    if (uri.pathname.length > 1) {
      uri.pathname = uri.pathname.replace(/\/+$/, "");
    }

    return uri.toString();
  } catch (_) {
    return "";
  }
}

export function parsePublishedDate(value) {
  const raw = String(value || "").trim();
  if (!raw) return null;

  if (/^\d{10,13}$/.test(raw)) {
    const numeric = Number(raw);
    const timestamp = raw.length === 10 ? numeric * 1000 : numeric;
    return Number.isFinite(timestamp) ? timestamp : null;
  }

  const timestamp = Date.parse(raw);
  return Number.isFinite(timestamp) ? timestamp : null;
}

function normalizeTitle(value) {
  return String(value || "")
    .toLowerCase()
    .replace(/[\u064B-\u065F\u0670\u0640]/g, "")
    .replace(/[أإآٱ]/g, "ا")
    .replace(/ى/g, "ي")
    .replace(/ة/g, "ه")
    .replace(/[^\u0600-\u06FFa-z0-9\s]/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

function extractBlockLink(block) {
  const textLink = firstMatch(block, [
    /<link\b[^>]*>([\s\S]*?)<\/link>/i,
    /<guid\b[^>]*>([\s\S]*?)<\/guid>/i,
  ]);
  if (textLink) return textLink;

  // Atom feeds often place the target URL in a link href attribute.
  const href = String(block || "").match(/<link\b[^>]*\bhref=["']([^"']+)["'][^>]*\/?\s*>/i);
  return href?.[1] ? decodeXml(href[1]) : "";
}

export function parseRssItems(xml, fallbackSource = "News") {
  // Accept classic RSS <item> and Atom <entry> blocks.
  const blocks = String(xml || "").match(/<(item|entry)\b[\s\S]*?<\/\1>/gi) || [];
  const items = [];

  for (const block of blocks) {
    const title = stripHtml(firstMatch(block, [
      /<title\b[^>]*>([\s\S]*?)<\/title>/i,
    ]));
    const link = cleanUrl(extractBlockLink(block));
    const pubDate = decodeXml(firstMatch(block, [
      /<pubDate\b[^>]*>([\s\S]*?)<\/pubDate>/i,
      /<dc:date\b[^>]*>([\s\S]*?)<\/dc:date>/i,
      /<published\b[^>]*>([\s\S]*?)<\/published>/i,
      /<updated\b[^>]*>([\s\S]*?)<\/updated>/i,
      /<date\b[^>]*>([\s\S]*?)<\/date>/i,
    ])).trim();
    const description = firstMatch(block, [
      /<description\b[^>]*>([\s\S]*?)<\/description>/i,
      /<summary\b[^>]*>([\s\S]*?)<\/summary>/i,
      /<content:encoded\b[^>]*>([\s\S]*?)<\/content:encoded>/i,
      /<content\b[^>]*>([\s\S]*?)<\/content>/i,
    ]);
    const source = stripHtml(firstMatch(block, [
      /<(?:news:)?source\b[^>]*>([\s\S]*?)<\/(?:news:)?source>/i,
    ])) || fallbackSource;
    const image = extractNewsImage(block) || "";

    if (!title || !link) continue;

    items.push({
      id: link,
      title: title.trim(),
      link,
      pubDate,
      description: stripHtml(decodeXml(description || "")),
      image,
      imageUrl: image,
      source: String(source).trim() || fallbackSource,
    });
  }

  return items;
}

async function fetchRssFeed(url) {
  const response = await fetch(url, {
    method: "GET",
    headers: {
      "User-Agent": USER_AGENT,
      Accept: "application/rss+xml, application/atom+xml, application/xml, text/xml, */*",
      "Cache-Control": "no-cache, no-store, max-age=0",
      Pragma: "no-cache",
    },
    redirect: "follow",
    signal: AbortSignal.timeout(RSS_TIMEOUT_MS),
    // Do not reuse an edge-cached copy of an RSS feed on refresh.
    cf: { cacheTtl: 0 },
  });

  if (!response.ok) {
    throw new Error(`RSS_HTTP_${response.status}`);
  }

  const body = await response.text();
  if (!body.trim()) throw new Error("RSS_EMPTY_BODY");
  return body;
}

function sourceHost(url) {
  try {
    return new URL(url).hostname;
  } catch (_) {
    return "unknown";
  }
}

async function fetchFeedGroup(feeds, fallbackSource) {
  const results = await Promise.allSettled(feeds.map(async (feed) => {
    const url = typeof feed === "string" ? feed : feed.url;
    const source = typeof feed === "string" ? fallbackSource : (feed.source || fallbackSource);
    const xml = await fetchRssFeed(url);
    const items = parseRssItems(xml, source);
    return { url, source, items };
  }));

  const items = [];
  const sources = [];

  for (let index = 0; index < results.length; index++) {
    const result = results[index];
    const feed = feeds[index];
    const url = typeof feed === "string" ? feed : feed.url;
    const source = typeof feed === "string" ? fallbackSource : (feed.source || fallbackSource);

    if (result.status === "fulfilled") {
      items.push(...result.value.items);
      sources.push({
        source: result.value.source,
        host: sourceHost(result.value.url),
        ok: result.value.items.length > 0,
        itemCount: result.value.items.length,
        error: result.value.items.length > 0 ? null : "RSS_NO_ITEMS",
      });
    } else {
      const reason = result.reason;
      sources.push({
        source,
        host: sourceHost(url),
        ok: false,
        itemCount: 0,
        error: reason?.message || "RSS_FETCH_FAILED",
      });
    }
  }

  return { items, sources };
}

const ARABIC_FALLBACK_FEEDS = Object.freeze([
  { url: "https://feeds.bbci.co.uk/arabic/rss.xml", source: "BBC News عربي" },
  { url: "https://www.youm7.com/rss/SectionRss?SectionID=97", source: "اليوم السابع" },
]);

const CATEGORY_QUERIES = Object.freeze({
  sports: [
    "رياضة كرة القدم مباريات الدوري المصري",
    "أخبار الرياضة والبطولات والنتائج",
  ],
  entertainment: [
    "أخبار الفن السينما المسلسلات الموسيقى مصر",
    "ترفيه ثقافة مهرجانات أفلام",
  ],
  technology: [
    "تكنولوجيا الذكاء الاصطناعي الابتكار مصر",
    "أخبار التقنية الأجهزة والبرمجيات",
  ],
});

const CATEGORY_LABELS = Object.freeze({
  sports: "الرياضة والمباريات",
  entertainment: "الترفيه والمنوعات",
  technology: "التكنولوجيا والابتكار",
});

function categoryFeedUrls(category, provider) {
  const queries = CATEGORY_QUERIES[category] || [];
  return queries.map((query) => ({
    url: provider === "google"
      ? `https://news.google.com/rss/search?q=${encodeURIComponent(query)}&hl=ar&gl=EG&ceid=EG:ar`
      : `https://www.bing.com/news/search?q=${encodeURIComponent(query)}&format=rss&setlang=ar`,
    source: CATEGORY_LABELS[category],
  }));
}

function googleFeeds(category = null) {
  if (category && Object.prototype.hasOwnProperty.call(CATEGORY_QUERIES, category)) {
    return categoryFeedUrls(category, "google");
  }
  return [
    "https://news.google.com/rss?hl=ar&gl=EG&ceid=EG:ar",
    "https://news.google.com/rss/search?q=%D9%85%D8%B5%D8%B1&hl=ar&gl=EG&ceid=EG:ar",
    "https://news.google.com/rss/search?q=%D8%AA%D9%83%D9%86%D9%88%D9%84%D9%88%D8%AC%D9%8A%D8%A7&hl=ar&gl=EG&ceid=EG:ar",
  ];
}

function bingFeeds(category = null) {
  if (category && Object.prototype.hasOwnProperty.call(CATEGORY_QUERIES, category)) {
    return categoryFeedUrls(category, "bing");
  }
  return [
    "https://www.bing.com/news/search?q=Egypt&format=rss&setlang=ar",
    "https://www.bing.com/news/search?q=Egypt%20technology&format=rss&setlang=ar",
    "https://www.bing.com/news/search?q=Egypt%20AI&format=rss&setlang=ar",
  ];
}

export async function fetchGoogleNews(category = null) {
  return (await fetchFeedGroup(googleFeeds(category), category ? CATEGORY_LABELS[category] : "Google News")).items;
}

export async function fetchBingNews(category = null) {
  return (await fetchFeedGroup(bingFeeds(category), category ? CATEGORY_LABELS[category] : "Bing News")).items;
}

export async function fetchArabicFallbackNews() {
  const result = await fetchFeedGroup(ARABIC_FALLBACK_FEEDS, "الأخبار العربية");
  if (result.sources.every((source) => !source.ok)) {
    throw new Error("ARABIC_RSS_SOURCES_UNAVAILABLE");
  }
  return result.items;
}

export function filterAndNormalizeItems(input, {
  now = Date.now(),
  maxAgeDays = MAX_NEWS_AGE_DAYS,
} = {}) {
  const currentTime = Number.isFinite(now) ? now : Date.now();
  const safeAgeDays = Number.isFinite(maxAgeDays) && maxAgeDays > 0
    ? maxAgeDays
    : MAX_NEWS_AGE_DAYS;
  const cutoff = currentTime - safeAgeDays * DAY_MS;
  const futureLimit = currentTime + MAX_FUTURE_SKEW_MS;
  const byLink = new Set();
  const byTitle = new Set();
  const cleaned = [];

  const stats = {
    staleDiscarded: 0,
    futureDiscarded: 0,
    undatedKept: 0,
  };

  for (const item of Array.isArray(input) ? input : []) {
    const title = String(item?.title || "").trim();
    const link = cleanUrl(item?.link);
    const titleKey = normalizeTitle(title);
    if (!title || !link || !titleKey) continue;

    const publishedAt = parsePublishedDate(item?.pubDate);
    if (publishedAt != null && publishedAt < cutoff) {
      stats.staleDiscarded++;
      continue;
    }
    if (publishedAt != null && publishedAt > futureLimit) {
      stats.futureDiscarded++;
      continue;
    }
    if (byLink.has(link) || byTitle.has(titleKey)) continue;

    byLink.add(link);
    byTitle.add(titleKey);
    if (publishedAt == null) stats.undatedKept++;

    cleaned.push({
      ...item,
      id: link,
      title,
      link,
      source: String(item?.source || "الأخبار").trim() || "الأخبار",
      pubDate: String(item?.pubDate || "").trim(),
      description: String(item?.description || "").trim(),
      image: String(item?.image || item?.imageUrl || "").trim(),
      imageUrl: String(item?.imageUrl || item?.image || "").trim(),
      _publishedAt: publishedAt,
    });
  }

  cleaned.sort((a, b) => {
    if (a._publishedAt == null && b._publishedAt != null) return 1;
    if (a._publishedAt != null && b._publishedAt == null) return -1;
    if (a._publishedAt != null && b._publishedAt != null) {
      return b._publishedAt - a._publishedAt;
    }
    return 0;
  });

  const latestTimestamp = cleaned.find((item) => item._publishedAt != null)?._publishedAt ?? null;
  const limited = cleaned.slice(0, MAX_ITEMS).map(({ _publishedAt, ...item }) => item);

  return {
    items: limited,
    stats: {
      ...stats,
      maxAgeDays: safeAgeDays,
      latestPublishedAt: latestTimestamp == null ? null : new Date(latestTimestamp).toISOString(),
    },
  };
}

export function normalizeAndSortItems(input) {
  return filterAndNormalizeItems(input).items;
}

export async function fetchAllNewsWithStats({
  now = Date.now(),
  maxAgeDays = MAX_NEWS_AGE_DAYS,
  category = null,
} = {}) {
  const groupRequests = [
    fetchFeedGroup(googleFeeds(category), category ? CATEGORY_LABELS[category] : "Google News"),
    fetchFeedGroup(bingFeeds(category), category ? CATEGORY_LABELS[category] : "Bing News"),
  ];
  if (!category) groupRequests.push(fetchFeedGroup(ARABIC_FALLBACK_FEEDS, "الأخبار العربية"));

  const settled = await Promise.allSettled(groupRequests);
  const items = [];
  const sourceStatus = [];

  for (const result of settled) {
    if (result.status === "fulfilled") {
      items.push(...result.value.items);
      sourceStatus.push(...result.value.sources);
    } else {
      sourceStatus.push({
        source: "مجموعة مصادر الأخبار",
        host: "unknown",
        ok: false,
        itemCount: 0,
        error: result.reason?.message || "RSS_GROUP_FAILED",
      });
    }
  }

  const recent = filterAndNormalizeItems(items, { now, maxAgeDays });
  let selected = recent;
  let usedOlderFallback = false;

  if (recent.items.length < MIN_RECENT_ITEMS_BEFORE_FALLBACK && FALLBACK_NEWS_AGE_DAYS > maxAgeDays) {
    const fallback = filterAndNormalizeItems(items, {
      now,
      maxAgeDays: FALLBACK_NEWS_AGE_DAYS,
    });
    if (fallback.items.length > recent.items.length) {
      selected = fallback;
      usedOlderFallback = true;
    }
  }

  const cutoff = now - maxAgeDays * DAY_MS;
  const olderFallbackItems = usedOlderFallback
    ? selected.items.filter((item) => {
        const date = parsePublishedDate(item.pubDate);
        return date != null && date < cutoff;
      }).length
    : 0;

  return {
    ...selected,
    rawCount: items.length,
    failedSources: sourceStatus.filter((source) => !source.ok).length,
    sourceStatus,
    usedOlderFallback,
    olderFallbackItems,
    recentWindowDays: maxAgeDays,
    fallbackWindowDays: FALLBACK_NEWS_AGE_DAYS,
  };
}

export async function fetchAllNews(options) {
  return (await fetchAllNewsWithStats(options)).items;
}

export async function handleNews(request = null) {
  const requestUrl = request ? new URL(request.url) : null;
  const requestedCategory = requestUrl?.searchParams.get("category")?.trim().toLowerCase() || null;
  const noStoreHeaders = { "Cache-Control": "no-store, max-age=0" };

  if (requestedCategory && !Object.prototype.hasOwnProperty.call(CATEGORY_QUERIES, requestedCategory)) {
    return json({
      ok: false,
      error: "UNSUPPORTED_NEWS_CATEGORY",
      supportedCategories: Object.keys(CATEGORY_QUERIES),
      items: [],
      count: 0,
      backendVersion: BACKEND_VERSION,
    }, 400, noStoreHeaders);
  }

  try {
    const result = await fetchAllNewsWithStats({ category: requestedCategory });
    const refreshedAt = new Date().toISOString();
    const freshness = {
      ...result.stats,
      rawItemsReceived: result.rawCount,
      failedSources: result.failedSources,
      recentWindowDays: result.recentWindowDays,
      fallbackWindowDays: result.fallbackWindowDays,
      usedOlderFallback: result.usedOlderFallback,
      olderFallbackItems: result.olderFallbackItems,
    };

    if (!result.items.length) {
      const noRecentItems = result.rawCount > 0;
      const everySourceFailed = result.sourceStatus.length > 0 && result.sourceStatus.every((source) => !source.ok);
      const error = noRecentItems
        ? "NO_RECENT_NEWS_AVAILABLE"
        : everySourceFailed
            ? "NEWS_SOURCES_UNAVAILABLE"
            : "NEWS_FEEDS_EMPTY";
      const message = noRecentItems
        ? "المصادر رجّعت أخبارًا أقدم من النطاق المتاح حاليًا؛ لم نعرضها كأنها أخبار جديدة."
        : everySourceFailed
            ? "تعذر الوصول إلى مصادر الأخبار الآن. حاول التحديث بعد قليل."
            : "اتصل التطبيق بالمصادر، لكنها لم تُرجع أخبارًا قابلة للعرض الآن.";

      return json({
        ok: false,
        error,
        message,
        items: [],
        count: 0,
        backendVersion: BACKEND_VERSION,
        category: requestedCategory,
        categoryLabel: requestedCategory ? CATEGORY_LABELS[requestedCategory] : null,
        refreshedAt,
        freshness,
        sourceStatus: result.sourceStatus,
      }, 502, noStoreHeaders);
    }

    return json({
      ok: true,
      items: result.items,
      count: result.items.length,
      backendVersion: BACKEND_VERSION,
      category: requestedCategory,
      categoryLabel: requestedCategory ? CATEGORY_LABELS[requestedCategory] : null,
      refreshedAt,
      freshness,
      sourceStatus: result.sourceStatus,
    }, 200, noStoreHeaders);
  } catch (error) {
    return json({
      ok: false,
      error: error?.message || "NEWS_FAILED",
      message: "تعذر تحميل الأخبار حاليًا.",
      items: [],
      count: 0,
      backendVersion: BACKEND_VERSION,
      refreshedAt: new Date().toISOString(),
    }, 502, noStoreHeaders);
  }
}

export {
  normalizeTitle,
  MAX_NEWS_AGE_DAYS,
  FALLBACK_NEWS_AGE_DAYS,
};

export default { handleNews };

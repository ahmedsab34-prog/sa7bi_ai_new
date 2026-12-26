import 'dart:convert';
import 'dart:io';

import '../config/app_config.dart';
import '../models/ai_service_models.dart';
import 'news_freshness_policy.dart';
import 'sa7bi_network_client.dart';

/// خدمة الأخبار المجانية المستقلة عن مزودي الذكاء الاصطناعي.
///
/// التحديث الإجباري يرسل طلبًا جديدًا بدون الاعتماد على نسخة مخزنة.
/// أخطاء الخادم والشبكة لا تتحول إلى قائمة فارغة بصمت؛ يتم تمريرها
/// للشاشة حتى تعرض سبب المشكلة مع الاحتفاظ بآخر أخبار محفوظة.
///
/// سياسة الحداثة:
/// لا يُسمح بمرور خبر أقدم من سبعة أيام أو بلا تاريخ صالح
/// من هذه الخدمة إلى واجهات التطبيق.
class AiNewsService {
  AiNewsService._();

  static const String newsEndpoint = AppConfig.newsEndpoint;

  static const Set<String> supportedCategories = <String>{
    'sports',
    'entertainment',
    'technology',
  };

  static const Map<String, String> _serverMessages = <String, String>{
    'NEWS_SOURCES_UNAVAILABLE':
        'تعذر الوصول إلى مصادر الأخبار الآن. تأكد من الإنترنت وحاول بعد قليل.',
    'NEWS_FEEDS_EMPTY':
        'مصادر الأخبار متصلة لكنها لم تُرجع أخبارًا قابلة للعرض حاليًا.',
    'NO_RECENT_NEWS_AVAILABLE':
        'لم تصل أخبار ضمن الفترة المتاحة من المصادر الآن. ستظل الأخبار المحفوظة ظاهرة.',
    'UNSUPPORTED_NEWS_CATEGORY': 'تصنيف الأخبار المطلوب غير مدعوم.',
  };

  /// جلب الأخبار من الـ Worker.
  ///
  /// [forceRefresh] يضيف قيمة فريدة إلى الرابط ويطلب عدم استخدام الكاش.
  /// لا ينفذ هذا الطلب أي استدعاء إلى Gemini أو OpenAI أو أي AI مدفوع.
  static Future<List<NewsItem>> getNews({
    bool forceRefresh = false,
    String? category,
    Duration timeout = const Duration(seconds: 25),
  }) async {
    final baseUri = Uri.parse(newsEndpoint);
    final query = Map<String, String>.from(baseUri.queryParameters);
    final normalizedCategory = category?.trim().toLowerCase();

    if (normalizedCategory != null && normalizedCategory.isNotEmpty) {
      if (!supportedCategories.contains(normalizedCategory)) {
        throw const NewsServiceException(
          'تصنيف الأخبار المطلوب غير مدعوم.',
        );
      }

      query['category'] = normalizedCategory;
    }

    if (forceRefresh) {
      query['refresh'] =
          DateTime.now().microsecondsSinceEpoch.toString();
    }

    final uri = baseUri.replace(
      queryParameters: query.isEmpty ? null : query,
    );

    final response = await Sa7biNetworkClient.client
        .get(
          uri,
          headers: const <String, String>{
            'Accept': 'application/json',
            'Cache-Control': 'no-cache, no-store, max-age=0',
            'Pragma': 'no-cache',
          },
        )
        .timeout(timeout);

    Map<String, dynamic>? decoded;

    try {
      final value = jsonDecode(response.body);

      if (value is Map) {
        decoded = Map<String, dynamic>.from(value);
      }
    } on FormatException {
      throw NewsServiceException(
        'خادم الأخبار رجّع ردًا غير مفهوم (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NewsServiceException(
        _readServerMessage(decoded, response.statusCode),
        statusCode: response.statusCode,
        serverCode: decoded?['error']?.toString(),
      );
    }

    if (decoded == null || decoded['items'] is! List) {
      throw NewsServiceException(
        'خادم الأخبار لم يُرجع قائمة أخبار صحيحة (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    if (decoded['ok'] == false) {
      throw NewsServiceException(
        _readServerMessage(decoded, response.statusCode),
        statusCode: response.statusCode,
        serverCode: decoded['error']?.toString(),
      );
    }

    final rawItems = decoded['items'] as List;
    final parsedItems = <NewsItem>[];

    for (final raw in rawItems) {
      if (raw is! Map) continue;

      final title = raw['title']?.toString().trim() ?? '';
      final rawLink =
          (raw['link'] ?? raw['url'])?.toString().trim() ?? '';

      if (title.isEmpty || rawLink.isEmpty) continue;

      final canonicalLink = canonicalizeNewsLink(rawLink);

      if (canonicalLink.isEmpty) continue;

      final source = raw['source']?.toString().trim() ?? '';

      final image = (
        raw['imageUrl'] ??
        raw['image'] ??
        raw['thumbnail'] ??
        ''
      ).toString().trim();

      final publishedAt = (
        raw['pubDate'] ??
        raw['publishedAt'] ??
        raw['published'] ??
        raw['updated'] ??
        raw['date'] ??
        ''
      ).toString().trim();

      // الحماية الأساسية:
      // لا نمرر خبرًا قديمًا أو بلا تاريخ أو بتاريخ مستقبلي.
      if (!NewsFreshnessPolicy.isFresh(publishedAt)) {
        continue;
      }

      parsedItems.add(
        NewsItem(
          title: title,
          source: source.isEmpty ? 'الأخبار' : source,
          link: canonicalLink,
          imageUrl: image,
          description: raw['description']?.toString().trim() ?? '',
          pubDate: publishedAt,
        ),
      );
    }

    final result = normalizeAndSortNews(
      parsedItems,
      maximumItems: AppConfig.maximumNewsItems,
    );

    if (result.isEmpty && rawItems.isNotEmpty) {
      // لا نعرض أخبارًا قديمة لمجرد أن المصدر أعاد بيانات.
      // الشاشة تستطيع إظهار حالة عدم وجود أخبار حديثة.
      return <NewsItem>[];
    }

    return result;
  }

  static String _readServerMessage(
    Map<String, dynamic>? data,
    int statusCode,
  ) {
    final code = data?['error']?.toString().trim() ?? '';
    final mapped = _serverMessages[code];

    if (mapped != null) return mapped;

    final message = data?['message']?.toString().trim() ?? '';

    if (message.isNotEmpty) return message;

    if (statusCode == 429) {
      return 'مصادر الأخبار مشغولة حاليًا. جرّب التحديث بعد قليل.';
    }

    if (statusCode >= 500) {
      return 'خدمة الأخبار غير متاحة مؤقتًا (HTTP $statusCode).';
    }

    return 'تعذر تحميل الأخبار (HTTP $statusCode).';
  }

  /// إزالة التكرار وترتيب أحدث الأخبار أولًا.
  ///
  /// هذه الدالة مستقلة عن سياسة الحداثة حتى تظل صالحة
  /// لاختبارات ترتيب الأخبار والبيانات التجريبية.
  static List<NewsItem> normalizeAndSortNews(
    List<NewsItem> input, {
    int maximumItems = AppConfig.maximumNewsItems,
  }) {
    if (input.isEmpty || maximumItems <= 0) {
      return <NewsItem>[];
    }

    final seenLinks = <String>{};
    final seenTitles = <String>{};
    final ranked = <_RankedNews>[];

    for (var index = 0; index < input.length; index++) {
      final item = input[index];
      final title = item.title.trim();
      final link = canonicalizeNewsLink(item.link);

      if (title.isEmpty || link.isEmpty) continue;

      final titleKey = normalizeNewsTitle(title);

      if (titleKey.isEmpty ||
          seenLinks.contains(link) ||
          seenTitles.contains(titleKey)) {
        continue;
      }

      seenLinks.add(link);
      seenTitles.add(titleKey);

      ranked.add(
        _RankedNews(
          item: NewsItem(
            title: title,
            source: item.source.trim().isEmpty
                ? 'الأخبار'
                : item.source.trim(),
            link: link,
            imageUrl: item.imageUrl.trim(),
            description: item.description.trim(),
            pubDate: item.pubDate.trim(),
          ),
          originalIndex: index,
          publishedAt: parseNewsDate(item.pubDate),
        ),
      );
    }

    ranked.sort((a, b) {
      final dateA = a.publishedAt;
      final dateB = b.publishedAt;

      if (dateA == null && dateB != null) return 1;
      if (dateA != null && dateB == null) return -1;

      if (dateA != null && dateB != null) {
        final newestFirst = dateB.compareTo(dateA);

        if (newestFirst != 0) return newestFirst;
      }

      return a.originalIndex.compareTo(b.originalIndex);
    });

    return ranked
        .take(maximumItems)
        .map((entry) => entry.item)
        .toList(growable: false);
  }

  static String normalizeNewsTitle(String value) {
    var result = value.trim().toLowerCase();

    result = result.replaceAll(
      RegExp(r'[\u064B-\u065F\u0670\u0640]'),
      '',
    );

    result = result
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه');

    result = result.replaceAll(
      RegExp(r'[^\u0600-\u06FFa-zA-Z0-9\s]'),
      ' ',
    );

    return result.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// توحيد الرابط مع الإبقاء على معاملات البحث المهمة وإزالة التتبع.
  static String canonicalizeNewsLink(String value) {
    final raw = value.trim();

    if (raw.isEmpty) return '';

    final uri = Uri.tryParse(raw);

    if (uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.trim().isEmpty ||
        uri.userInfo.isNotEmpty) {
      return '';
    }

    const trackingParameters = <String>{
      'fbclid',
      'gclid',
      'dclid',
      'mc_cid',
      'mc_eid',
      'igshid',
      'ref',
      'ref_src',
      'source',
      'si',
    };

    final keptParameters = <String, List<String>>{};

    for (final entry in uri.queryParametersAll.entries) {
      final lowerKey = entry.key.toLowerCase();

      if (lowerKey.startsWith('utm_') ||
          trackingParameters.contains(lowerKey)) {
        continue;
      }

      keptParameters[entry.key] = List<String>.from(entry.value);
    }

    final originalPath = uri.path;

    final cleanedPath = originalPath.length > 1
        ? originalPath.replaceFirst(RegExp(r'/+$'), '')
        : originalPath;

    final normalizedUri = Uri(
      scheme: uri.scheme,
      userInfo: uri.userInfo,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: cleanedPath,
      queryParameters:
          keptParameters.isEmpty ? null : keptParameters,
    );

    return normalizedUri.toString();
  }

  /// قراءة تاريخ ISO أو تاريخ RSS الشائع.
  static DateTime? parseNewsDate(String value) {
    final clean = value.trim();

    if (clean.isEmpty) return null;

    final isoDate = DateTime.tryParse(clean);

    if (isoDate != null) return isoDate.toUtc();

    try {
      return HttpDate.parse(clean).toUtc();
    } catch (_) {
      return null;
    }
  }
}

class NewsServiceException implements Exception {
  final String message;
  final int? statusCode;
  final String? serverCode;

  const NewsServiceException(
    this.message, {
    this.statusCode,
    this.serverCode,
  });

  @override
  String toString() => 'NewsServiceException: $message';
}

class _RankedNews {
  final NewsItem item;
  final int originalIndex;
  final DateTime? publishedAt;

  const _RankedNews({
    required this.item,
    required this.originalIndex,
    required this.publishedAt,
  });
}

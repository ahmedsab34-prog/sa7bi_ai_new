import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../config/service_keys.dart';
import '../models/ai_service_models.dart';
import 'ai_news_service.dart';
import 'sa7bi_network_client.dart';

class ServiceContentItem {
  final String id;
  final String title;
  final String description;
  final String source;
  final String sourceUrl;
  final String publishedAt;
  final String fetchedAt;
  final String category;

  const ServiceContentItem({
    required this.id,
    required this.title,
    this.description = '',
    required this.source,
    this.sourceUrl = '',
    this.publishedAt = '',
    required this.fetchedAt,
    this.category = '',
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'source': source,
      'sourceUrl': sourceUrl,
      'publishedAt': publishedAt,
      'fetchedAt': fetchedAt,
      'category': category,
    };
  }

  factory ServiceContentItem.fromJson(
    Map<String, dynamic> json,
  ) {
    return ServiceContentItem(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      source: json['source']?.toString() ?? '',
      sourceUrl: json['sourceUrl']?.toString() ?? '',
      publishedAt: json['publishedAt']?.toString() ?? '',
      fetchedAt: json['fetchedAt']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
    );
  }

  DateTime? get publicationDate {
    return ServiceContentService.parseDate(publishedAt);
  }

  DateTime? get fetchDate {
    return DateTime.tryParse(fetchedAt);
  }
}

class ServiceContentService {
  ServiceContentService._();

  static const Duration _requestTimeout =
      Duration(seconds: 35);

  static const String _cachePrefix =
      'sa7bi_service_content_v1_';

  static bool hasLiveSource(String serviceKey) {
    return <String>{
      ServiceKeys.sportsNews,
      ServiceKeys.entertainment,
      ServiceKeys.technology,
      ServiceKeys.worship,
      ServiceKeys.podcasts,
    }.contains(serviceKey);
  }

  static Future<List<ServiceContentItem>> fetch(
    String serviceKey,
  ) async {
    switch (serviceKey) {
      case ServiceKeys.sportsNews:
        return _fetchNews('sports');

      case ServiceKeys.entertainment:
        return _fetchNews('entertainment');

      case ServiceKeys.technology:
        return _fetchNews('technology');

      case ServiceKeys.worship:
        return _fetchWorship();

      case ServiceKeys.podcasts:
        return _fetchPodcasts();

      default:
        return <ServiceContentItem>[];
    }
  }

  static Future<List<ServiceContentItem>> _fetchNews(
    String category,
  ) async {
    final news = await AiNewsService.getNews(
      forceRefresh: true,
      category: category,
    );

    final fetchedAt = DateTime.now().toUtc().toIso8601String();

    return news.map((NewsItem item) {
      return ServiceContentItem(
        id: item.link,
        title: item.title,
        description: item.description,
        source: item.source,
        sourceUrl: item.link,
        publishedAt: item.pubDate,
        fetchedAt: fetchedAt,
        category: category,
      );
    }).toList(growable: false);
  }

  static Future<List<ServiceContentItem>> _fetchWorship() async {
    final result = <ServiceContentItem>[];
    final fetchedAt = DateTime.now().toUtc().toIso8601String();

    // القرآن الكريم: فهرس السور والقراء من MP3Quran.
    try {
      final quran = await _getJson('/v1/audio/quran');

      final suras = quran['suras'];

      if (suras is List) {
        for (final raw in suras.take(12)) {
          if (raw is! Map) continue;

          final name = (
            raw['name'] ??
            raw['title'] ??
            ''
          ).toString().trim();

          if (name.isEmpty) continue;

          final number = raw['id']?.toString() ?? '';

          result.add(
            ServiceContentItem(
              id: 'quran-$number',
              title: 'سورة $name',
              description: number.isEmpty
                  ? 'ضمن فهرس سور القرآن الكريم.'
                  : 'رقم السورة: $number.',
              source: 'MP3Quran',
              sourceUrl: 'https://www.mp3quran.net/',
              fetchedAt: fetchedAt,
              category: 'quran',
            ),
          );
        }
      }

      final reciters = quran['reciters'];

      if (reciters is List) {
        for (final raw in reciters.take(4)) {
          if (raw is! Map) continue;

          final name = raw['name']?.toString().trim() ?? '';

          if (name.isEmpty) continue;

          result.add(
            ServiceContentItem(
              id: 'reciter-${raw['id'] ?? name}',
              title: 'القارئ: $name',
              description:
                  'اسم القارئ ضمن فهرس القراء المتاح من MP3Quran.',
              source: 'MP3Quran',
              sourceUrl: 'https://www.mp3quran.net/',
              fetchedAt: fetchedAt,
              category: 'quran-reciter',
            ),
          );
        }
      }
    } catch (_) {
      // فشل مصدر القرآن لا يمنع تحميل الحديث والتفسير.
    }

    // الحديث: المصدر الأساسي والاحتياطي يدارَان داخل Worker.
    try {
      final hadith = await _getJson(
        '/v1/hadith?limit=12',
      );

      final items = hadith['items'];

      if (items is List) {
        for (final raw in items.take(12)) {
          if (raw is! Map) continue;

          final text = raw['text']?.toString().trim() ?? '';

          if (text.isEmpty) continue;

          final bookName = (
            raw['bookName'] ??
            raw['book'] ??
            'مصدر الحديث'
          ).toString();

          final number = raw['number']?.toString() ?? '';

          final provider = raw['source']?.toString().trim() ?? '';

          result.add(
            ServiceContentItem(
              id: raw['id']?.toString() ??
                  'hadith-${bookName.hashCode}-$number',
              title: number.isEmpty
                  ? bookName
                  : '$bookName - رقم $number',
              description: text,
              source: provider.isEmpty
                  ? 'Hadith API'
                  : provider,
              sourceUrl: 'https://hadith.gading.dev/',
              fetchedAt: fetchedAt,
              category: 'hadith',
            ),
          );
        }
      }
    } catch (_) {
      // نحتفظ بما تم تحميله من بقية المصادر.
    }

    // التفسير: نقرأ معرف الكتاب من المصدر أولًا.
    // لا نفترض أن رقم التفسير ثابت.
    try {
      final booksData = await _getJson(
        '/v1/tafsir/books',
      );

      final books = booksData['items'];

      if (books is List && books.isNotEmpty) {
        final firstBook = books.first;

        if (firstBook is Map) {
          final tafsirId = firstBook['id']?.toString() ?? '';
          final tafsirName =
              firstBook['name']?.toString() ?? 'التفسير';

          if (tafsirId.isNotEmpty) {
            final tafsirData = await _getJson(
              '/v1/tafsir?tafsir=${Uri.encodeQueryComponent(tafsirId)}&sura=1',
            );

            final tafsirItems = tafsirData['items'];

            if (tafsirItems is List) {
              for (final raw in tafsirItems.take(5)) {
                if (raw is! Map) continue;

                final suraName =
                    raw['suraName']?.toString().trim() ?? '';

                final audioUrl =
                    raw['audioUrl']?.toString().trim() ?? '';

                if (suraName.isEmpty) continue;

                result.add(
                  ServiceContentItem(
                    id: 'tafsir-$tafsirId-${raw['sura'] ?? ''}',
                    title: 'تفسير صوتي: $suraName',
                    description:
                        'التفسير المتاح: $tafsirName. '
                        'هذا رابط صوتي من المصدر، وليس نص تفسير مكتوب.',
                    source: 'MP3Quran',
                    sourceUrl: audioUrl.isNotEmpty
                        ? audioUrl
                        : 'https://www.mp3quran.net/',
                    fetchedAt: fetchedAt,
                    category: 'tafsir-audio',
                  ),
                );
              }
            }
          }
        }
      }
    } catch (_) {
      // لا نعرض بيانات تفسير غير مؤكدة إذا فشل المصدر.
    }

    return result;
  }

  static Future<List<ServiceContentItem>> _fetchPodcasts() async {
    final result = <ServiceContentItem>[];

    final searchData = await _getJson(
      '/v1/podcasts/search?q=${Uri.encodeQueryComponent('Arabic podcast')}&limit=10',
    );

    final podcasts = searchData['items'];

    if (podcasts is! List || podcasts.isEmpty) {
      return result;
    }

    // نختار أول برنامج له RSS صالح.
    // لا نعرض البرنامج البديل على أنه حلقة جديدة.
    Map? selectedPodcast;

    for (final raw in podcasts) {
      if (raw is! Map) continue;

      final feedUrl = raw['feedUrl']?.toString().trim() ?? '';

      if (_isHttpUrl(feedUrl)) {
        selectedPodcast = raw;
        break;
      }
    }

    if (selectedPodcast == null) {
      return result;
    }

    final feedUrl = selectedPodcast['feedUrl'].toString();

    final episodesQuery = Uri(
      queryParameters: {
        'feedUrl': feedUrl,
        'limit': '30',
      },
    ).query;

    final episodesData = await _getJson(
      '/v1/podcasts/episodes?$episodesQuery',
    );

    final episodes = episodesData['items'];

    if (episodes is! List) {
      return result;
    }

    final now = DateTime.now().toUtc();
    final cutoff = now.subtract(const Duration(days: 365));

    final podcastTitle = (
      selectedPodcast['title'] ??
      selectedPodcast['collectionName'] ??
      'بودكاست'
    ).toString();

    for (final raw in episodes) {
      if (raw is! Map) continue;

      final title = raw['title']?.toString().trim() ?? '';
      final audioUrl = raw['audioUrl']?.toString().trim() ?? '';
      final publishedAt = (
        raw['publishedAt'] ??
        raw['pubDate'] ??
        ''
      ).toString().trim();

      final date = parseDate(publishedAt);

      // لا نعرض حلقة بلا تاريخ أو بتاريخ غير قابل للتحقق.
      if (title.isEmpty ||
          !_isHttpUrl(audioUrl) ||
          date == null) {
        continue;
      }

      final normalizedDate = date.toUtc();

      if (normalizedDate.isAfter(now) ||
          normalizedDate.isBefore(cutoff)) {
        continue;
      }

      result.add(
        ServiceContentItem(
          id: raw['id']?.toString() ?? audioUrl,
          title: title,
          description:
              'من برنامج $podcastTitle'
              '${raw['description'] == null ? '' : '\n${raw['description']}'}',
          source: 'RSS - $podcastTitle',
          sourceUrl: audioUrl,
          publishedAt: publishedAt,
          fetchedAt: now.toIso8601String(),
          category: 'podcast-episode',
        ),
      );
    }

    result.sort((a, b) {
      final dateA = a.publicationDate;
      final dateB = b.publicationDate;

      if (dateA == null && dateB == null) return 0;
      if (dateA == null) return 1;
      if (dateB == null) return -1;

      return dateB.compareTo(dateA);
    });

    return result;
  }

  static Future<Map<String, dynamic>> _getJson(
    String path,
  ) async {
    final uri = Uri.parse(
      '${AppConfig.backendBaseUrl}$path',
    );

    final response = await Sa7biNetworkClient.client
        .get(
          uri,
          headers: const {
            'Accept': 'application/json',
            'Cache-Control': 'no-cache',
            'Pragma': 'no-cache',
          },
        )
        .timeout(_requestTimeout);

    dynamic decoded;

    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw const FormatException(
        'استجابة الخادم ليست JSON صالحًا.',
      );
    }

    if (decoded is! Map) {
      throw const FormatException(
        'استجابة الخادم ليست كائن JSON.',
      );
    }

    final data = Map<String, dynamic>.from(decoded);

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        data['ok'] == false) {
      final message = (
        data['message'] ??
        data['error'] ??
        'تعذر تحميل المحتوى.'
      ).toString();

      throw Exception(message);
    }

    return data;
  }

  static Future<List<ServiceContentItem>> loadCached(
    String serviceKey,
  ) async {
    try {
      final preferences = await SharedPreferences.getInstance();

      final raw = preferences.getString(
        '$_cachePrefix$serviceKey',
      );

      if (raw == null || raw.isEmpty) {
        return <ServiceContentItem>[];
      }

      final decoded = jsonDecode(raw);

      if (decoded is! List) {
        return <ServiceContentItem>[];
      }

      return decoded
          .whereType<Map>()
          .map(
            (item) => ServiceContentItem.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .where((item) => item.title.trim().isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return <ServiceContentItem>[];
    }
  }

  static Future<void> saveCached(
    String serviceKey,
    List<ServiceContentItem> items,
  ) async {
    if (items.isEmpty) return;

    try {
      final preferences = await SharedPreferences.getInstance();

      final encoded = jsonEncode(
        items.map((item) => item.toJson()).toList(),
      );

      await preferences.setString(
        '$_cachePrefix$serviceKey',
        encoded,
      );
    } catch (_) {
      // تعطل التخزين المحلي لا يمنع عرض المحتوى الحالي.
    }
  }

  static DateTime? parseDate(String value) {
    final clean = value.trim();

    if (clean.isEmpty) return null;

    final iso = DateTime.tryParse(clean);

    if (iso != null) return iso;

    try {
      return HttpDate.parse(clean);
    } catch (_) {
      return null;
    }
  }

  static bool _isHttpUrl(String value) {
    final uri = Uri.tryParse(value.trim());

    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }
}

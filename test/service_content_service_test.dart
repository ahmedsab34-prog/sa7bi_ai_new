
import 'package:flutter_test/flutter_test.dart';
import 'package:sa7bi_ai/config/service_keys.dart';
import 'package:sa7bi_ai/services/service_content_service.dart';

void main() {
  group('ServiceContentService', () {
    final now = DateTime.utc(2026, 12, 26, 12);

    ServiceContentItem item({
      String title = 'عنوان اختبار',
      String publishedAt = '2026-12-25T12:00:00Z',
      String category = 'technology',
    }) {
      return ServiceContentItem(
        id: 'test-id',
        title: title,
        description: 'تفاصيل الاختبار',
        source: 'مصدر الاختبار',
        sourceUrl: 'https://example.com/story',
        publishedAt: publishedAt,
        fetchedAt: now.toIso8601String(),
        category: category,
      );
    }

    test('recognizes only categories with connected live sources', () {
      expect(
        ServiceContentService.hasLiveSource('sports_news'),
        isTrue,
      );

      expect(
        ServiceContentService.hasLiveSource('entertainment'),
        isTrue,
      );

      expect(
        ServiceContentService.hasLiveSource('technology'),
        isTrue,
      );

      expect(
        ServiceContentService.hasLiveSource('worship'),
        isTrue,
      );

      expect(
        ServiceContentService.hasLiveSource('podcasts'),
        isTrue,
      );

      expect(
        ServiceContentService.hasLiveSource('kitchen'),
        isFalse,
      );

      expect(
        ServiceContentService.hasLiveSource('merchant'),
        isFalse,
      );
    });

    test('parses ISO publication dates', () {
      final date = ServiceContentService.parseDate(
        '2026-12-23T10:30:00Z',
      );

      expect(date, isNotNull);
      expect(date!.year, 2026);
      expect(date.month, 12);
      expect(date.day, 23);
    });

    test('rejects empty or invalid publication dates', () {
      expect(
        ServiceContentService.parseDate(''),
        isNull,
      );

      expect(
        ServiceContentService.parseDate('not-a-date'),
        isNull,
      );
    });

    test('content item survives cache serialization', () {
      final original = ServiceContentItem(
        id: 'news-1',
        title: 'عنوان اختبار',
        description: 'تفاصيل الاختبار',
        source: 'مصدر الاختبار',
        sourceUrl: 'https://example.com/story',
        publishedAt: '2026-12-23T10:30:00Z',
        fetchedAt: '2026-12-23T10:35:00Z',
        category: 'technology',
      );

      final restored = ServiceContentItem.fromJson(
        original.toJson(),
      );

      expect(restored.id, original.id);
      expect(restored.title, original.title);
      expect(restored.description, original.description);
      expect(restored.source, original.source);
      expect(restored.sourceUrl, original.sourceUrl);
      expect(restored.publishedAt, original.publishedAt);
      expect(restored.fetchedAt, original.fetchedAt);
      expect(restored.category, original.category);
    });

    test('removes news older than seven days from cached items', () {
      final items = [
        item(
          title: 'خبر حديث',
          publishedAt: '2026-12-25T12:00:00Z',
        ),
        item(
          title: 'خبر قديم',
          publishedAt: '2026-12-17T12:00:00Z',
        ),
      ];

      final result = ServiceContentService.filterCachedItems(
        ServiceKeys.technology,
        items,
        now: now,
      );

      expect(result, hasLength(1));
      expect(result.single.title, 'خبر حديث');
    });

    test('removes news without valid dates from cached items', () {
      final items = [
        item(
          title: 'بدون تاريخ',
          publishedAt: '',
        ),
        item(
          title: 'تاريخ غير صالح',
          publishedAt: 'not-a-date',
        ),
      ];

      final result = ServiceContentService.filterCachedItems(
        ServiceKeys.sportsNews,
        items,
        now: now,
      );

      expect(result, isEmpty);
    });

    test('removes future news from cached items', () {
      final items = [
        item(
          title: 'خبر بتاريخ مستقبلي',
          publishedAt: '2026-12-27T12:00:00Z',
        ),
      ];

      final result = ServiceContentService.filterCachedItems(
        ServiceKeys.entertainment,
        items,
        now: now,
      );

      expect(result, isEmpty);
    });

    test('keeps news exactly seven days old', () {
      final items = [
        item(
          title: 'خبر عمره سبعة أيام',
          publishedAt: '2026-12-19T12:00:00Z',
        ),
      ];

      final result = ServiceContentService.filterCachedItems(
        ServiceKeys.technology,
        items,
        now: now,
      );

      expect(result, hasLength(1));
    });

    test('removes podcast episodes older than one year', () {
      final items = [
        item(
          title: 'حلقة حديثة',
          publishedAt: '2026-12-25T12:00:00Z',
          category: 'podcast-episode',
        ),
        item(
          title: 'حلقة قديمة',
          publishedAt: '2025-12-25T11:59:00Z',
          category: 'podcast-episode',
        ),
      ];

      final result = ServiceContentService.filterCachedItems(
        ServiceKeys.podcasts,
        items,
        now: now,
      );

      expect(result, hasLength(1));
      expect(result.single.title, 'حلقة حديثة');
    });

    test('keeps worship content without publication dates', () {
      final items = [
        item(
          title: 'سورة الفاتحة',
          publishedAt: '',
          category: 'quran',
        ),
        item(
          title: 'حديث',
          publishedAt: '',
          category: 'hadith',
        ),
      ];

      final result = ServiceContentService.filterCachedItems(
        ServiceKeys.worship,
        items,
        now: now,
      );

      expect(result, hasLength(2));
    });

    test('removes cached items with empty titles', () {
      final result = ServiceContentService.filterCachedItems(
        ServiceKeys.worship,
        [
          item(
            title: '',
            publishedAt: '',
          ),
        ],
        now: now,
      );

      expect(result, isEmpty);
    });
  });
}

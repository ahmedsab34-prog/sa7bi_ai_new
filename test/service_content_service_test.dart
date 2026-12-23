import 'package:flutter_test/flutter_test.dart';
import 'package:sa7bi_ai/services/service_content_service.dart';

void main() {
  group('ServiceContentService', () {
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
  });
}

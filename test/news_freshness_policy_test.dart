import 'package:flutter_test/flutter_test.dart';
import 'package:sa7bi_ai/services/news_freshness_policy.dart';

void main() {
  group('NewsFreshnessPolicy', () {
    final now = DateTime.utc(2026, 12, 24, 12);

    test('accepts a news item published now', () {
      expect(
        NewsFreshnessPolicy.isFresh(
          now.toIso8601String(),
          now: now,
        ),
        isTrue,
      );
    });

    test('accepts a news item within the seven-day window', () {
      final publishedAt = now.subtract(
        const Duration(days: 3),
      );

      expect(
        NewsFreshnessPolicy.isFresh(
          publishedAt.toIso8601String(),
          now: now,
        ),
        isTrue,
      );
    });

    test('accepts a news item exactly seven days old', () {
      final publishedAt = now.subtract(
        const Duration(days: 7),
      );

      expect(
        NewsFreshnessPolicy.isFresh(
          publishedAt.toIso8601String(),
          now: now,
        ),
        isTrue,
      );
    });

    test('rejects a news item older than seven days', () {
      final publishedAt = now.subtract(
        const Duration(days: 8),
      );

      expect(
        NewsFreshnessPolicy.isFresh(
          publishedAt.toIso8601String(),
          now: now,
        ),
        isFalse,
      );
    });

    test('rejects a missing publication date', () {
      expect(
        NewsFreshnessPolicy.isFresh('', now: now),
        isFalse,
      );
    });

    test('rejects an invalid publication date', () {
      expect(
        NewsFreshnessPolicy.isFresh(
          'not-a-real-date',
          now: now,
        ),
        isFalse,
      );
    });

    test('rejects a future publication date', () {
      final publishedAt = now.add(
        const Duration(hours: 2),
      );

      expect(
        NewsFreshnessPolicy.isFresh(
          publishedAt.toIso8601String(),
          now: now,
        ),
        isFalse,
      );
    });
  });
}

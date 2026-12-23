import 'ai_news_service.dart';

/// سياسة موحدة لصلاحية الأخبار في التطبيق.
/// يجب أن تطابق حدّ السيرفر: آخر 7 أيام فقط.
class NewsFreshnessPolicy {
  NewsFreshnessPolicy._();

  static const Duration maximumAge = Duration(days: 7);

  static bool isFresh(
    String publishedAt, {
    DateTime? now,
  }) {
    final parsed = AiNewsService.parseNewsDate(publishedAt);

    // لا نعرض خبرًا بلا تاريخ نشر صالح.
    if (parsed == null) return false;

    final currentTime = (now ?? DateTime.now()).toUtc();
    final age = currentTime.difference(parsed.toUtc());

    // نرفض التواريخ المستقبلية، ونقبل الأخبار حتى عمر 7 أيام.
    return !age.isNegative && age <= maximumAge;
  }
}

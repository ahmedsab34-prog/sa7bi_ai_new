import 'package:flutter/material.dart';

/// قيم توافقية قديمة فقط، ولا تُستخدم لعرض شخصية داخل التطبيق.
enum Sa7biHeroMood {
  neutral,
  welcome,
  wink,
  power,
  waiting,
  smile,
  thinking,
  surprise,
  calm,
}

/// مكوّن توافق قديم.
///
/// تم إيقاف عرض HERO داخل واجهات التطبيق.
/// صور المؤسس المحفوظة في شاشة الملف التعريفي لا تتأثر بهذا التغيير.
@Deprecated('HERO identity display has been retired from app UI.')
class Sa7biHeroIdentity extends StatelessWidget {
  const Sa7biHeroIdentity({
    super.key,
    this.mood = Sa7biHeroMood.neutral,
    this.compact = false,
    this.animate = false,
    this.showMoodLabel = false,
    this.fit = BoxFit.contain,
  });

  final Sa7biHeroMood mood;
  final bool compact;
  final bool animate;
  final bool showMoodLabel;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}


import 'package:flutter/material.dart';

import '../models/sa7bi_hero_chat_sticker.dart';
import '../models/social_sticker.dart';
import 'social_sticker_kit.dart';

/// واجهة توافقية قديمة؛ تعرض الملصقات التقليدية فقط.
/// نحتفظ باسم الكلاس حتى لا تنكسر الشاشات التي تستدعيه.
class Sa7biHeroStickerPicker {
  Sa7biHeroStickerPicker._();

  static Future<String?> show(BuildContext context) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF101827),
      barrierColor: Colors.black54,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (_) => const _TraditionalStickersSheet(),
    );
  }
}

class _TraditionalStickersSheet extends StatelessWidget {
  const _TraditionalStickersSheet();

  Future<void> _openTraditionalPicker(
    BuildContext context,
  ) async {
    final sticker = await Sa7biStickerPicker.show(context);

    if (!context.mounted || sticker == null) return;

    Navigator.of(context).pop(
      sticker.toMessageText(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.76,
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white30,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'مكتبة الملصقات',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'اختار ملصقًا للتعبير عن رسالتك',
            style: TextStyle(
              color: Colors.white60,
              fontSize: 12,
            ),
          ),
          const Spacer(),
          const Icon(
            Icons.emoji_emotions_rounded,
            color: Color(0xFFFFD166),
            size: 58,
          ),
          const SizedBox(height: 14),
          Text(
            '${Sa7biStickerCatalog.all.length} ملصق متاح',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => _openTraditionalPicker(context),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB58B43),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                horizontal: 22,
                vertical: 13,
              ),
            ),
            icon: const Icon(Icons.collections_rounded),
            label: const Text('فتح مكتبة الملصقات'),
          ),
          const Spacer(),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

/// عارض متوافق مع الرسائل القديمة والملصقات التقليدية والنص العادي.
/// رموز HERO القديمة لا تعرض أي صورة أو شخصية.
class Sa7biHeroChatStickerMessageView extends StatelessWidget {
  const Sa7biHeroChatStickerMessageView({
    super.key,
    required this.messageText,
  });

  final String messageText;

  static const String _legacyHeroPrefix =
      'SA7BI_HERO_STICKER_V1:';

  @override
  Widget build(BuildContext context) {
    if (messageText.startsWith(_legacyHeroPrefix)) {
      return const _UnavailableLegacySticker();
    }

    final socialSticker = Sa7biSticker.tryParse(messageText);

    if (socialSticker != null) {
      return Sa7biStickerMessageView(
        sticker: socialSticker,
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Text(
        messageText,
        textAlign: TextAlign.start,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          height: 1.45,
        ),
      ),
    );
  }
}

class _UnavailableLegacySticker extends StatelessWidget {
  const _UnavailableLegacySticker();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 9,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF263247),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white12,
        ),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.sticky_note_2_outlined,
            color: Colors.white54,
            size: 19,
          ),
          SizedBox(width: 7),
          Text(
            'ملصق سابق غير متاح',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

}import 'package:flutter/material.dart';

import '../models/sa7bi_hero_chat_sticker.dart';
import '../models/social_sticker.dart';
import 'social_sticker_kit.dart';

/// اختيار ملصقات HERO والملصقات التقليدية.
/// لا تظهر صورة المؤسس ضمن الملصقات الجديدة.
class Sa7biHeroStickerPicker {
  Sa7biHeroStickerPicker._();

  /// ترجع نص الرسالة المشفر الجاهز للإرسال والحفظ.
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
      builder: (_) => const _Sa7biHeroStickerPickerSheet(),
    );
  }
}

class _Sa7biHeroStickerPickerSheet extends StatelessWidget {
  const _Sa7biHeroStickerPickerSheet();

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: SizedBox(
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
            const SizedBox(height: 16),
            const Text(
              'ملصقات صاحبي AI',
              style: TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 14),
            const TabBar(
              indicatorColor: Color(0xFFFFD166),
              labelColor: Color(0xFFFFD166),
              unselectedLabelColor: Colors.white60,
              tabs: [
                Tab(text: 'Sa7bi HERO'),
                Tab(text: 'الملصقات'),
              ],
            ),
            const Expanded(
              child: TabBarView(
                children: [
                  _HeroStickersTab(),
                  _TraditionalStickersTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// يعرض GIFs الخاصة بشخصية HERO فقط.
/// لا يعرض صورة المؤسس ولا يحوّل GIF إلى مجسم GLB.
class _HeroStickersTab extends StatelessWidget {
  const _HeroStickersTab();

  @override
  Widget build(BuildContext context) {
    final stickers =
        Sa7biHeroChatStickerCatalog.animatedGifs;

    if (stickers.isEmpty) {
      return const Center(
        child: Text(
          'لا توجد ملصقات HERO متاحة حالياً',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(14),
      gridDelegate:
          const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 11,
        mainAxisSpacing: 11,
        childAspectRatio: 0.82,
      ),
      itemCount: stickers.length,
      itemBuilder: (context, index) {
        final sticker = stickers[index];

        return _HeroStickerTile(
          sticker: sticker,
          onTap: () {
            Navigator.of(context).pop(
              sticker.toMessageText(),
            );
          },
        );
      },
    );
  }
}

class _HeroStickerTile extends StatelessWidget {
  const _HeroStickerTile({
    required this.sticker,
    required this.onTap,
  });

  final Sa7biHeroChatSticker sticker;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF1B2940),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Column(
            children: [
              Expanded(
                child: Image.asset(
                  sticker.assetPath,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) {
                    return const Icon(
                      Icons.smart_toy_outlined,
                      color: Colors.white54,
                      size: 34,
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
              Text(
                sticker.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// يعرض الملصقات التقليدية من الكتالوج الأصلي.
/// يحافظ على صيغة الرسالة المتوافقة مع النظام الحالي.
class _TraditionalStickersTab extends StatelessWidget {
  const _TraditionalStickersTab();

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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.emoji_emotions_rounded,
              color: Color(0xFFFFD166),
              size: 54,
            ),
            const SizedBox(height: 14),
            const Text(
              'مكتبة الملصقات',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              '${Sa7biStickerCatalog.all.length} ملصق متاح',
              style: const TextStyle(
                color: Colors.white60,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () => _openTraditionalPicker(context),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB58B43),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 12,
                ),
              ),
              icon: const Icon(Icons.collections_rounded),
              label: const Text('فتح مكتبة الملصقات'),
            ),
          ],
        ),
      ),
    );
  }
}

/// عنصر عرض موحد لرسائل ملصقات HERO والملصقات التقليدية.
/// يستقبل نص الرسالة المشفر وليس مسار ملف الصورة.
class Sa7biHeroChatStickerMessageView
    extends StatelessWidget {
  const Sa7biHeroChatStickerMessageView({
    super.key,
    required this.messageText,
  });

  final String messageText;

  @override
  Widget build(BuildContext context) {
    final heroSticker =
        Sa7biHeroChatSticker.tryParse(messageText);

    if (heroSticker != null) {
      return _HeroStickerMessage(sticker: heroSticker);
    }

    final socialSticker = Sa7biSticker.tryParse(messageText);

    if (socialSticker != null) {
      return Sa7biStickerMessageView(
        sticker: socialSticker,
      );
    }

    return const Text(
      'تعذر عرض هذا الملصق.',
      style: TextStyle(
        color: Colors.white70,
        fontSize: 12,
      ),
    );
  }
}

class _HeroStickerMessage extends StatelessWidget {
  const _HeroStickerMessage({
    required this.sticker,
  });

  final Sa7biHeroChatSticker sticker;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 176,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: Container(
                color: const Color(0xFF111C32),
                padding: const EdgeInsets.all(5),
                child: Image.asset(
                  sticker.assetPath,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) {
                    return const Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                        size: 34,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            sticker.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          const Text(
            'Sa7bi HERO',
            textDirection: TextDirection.ltr,
            style: TextStyle(
              color: Color(0xFFFFD76A),
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

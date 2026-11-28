import 'package:flutter/material.dart';

import '../models/sa7bi_hero_chat_sticker.dart';
import '../models/social_sticker.dart';
import 'social_sticker_kit.dart';

/// نافذة اختيار ملصقات HERO والملصقات التقليدية فقط.
/// صورة المؤسس ليست ملصقًا ولا تظهر ضمن خيارات الإرسال.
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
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
        height: MediaQuery.of(context).size.height * 0.72,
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
                fontWeight: FontWeight.bold,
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

class _HeroStickersTab extends StatelessWidget {
  const _HeroStickersTab();

  @override
  Widget build(BuildContext context) {
    final stickers = Sa7biHeroChatSticker.values;

    if (stickers.isEmpty) {
      return const Center(
        child: Text(
          'لا توجد ملصقات HERO متاحة حالياً',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.82,
      ),
      itemCount: stickers.length,
      itemBuilder: (context, index) {
        final sticker = stickers[index];

        return _StickerTile(
          title: sticker.label,
          imagePath: sticker.assetPath,
          onTap: () => Navigator.of(context).pop(sticker.assetPath),
        );
      },
    );
  }
}

class _TraditionalStickersTab extends StatelessWidget {
  const _TraditionalStickersTab();

  @override
  Widget build(BuildContext context) {
    return SocialStickerKit(
      onStickerSelected: (sticker) {
        Navigator.of(context).pop(sticker.assetPath);
      },
    );
  }
}

class _StickerTile extends StatelessWidget {
  const _StickerTile({
    required this.title,
    required this.imagePath,
    required this.onTap,
  });

  final String title;
  final String imagePath;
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
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              Expanded(
                child: Image.asset(
                  imagePath,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) {
                    return const Icon(
                      Icons.image_not_supported_outlined,
                      color: Colors.white38,
                      size: 34,
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

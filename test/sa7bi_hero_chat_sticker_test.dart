
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sa7bi_ai/models/sa7bi_hero_chat_sticker.dart';
import 'package:sa7bi_ai/models/social_sticker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Sa7bi HERO sticker catalog', () {
    test('catalog IDs are unique and message tokens round-trip', () {
      final seenIds = <String>{};

      for (final sticker in Sa7biHeroChatStickerCatalog.all) {
        expect(seenIds.add(sticker.id), isTrue);

        final restored = Sa7biHeroChatSticker.tryParse(
          sticker.toMessageText(),
        );

        expect(restored, isNotNull);
        expect(restored!.id, sticker.id);
        expect(restored.title, sticker.title);
        expect(restored.assetPath, sticker.assetPath);
        expect(restored.type, sticker.type);
      }
    });

    test('catalog contains only the five approved identity assets', () {
      expect(
        Sa7biHeroChatStickerCatalog.all,
        hasLength(5),
      );

      expect(
        Sa7biHeroChatStickerCatalog.pickerStickers,
        hasLength(5),
      );

      expect(
        Sa7biHeroChatStickerCatalog.threeDimensional,
        isEmpty,
      );
    });

    test('only the two approved GIF assets are animated stickers', () {
      final animated = Sa7biHeroChatStickerCatalog.all
          .where(
            (sticker) =>
                sticker.type == Sa7biHeroChatStickerType.animatedGif,
          )
          .toList();

      expect(animated, hasLength(2));

      expect(
        animated.map((sticker) => sticker.assetPath).toSet(),
        containsAll({
          'assets/3d/hero_identity/gifs/hero_chest_energy_pulse.gif',
          'assets/3d/hero_identity/gifs/hero_icon_energy_idle.gif',
        }),
      );

      for (final sticker in animated) {
        expect(sticker.isThreeDimensional, isFalse);
        expect(sticker.assetPath, endsWith('.gif'));
        expect(sticker.animationName, isNotNull);
      }
    });

    test('approved GIF assets exist and have valid GIF signatures', () async {
      final animated = Sa7biHeroChatStickerCatalog.all
          .where(
            (sticker) =>
                sticker.type == Sa7biHeroChatStickerType.animatedGif,
          );

      for (final sticker in animated) {
        final data = await rootBundle.load(sticker.assetPath);

        expect(data.lengthInBytes, greaterThan(1000));
        expect(data.getUint8(0), 0x47);
        expect(data.getUint8(1), 0x49);
        expect(data.getUint8(2), 0x46);
      }
    });

    test('legacy sticker IDs resolve to the approved canonical identity', () {
      const expectedAliases = <String, String>{
        '3d_hello': 'hero_identity',
        '3d_power': 'hero_chest_energy',
        '3d_idle': 'hero_icon_energy',
        '3d_smile': 'hero_face_shield',
        '3d_sad': 'hero_face_shield',
        '3d_surprise': 'hero_face_shield',
        '3d_angry': 'hero_face_shield',
        '3d_wink': 'hero_face_shield',
        '3d_blink': 'hero_face_shield',
        'gif_hello': 'hero_identity',
        'gif_power': 'hero_chest_energy',
        'gif_idle': 'hero_icon_energy',
        'gif_smile': 'hero_face_shield',
        'gif_sad': 'hero_face_shield',
        'gif_surprise': 'hero_face_shield',
        'gif_angry': 'hero_face_shield',
        'gif_wink': 'hero_face_shield',
        'gif_blink': 'hero_face_shield',
        'phase1_full_identity': 'hero_identity',
        'phase1_face_shield': 'hero_face_shield',
        'phase1_icon_idle': 'hero_icon_energy',
        'phase1_chest_energy': 'hero_chest_energy',
      };

      for (final entry in expectedAliases.entries) {
        final sticker = Sa7biHeroChatStickerCatalog.byId[entry.key];

        expect(sticker, isNotNull, reason: entry.key);
        expect(sticker!.id, entry.value);

        final restored = Sa7biHeroChatSticker.tryParse(
          sticker.toMessageText(),
        );

        expect(restored, isNotNull);
        expect(restored!.id, entry.value);
      }
    });

    test('founder portrait is not a separate HERO sticker', () {
      expect(
        Sa7biHeroChatStickerCatalog.all.any(
          (sticker) => sticker.id == 'founder_portrait',
        ),
        isFalse,
      );
    });

    test('ordinary text and malformed tokens are rejected', () {
      expect(
        Sa7biHeroChatSticker.tryParse('عامل إيه يا صاحبي؟'),
        isNull,
      );

      expect(
        Sa7biHeroChatSticker.tryParse(
          '${Sa7biHeroChatSticker.messagePrefix}not-base64',
        ),
        isNull,
      );

      expect(
        Sa7biHeroChatSticker.tryParse(
          '${Sa7biHeroChatSticker.messagePrefix}'
          'eyJ2ZXJzaW9uIjoxLCJzdGlja2VySWQiOiJ1bmtub3duIn0',
        ),
        isNull,
      );

      expect(
        Sa7biHeroChatSticker.tryParse(
          Sa7biHeroChatSticker.messagePrefix,
        ),
        isNull,
      );
    });
  });

  group('Traditional sticker catalog', () {
    test('traditional stickers have unique IDs and valid message tokens', () {
      final seenIds = <String>{};

      for (final sticker in Sa7biStickerCatalog.all) {
        expect(seenIds.add(sticker.id), isTrue);

        final restored = Sa7biSticker.tryParse(
          sticker.toMessageText(),
        );

        expect(restored, isNotNull);
        expect(restored!.id, sticker.id);
      }
    });

    test('traditional sticker catalog contains 100 stickers', () {
      expect(Sa7biStickerCatalog.all, hasLength(100));
    });
  });
}

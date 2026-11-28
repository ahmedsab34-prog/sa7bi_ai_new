
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sa7bi_ai/models/sa7bi_hero_chat_sticker.dart';
import 'package:sa7bi_ai/models/social_sticker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Sa7bi HERO sticker catalog', () {
    test('all catalog IDs are unique and message tokens round-trip', () {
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

    test('catalog contains exactly nine animated HERO GIF stickers', () {
      expect(
        Sa7biHeroChatStickerCatalog.animatedGifs,
        hasLength(9),
      );

      for (final sticker in Sa7biHeroChatStickerCatalog.animatedGifs) {
        expect(
          sticker.type,
          Sa7biHeroChatStickerType.animatedGif,
        );
        expect(sticker.isThreeDimensional, isFalse);
      }
    });

    test('GIF stickers are not incorrectly classified as GLB models', () {
      expect(
        Sa7biHeroChatStickerCatalog.threeDimensional,
        isEmpty,
      );

      for (final sticker in Sa7biHeroChatStickerCatalog.animatedGifs) {
        expect(sticker.assetPath, endsWith('.gif'));
        expect(sticker.animationName, isNull);
      }
    });

    test('all nine GIF assets exist and have a valid GIF signature', () async {
      for (final sticker in Sa7biHeroChatStickerCatalog.animatedGifs) {
        final data = await rootBundle.load(sticker.assetPath);

        expect(data.lengthInBytes, greaterThan(1000));
        expect(data.getUint8(0), 0x47);
        expect(data.getUint8(1), 0x49);
        expect(data.getUint8(2), 0x46);
      }
    });

    test('legacy sticker IDs remain readable', () {
      const legacyIds = <String>[
        '3d_hello',
        '3d_power',
        '3d_idle',
        '3d_smile',
        '3d_sad',
        '3d_surprise',
        '3d_angry',
        '3d_wink',
        '3d_blink',
      ];

      for (final id in legacyIds) {
        final sticker = Sa7biHeroChatStickerCatalog.byId[id];

        expect(sticker, isNotNull);
        expect(
          sticker!.type,
          Sa7biHeroChatStickerType.animatedGif,
        );

        final restored = Sa7biHeroChatSticker.tryParse(
          sticker.toMessageText(),
        );

        expect(restored?.id, id);
      }
    });

    test('founder portrait is not included in the new HERO GIF choices', () {
      expect(
        Sa7biHeroChatStickerCatalog.animatedGifs.any(
          (sticker) => sticker.id == 'founder_portrait',
        ),
        isFalse,
      );
    });

    test('ordinary text and malformed sticker tokens are rejected', () {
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

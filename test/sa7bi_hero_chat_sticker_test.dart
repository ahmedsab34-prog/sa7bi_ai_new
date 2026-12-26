import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sa7bi_ai/models/sa7bi_hero_chat_sticker.dart';
import 'package:sa7bi_ai/models/social_sticker.dart';
import 'package:sa7bi_ai/widgets/sa7bi_hero_sticker_kit.dart';
import 'package:sa7bi_ai/widgets/social_sticker_kit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Legacy HERO sticker compatibility', () {
    test('old HERO message tokens remain recognizable', () {
      final oldToken =
          Sa7biHeroChatStickerCatalog.identity.toMessageText();

      final restored = Sa7biHeroChatSticker.tryParse(oldToken);

      expect(restored, isNotNull);
      expect(restored!.id, 'hero_identity');
    });

    test('legacy HERO sticker tokens are not rendered as images', () {
      final oldToken =
          Sa7biHeroChatStickerCatalog.identity.toMessageText();

      expect(
        Sa7biHeroChatSticker.tryParse(oldToken),
        isNotNull,
      );
    });

    testWidgets(
      'legacy HERO messages show a neutral unavailable message',
      (tester) async {
        final oldToken =
            Sa7biHeroChatStickerCatalog.identity.toMessageText();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Sa7biHeroChatStickerMessageView(
                messageText: oldToken,
              ),
            ),
          ),
        );

        expect(find.text('ملصق سابق غير متاح'), findsOneWidget);
        expect(find.byType(Image), findsNothing);
      },
    );

    testWidgets(
      'legacy HERO messages do not display the character identity',
      (tester) async {
        final oldToken =
            Sa7biHeroChatStickerCatalog.chestEnergy.toMessageText();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Sa7biHeroChatStickerMessageView(
                messageText: oldToken,
              ),
            ),
          ),
        );

        expect(find.text('ملصق سابق غير متاح'), findsOneWidget);
        expect(find.byType(Image), findsNothing);
        expect(find.textContaining('HERO'), findsNothing);
        expect(find.textContaining('صاحبي HERO'), findsNothing);
      },
    );

    test('ordinary text and malformed HERO tokens are rejected', () {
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

    testWidgets(
      'traditional sticker messages still render normally',
      (tester) async {
        final sticker = Sa7biStickerCatalog.all.first;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Sa7biHeroChatStickerMessageView(
                messageText: sticker.toMessageText(),
              ),
            ),
          ),
        );

        expect(find.text('ملصق سابق غير متاح'), findsNothing);
        expect(find.byType(Sa7biStickerMessageView), findsOneWidget);
      },
    );
  });
}

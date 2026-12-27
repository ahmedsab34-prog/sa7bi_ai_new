
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sa7bi_ai/chat_screen.dart';
import 'package:sa7bi_ai/chat_tab_screen.dart';
import 'package:sa7bi_ai/social_community_hub_screen.dart';

void main() {
  testWidgets(
    'Chat tab opens AI chat and provides Connect navigation',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 3200);
      tester.view.devicePixelRatio = 1.0;

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: ChatTabScreen(),
        ),
      );

      await tester.pump();
      await tester.pump(
        const Duration(milliseconds: 100),
      );

      // تبويب الشات يفتح محادثة صاحبي AI.
      expect(
        find.byType(ChatScreen),
        findsOneWidget,
      );

      // زر Connect ظاهر في الشريط العلوي.
      expect(
        find.byTooltip('صاحبي Connect'),
        findsOneWidget,
      );

      // لا نرجع إلى غرفة الشات العامة.
      expect(
        find.text('الشات العام'),
        findsNothing,
      );

      // عناصر HERO التشغيلية القديمة لا تظهر.
      expect(
        find.byTooltip('ملصقات HERO'),
        findsNothing,
      );

      expect(
        find.byTooltip('ملصقات صاحبي وHERO'),
        findsNothing,
      );

      expect(
        find.byKey(
          const ValueKey<String>(
            'public-chat-hero-stickers',
          ),
        ),
        findsNothing,
      );

      // الضغط على Connect يفتح مركز التواصل.
      await tester.tap(
        find.byTooltip('صاحبي Connect'),
      );
      await tester.pumpAndSettle();

      expect(
        find.byType(SocialCommunityHubScreen),
        findsOneWidget,
      );

      expect(
        find.text('مركز التواصل واللعب'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );
}

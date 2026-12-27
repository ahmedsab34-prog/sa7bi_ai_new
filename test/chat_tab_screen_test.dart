import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sa7bi_ai/chat_screen.dart';
import 'package:sa7bi_ai/chat_tab_screen.dart';

void main() {
  testWidgets(
    'Chat tab opens the main Sa7bi AI conversation without retired HERO controls',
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

      // يجب أن يفتح تبويب الشات محادثة صاحبي AI الرئيسية.
      expect(
        find.byType(ChatScreen),
        findsOneWidget,
      );

      // لا نريد العودة إلى غرفة الشات العامة.
      expect(
        find.text('الشات العام'),
        findsNothing,
      );

      // عناصر HERO التشغيلية القديمة لا يجب أن تظهر.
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
          const ValueKey<String>('public-chat-hero-stickers'),
        ),
        findsNothing,
      );

      expect(tester.takeException(), isNull);
    },
  );
}

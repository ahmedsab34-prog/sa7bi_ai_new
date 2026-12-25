import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sa7bi_ai/chat_tab_screen.dart';

void main() {
  testWidgets(
    'Chat tab opens the public chat without the retired HERO sticker control',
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

      // لا نستخدم pumpAndSettle لأن شاشة الشات
      // تحتوي على مؤشر تحميل وتحديث دوري.
      await tester.pump();
      await tester.pump(
        const Duration(milliseconds: 100),
      );

      expect(find.text('الشات العام'), findsOneWidget);

      expect(
        find.text('غرفة واحدة تجمع أصحاب صاحبي'),
        findsOneWidget,
      );

      expect(
        find.byTooltip('المحادثات الخاصة'),
        findsOneWidget,
      );

      expect(
        find.byTooltip('تحديث الرسائل'),
        findsOneWidget,
      );

      expect(
        find.text('اكتب رسالة لكل أصحاب صاحبي...'),
        findsOneWidget,
      );

      // زر ملصقات HERO القديم يجب ألا يعود.
      expect(
        find.byKey(
          const ValueKey<String>('public-chat-hero-stickers'),
        ),
        findsNothing,
      );

      expect(
        find.byTooltip('ملصقات HERO'),
        findsNothing,
      );

      expect(tester.takeException(), isNull);
    },
  );
}

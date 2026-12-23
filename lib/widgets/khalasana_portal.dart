import 'package:flutter/material.dart';

import 'sa7bi_hero_identity.dart';

/// بوابة خلّصانة العائمة.
/// تستخدم نفس شخصية Sa7bi HERO الرسمية دون إطار أو خلفية تحجبها.
class KhalasanaPortal extends StatefulWidget {
  const KhalasanaPortal({
    super.key,
    required this.onTap,
  });

  final VoidCallback onTap;

  @override
  State<KhalasanaPortal> createState() =>
      _KhalasanaPortalState();
}

class _KhalasanaPortalState extends State<KhalasanaPortal> {
  // تصغير المساحة مع الحفاظ على تناسب الشخصية.
  static const double _width = 56;
  static const double _height = 68;

  Offset _dragOffset = Offset.zero;

  void _move(DragUpdateDetails details, Size screen) {
    const edge = 5.0;

    setState(() {
      final next = _dragOffset + details.delta;

      _dragOffset = Offset(
        next.dx
            .clamp(
              -screen.width + _width + edge,
              screen.width - _width - edge,
            )
            .toDouble(),
        next.dy
            .clamp(
              -screen.height + _height + edge,
              screen.height - _height - edge,
            )
            .toDouble(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);

    return Transform.translate(
      offset: _dragOffset,
      child: Semantics(
        button: true,
        label: 'افتح خلّصانة أو اسحب لتحريك شخصية صاحبي',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onPanUpdate: (details) => _move(details, screen),
          child: SizedBox(
            width: _width,
            height: _height,
            child: const Sa7biHeroIdentity(
              compact: true,
              mood: Sa7biHeroMood.neutral,
              animate: true,
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    );
  }
}

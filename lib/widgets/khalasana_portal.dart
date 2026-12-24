
import 'package:flutter/material.dart';

import 'sa7bi_hero_identity.dart';

/// بوابة خلّصانة العائمة بشخصية Sa7bi HERO الرسمية.
/// خلفية دائرية ونبض ذهبي/سماوي خفيف.
class KhalasanaPortal extends StatefulWidget {
  const KhalasanaPortal({
    super.key,
    required this.onTap,
  });

  final VoidCallback onTap;

  @override
  State<KhalasanaPortal> createState() => _KhalasanaPortalState();
}

class _KhalasanaPortalState extends State<KhalasanaPortal>
    with SingleTickerProviderStateMixin {
  static const double _width = 64;
  static const double _height = 72;

  Offset _dragOffset = Offset.zero;

  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
  }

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
            child: AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final pulse = _pulseController.value;
                final glowOpacity = 0.35 + (pulse * 0.35);
                final glowBlur = 9.0 + (pulse * 7.0);

                return Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    // الخلفية الدائرية خلف الشخصية.
                    Container(
                      width: 59,
                      height: 59,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const RadialGradient(
                          colors: [
                            Color(0xFF183653),
                            Color(0xFF09182B),
                            Color(0xFF050D19),
                          ],
                          stops: [0.0, 0.72, 1.0],
                        ),
                        border: Border.all(
                          color: Color.lerp(
                            const Color(0xFFFFC857),
                            const Color(0xFF55D9FF),
                            pulse,
                          )!.withValues(alpha: 0.65 + pulse * 0.25),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFFC857)
                                .withValues(alpha: glowOpacity * 0.45),
                            blurRadius: glowBlur,
                            spreadRadius: 1.0 + pulse,
                          ),
                          BoxShadow(
                            color: const Color(0xFF55D9FF)
                                .withValues(alpha: glowOpacity * 0.35),
                            blurRadius: glowBlur + 3,
                            spreadRadius: 0.5,
                          ),
                        ],
                      ),
                    ),

                    // الشخصية الرسمية فوق الدائرة دون قصّها.
                    Positioned.fill(
                      child: Transform.translate(
                        offset: Offset(0, -1.5 * pulse),
                        child: const Sa7biHeroIdentity(
                          compact: true,
                          mood: Sa7biHeroMood.neutral,
                          animate: true,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),

                    // لمعة صغيرة متحركة أسفل الدائرة.
                    Positioned(
                      bottom: 2,
                      child: Opacity(
                        opacity: 0.45 + pulse * 0.45,
                        child: Container(
                          width: 19 + (pulse * 7),
                          height: 2,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFD36A),
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFFFC857)
                                    .withValues(alpha: 0.8),
                                blurRadius: 7,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }
}


import 'package:flutter/material.dart';

import 'sa7bi_hero_3d.dart';

/// بوابة خلصانة العائمة، وتعرض شخصية HERO الأصلية من ملف GLB.
class KhalasanaPortal extends StatefulWidget {
  const KhalasanaPortal({
    super.key,
    required this.onTap,
  });

  final VoidCallback onTap;

  @override
  State<KhalasanaPortal> createState() => _KhalasanaPortalState();
}

class _KhalasanaPortalState extends State<KhalasanaPortal> {
  // مساحة أكبر حتى يظهر الوجه والدرع بوضوح.
  static const double _width = 76;
  static const double _height = 92;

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
        label: 'افتح خلصانة أو اسحب لتحريك شخصية صاحبي',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onPanUpdate: (details) => _move(details, screen),
          child: SizedBox(
            width: _width,
            height: _height,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(21),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF31516D),
                    Color(0xFF101F35),
                    Color(0xFF07101F),
                    Color(0xFF162D49),
                  ],
                  stops: [0.0, 0.28, 0.72, 1.0],
                ),
                border: Border.all(
                  color: const Color(0xCC8CE5FF),
                  width: 1.35,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                  BoxShadow(
                    color: Color(0x5572D7FF),
                    blurRadius: 15,
                    spreadRadius: 1,
                  ),
                  BoxShadow(
                    color: Color(0x33A9E9FF),
                    blurRadius: 6,
                    spreadRadius: -1,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const IgnorePointer(
                      child: Sa7biHero3D(
                        animationName: 'Hero_Idle',
                        cameraControls: false,
                        compact: true,
                        enableFaceAnimations: true,
                      ),
                    ),

                    // انعكاس زجاجي علوي.
                    Positioned(
                      top: -22,
                      left: -18,
                      child: IgnorePointer(
                        child: Transform.rotate(
                          angle: -0.48,
                          child: Container(
                            width: 48,
                            height: 110,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(30),
                              gradient: LinearGradient(
                                colors: [
                                  Colors.white.withValues(alpha: 0.24),
                                  Colors.white.withValues(alpha: 0.045),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // خط ذهبي سفلي.
                    Positioned(
                      left: 9,
                      right: 9,
                      bottom: 4,
                      child: Container(
                        height: 3,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFD76A),
                          borderRadius: BorderRadius.circular(4),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0xCCFFD76A),
                              blurRadius: 8,
                              spreadRadius: 0.5,
                            ),
                          ],
                        ),
                      ),
                    ),

                    // لمعة جانبية.
                    Positioned(
                      top: 10,
                      right: 4,
                      bottom: 12,
                      child: Container(
                        width: 1.2,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white.withValues(alpha: 0.6),
                              Colors.white.withValues(alpha: 0.04),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

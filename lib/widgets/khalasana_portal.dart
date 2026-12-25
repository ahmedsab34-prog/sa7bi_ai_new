
import 'package:flutter/material.dart';

/// بوابة خلصانة AI العائمة.
/// تصميم مستقل بلا شخصية أو صور، بحركة خفيفة لا تحجب المحتوى.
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
  static const double _width = 72;
  static const double _height = 68;

  Offset _dragOffset = Offset.zero;

  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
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
        label: 'خلصانة AI، اضغط لفتح الخدمات أو اسحب لتحريك الأيقونة',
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
                final glow = 0.16 + (pulse * 0.14);

                return Center(
                  child: Container(
                    width: 65,
                    height: 57,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF193957),
                          Color(0xFF0B1B30),
                          Color(0xFF050D19),
                        ],
                      ),
                      border: Border.all(
                        color: Color.lerp(
                          const Color(0xFFFFD36A),
                          const Color(0xFF55D9FF),
                          pulse,
                        )!.withValues(alpha: 0.75),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFFC857)
                              .withValues(alpha: glow),
                          blurRadius: 10 + (pulse * 4),
                          spreadRadius: 0.5,
                        ),
                        BoxShadow(
                          color: const Color(0xFF55D9FF)
                              .withValues(alpha: glow * 0.65),
                          blurRadius: 12,
                          spreadRadius: 0.2,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 17 + (pulse * 1.5),
                          color: const Color(0xFFFFD36A),
                        ),
                        const SizedBox(height: 1),
                        const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'خلصانة',
                            maxLines: 1,
                            style: TextStyle(
                              color: Color(0xFFFFE2A0),
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              height: 1.1,
                            ),
                          ),
                        ),
                        const Text(
                          'AI',
                          style: TextStyle(
                            color: Color(0xFF65DDF4),
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.4,
                            height: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ),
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

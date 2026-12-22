
import 'package:flutter/material.dart';

enum Sa7biHeroMood {
  neutral,
  welcome,
  wink,
  power,
  waiting,
  smile,
  thinking,
  surprise,
  calm,
}

class Sa7biHeroIdentity extends StatefulWidget {
  const Sa7biHeroIdentity({
    super.key,
    this.mood = Sa7biHeroMood.neutral,
    this.compact = false,
    this.animate = true,
    this.showMoodLabel = false,
    this.fit = BoxFit.contain,
  });

  final Sa7biHeroMood mood;
  final bool compact;
  final bool animate;
  final bool showMoodLabel;
  final BoxFit fit;

  @override
  State<Sa7biHeroIdentity> createState() =>
      _Sa7biHeroIdentityState();
}

class _Sa7biHeroIdentityState extends State<Sa7biHeroIdentity>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );

    if (widget.animate) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant Sa7biHeroIdentity oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.animate != widget.animate) {
      if (widget.animate) {
        _controller.repeat(reverse: true);
      } else {
        _controller
          ..stop()
          ..value = 0.35;
      }
    }
  }

  Color get _glowColor {
    switch (widget.mood) {
      case Sa7biHeroMood.power:
        return const Color(0xFFFFC857);
      case Sa7biHeroMood.welcome:
      case Sa7biHeroMood.wink:
      case Sa7biHeroMood.smile:
        return const Color(0xFF62D9FF);
      case Sa7biHeroMood.waiting:
      case Sa7biHeroMood.thinking:
        return const Color(0xFF9B8CFF);
      case Sa7biHeroMood.surprise:
        return const Color(0xFFFF8B55);
      case Sa7biHeroMood.neutral:
      case Sa7biHeroMood.calm:
        return const Color(0xFF55CFFF);
    }
  }

  String get _moodLabel {
    switch (widget.mood) {
      case Sa7biHeroMood.welcome:
        return 'أهلاً بيك';
      case Sa7biHeroMood.wink:
        return 'غمزة';
      case Sa7biHeroMood.power:
        return 'قوة';
      case Sa7biHeroMood.waiting:
        return 'في الانتظار';
      case Sa7biHeroMood.smile:
        return 'ابتسامة';
      case Sa7biHeroMood.thinking:
        return 'بفكر';
      case Sa7biHeroMood.surprise:
        return 'مندهش';
      case Sa7biHeroMood.calm:
        return 'تمام';
      case Sa7biHeroMood.neutral:
        return 'صاحبي HERO';
    }
  }

  @override
  Widget build(BuildContext context) {
    final glow = _glowColor;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final pulse = widget.animate
            ? 0.65 + (_controller.value * 0.35)
            : 0.82;

        final lift = widget.animate
            ? (_controller.value - 0.5) *
                (widget.compact ? 1.0 : 4.0)
            : 0.0;

        final decoration = widget.compact
            ? const BoxDecoration()
            : BoxDecoration(
                color: const Color(0xFF071426),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: glow.withValues(alpha: 0.72 * pulse),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: glow.withValues(alpha: 0.22 * pulse),
                    blurRadius: 24,
                    spreadRadius: 2,
                  ),
                  const BoxShadow(
                    color: Color(0x99000000),
                    blurRadius: 14,
                    offset: Offset(0, 5),
                  ),
                ],
              );

        return Transform.translate(
          offset: Offset(0, -lift),
          child: DecoratedBox(
            decoration: decoration,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(
                widget.compact ? 0 : 21,
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/3d/hero_identity/stickers/hero_full_identity.png',
                    fit: widget.fit,
                    alignment: Alignment.center,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (context, error, stackTrace) {
                      return const Center(
                        child: Icon(
                          Icons.image_not_supported_outlined,
                          color: Colors.white70,
                          size: 28,
                        ),
                      );
                    },
                  ),
                  if (!widget.compact)
                    IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white.withValues(alpha: 0.06),
                              Colors.transparent,
                              glow.withValues(alpha: 0.08 * pulse),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (widget.animate && !widget.compact)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: IgnorePointer(
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor:
                              0.25 + (_controller.value * 0.75),
                          child: Container(
                            height: 2.2,
                            decoration: BoxDecoration(
                              color: glow,
                              boxShadow: [
                                BoxShadow(
                                  color: glow.withValues(alpha: 0.9),
                                  blurRadius: 9,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (widget.showMoodLabel)
                    Positioned(
                      left: 7,
                      right: 7,
                      bottom: 7,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xDD071426),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: glow.withValues(alpha: 0.75),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Text(
                            _moodLabel,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: widget.compact ? 9 : 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

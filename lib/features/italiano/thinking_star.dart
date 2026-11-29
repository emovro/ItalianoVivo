import 'dart:math' as math;

import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:flutter/widgets.dart';

/// The AI's star [t] of the way round its loop: the theme's color, fading to a
/// light tint of it and back, so the star stays in the theme's one hue.
Color thinkingColorAt(double t, Color home) =>
    home.withValues(alpha: 1 - 0.55 * (0.5 - 0.5 * math.cos(t * 2 * math.pi)));

/// The sparkle that stands for the AI while it works: it fades and breathes
/// in place of a spinner.
class ThinkingStar extends StatefulWidget {
  const ThinkingStar({super.key, this.size = 40});

  final double size;

  @override
  State<ThinkingStar> createState() => _ThinkingStarState();
}

class _ThinkingStarState extends State<ThinkingStar>
    with SingleTickerProviderStateMixin {
  late final _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final home = context.colorScheme.primary;
    return AnimatedBuilder(
      animation: _loop,
      builder: (context, _) => Transform.scale(
        scale: 1 + 0.07 * math.sin(_loop.value * 2 * math.pi),
        child: GlyphIcon(
          AppGlyphs.sparkle,
          size: widget.size,
          color: thinkingColorAt(_loop.value, home),
        ),
      ),
    );
  }
}

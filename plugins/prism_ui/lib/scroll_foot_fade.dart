import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/context.dart';
import 'package:prism_ui/floating_card.dart';
import 'package:prism_ui/surface.dart';

/// Fades the foot of a list into the card while there is more of it below,
/// so what comes up comes up out of the card's own colour. At the end of the
/// list the fade goes and the last row reads clear.
///
/// A fade rather than a blur: a blur there has to be redrawn from what is
/// under it on every frame the list moves, which costs a phone frames.
class ScrollFootFade extends StatefulWidget {
  const ScrollFootFade({super.key, required this.child});

  final Widget child;

  @override
  State<ScrollFootFade> createState() => _ScrollFootFadeState();
}

class _ScrollFootFadeState extends State<ScrollFootFade> {
  final _strength = ValueNotifier(0.0);

  @override
  void dispose() {
    _strength.dispose();
    super.dispose();
  }

  bool _update(ScrollMetrics metrics, int depth) {
    if (depth == 0 && metrics.axis == Axis.vertical) {
      // Out of any layout the notification came in.
      scheduleMicrotask(() {
        if (mounted) {
          _strength.value = _reachesFoot()
              ? (metrics.extentAfter / 28).clamp(0.0, 1.0)
              : 0.0;
        }
      });
    }
    return false;
  }

  /// Whether the list runs down to the card's foot. One that ends above it,
  /// as a list inside a card on the page does, is left as it is.
  bool _reachesFoot() {
    final list = context.findRenderObject();
    final card = FloatingCardScope.boxOf(context);
    if (list is! RenderBox || card == null || !list.hasSize || !card.hasSize) {
      return false;
    }
    final foot = list.localToGlobal(
      Offset(0, list.size.height),
      ancestor: card,
    );
    return (card.size.height - foot.dy).abs() <= 1;
  }

  @override
  Widget build(BuildContext context) {
    final fog = SurfaceLevel.page.colorOf(context.colorScheme);
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _update(n.metrics, n.depth),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _update(n.metrics, n.depth),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            widget.child,
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 44,
              child: IgnorePointer(
                child: ValueListenableBuilder<double>(
                  valueListenable: _strength,
                  builder: (context, strength, _) => strength <= 0
                      ? const SizedBox.shrink()
                      : DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                fog.withValues(alpha: 0),
                                fog.withValues(alpha: 0.85 * strength),
                              ],
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

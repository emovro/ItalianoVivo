import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

// How tall each soft edge is, and the blur of the content in it as a sigma.
const _edge = 44.0;
const _blur = 3.5;

/// A vertical scroll view whose content, where it runs on past the top or the
/// foot, goes soft into [color] rather than being cut off by the edge: blurred
/// more the nearer the edge, and faded into the colour at it. Each edge shows
/// only while there is more of the content beyond it, and comes in as there
/// is, so content that fits reads clear to its last line.
///
/// The blur is of a second copy of the content, laid out as the first and
/// drawn only within the edge. A backdrop blur there would read back all that
/// lies under it on every frame the content moves; this draws one small layer.
class SoftEdgeScrollView extends StatefulWidget {
  const SoftEdgeScrollView({
    super.key,
    required this.color,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  /// What the content fades into: the colour of what it lies on.
  final Color color;

  final Widget child;
  final EdgeInsets padding;

  @override
  State<SoftEdgeScrollView> createState() => _SoftEdgeScrollViewState();
}

class _SoftEdgeScrollViewState extends State<SoftEdgeScrollView> {
  final _controller = ScrollController();

  // How far in each edge has come: none with nothing beyond it, all of it with
  // an edge's worth of content or more.
  final _top = ValueNotifier(0.0);
  final _foot = ValueNotifier(0.0);

  @override
  void dispose() {
    _controller.dispose();
    _top.dispose();
    _foot.dispose();
    super.dispose();
  }

  bool _measure(ScrollMetrics metrics, int depth) {
    if (depth == 0 && metrics.axis == Axis.vertical) {
      // Out of any layout the notification came in.
      scheduleMicrotask(() {
        if (mounted) {
          _top.value = (metrics.extentBefore / _edge).clamp(0.0, 1.0);
          _foot.value = (metrics.extentAfter / _edge).clamp(0.0, 1.0);
        }
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: widget.padding, child: widget.child);
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _measure(n.metrics, n.depth),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _measure(n.metrics, n.depth),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final height = constraints.maxHeight;
            final edge = math.min(_edge, height / 2);
            return Stack(
              fit: StackFit.expand,
              children: [
                // A stretch past the end would pull the content out of line
                // with its copy in the edge.
                ScrollConfiguration(
                  behavior: ScrollConfiguration.of(
                    context,
                  ).copyWith(overscroll: false),
                  child: SingleChildScrollView(
                    controller: _controller,
                    child: content,
                  ),
                ),
                for (final top in const [true, false])
                  Positioned(
                    left: 0,
                    right: 0,
                    top: top ? 0 : null,
                    bottom: top ? null : 0,
                    height: edge,
                    child: IgnorePointer(
                      child: _SoftEdge(
                        top: top,
                        strength: top ? _top : _foot,
                        color: widget.color,
                        copy: AnimatedBuilder(
                          animation: _controller,
                          builder: (context, child) {
                            final offset = _controller.hasClients
                                ? _controller.offset
                                : 0.0;
                            return Transform.translate(
                              offset: Offset(
                                0,
                                top ? -offset : -(offset + height - edge),
                              ),
                              child: child,
                            );
                          },
                          // Laid out as the scroll view lays it out: as wide
                          // as the view, as tall as it likes.
                          child: OverflowBox(
                            alignment: Alignment.topCenter,
                            minHeight: 0,
                            maxHeight: double.infinity,
                            child: content,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// One edge: the content under it faded into [color] towards the edge, and
/// over that its blurred [copy], which comes in as the sharp content goes and
/// fades out itself at the very edge.
class _SoftEdge extends StatelessWidget {
  const _SoftEdge({
    required this.top,
    required this.strength,
    required this.color,
    required this.copy,
  });

  final bool top;
  final ValueListenable<double> strength;
  final Color color;
  final Widget copy;

  @override
  Widget build(BuildContext context) {
    // From the side that meets the content to the edge itself.
    final inward = top ? Alignment.bottomCenter : Alignment.topCenter;
    final outward = top ? Alignment.topCenter : Alignment.bottomCenter;
    return ValueListenableBuilder<double>(
      valueListenable: strength,
      child: copy,
      builder: (context, strength, copy) {
        if (strength <= 0) {
          return const SizedBox.shrink();
        }
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: inward,
                    end: outward,
                    colors: [
                      color.withValues(alpha: 0),
                      color.withValues(alpha: color.a * 0.78 * strength),
                      color.withValues(alpha: color.a * strength),
                    ],
                    stops: const [0, 0.55, 1],
                  ),
                ),
              ),
              ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (rect) => LinearGradient(
                  begin: inward,
                  end: outward,
                  colors: [
                    const Color(0x00FFFFFF),
                    Color.fromRGBO(255, 255, 255, 0.85 * strength),
                    Color.fromRGBO(255, 255, 255, 0.6 * strength),
                    const Color(0x00FFFFFF),
                  ],
                  stops: const [0, 0.45, 0.8, 1],
                ).createShader(rect),
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(
                    sigmaX: _blur,
                    sigmaY: _blur,
                    tileMode: TileMode.decal,
                  ),
                  child: copy,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

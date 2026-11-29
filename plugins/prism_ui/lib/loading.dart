import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/context.dart';

/// A page's indicator while it loads: three shapes hopping in turn.
class ActivityIndicator extends StatefulWidget {
  const ActivityIndicator.page({super.key});

  static const _pageScale = 0.8;

  /// The side of a page's indicator before [_pageScale]: smaller on a short
  /// screen.
  static double _pageDimension(BuildContext context) =>
      MediaQuery.sizeOf(context).height < 560 ? 120 : 160;

  @override
  State<ActivityIndicator> createState() => _ActivityIndicatorState();
}

class _ActivityIndicatorState extends State<ActivityIndicator>
    with SingleTickerProviderStateMixin {
  // A screen of delay tests runs dozens of these, which only read as one
  // motion if each picks up the same moment instead of starting from zero.
  static final _clock = Stopwatch()..start();

  static const _loop = _RelayPainter.loop;

  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: _loop,
    value:
        _clock.elapsedMicroseconds %
        _loop.inMicroseconds /
        _loop.inMicroseconds,
  )..repeat();
  late final Animation<double> _rise = context.disableAnimations
      ? kAlwaysCompleteAnimation
      : _Rise(_progress);

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = context.colorScheme.primary;
    final still = context.disableAnimations;
    return Semantics(
      label: null,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(
            ActivityIndicator._pageDimension(context) *
                ActivityIndicator._pageScale,
          ),
          painter: _RelayPainter(
            progress: _progress,
            rise: _rise,
            color: color,
            still: still,
          ),
        ),
      ),
    );
  }
}

/// How far a page's indicator has grown in, read off its own loop: a page holds
/// its load until nothing but the one indicator animates, so this cannot run on
/// a ticker of its own.
class _Rise extends Animation<double> with AnimationWithParentMixin<double> {
  _Rise(this.parent) : _start = parent.value;

  static const _duration = Duration(milliseconds: 240);

  @override
  final Animation<double> parent;
  final double _start;
  var _done = false;

  @override
  double get value {
    if (_done) {
      return 1;
    }
    final elapsed =
        (parent.value - _start) % 1 * _RelayPainter.loop.inMilliseconds;
    if (elapsed >= _duration.inMilliseconds) {
      _done = true;
      return 1;
    }
    return Curves.easeOutCubic.transform(elapsed / _duration.inMilliseconds);
  }
}

/// Three of the shapes an empty page's illustration picks from, hopping in turn
/// above their marks on the ground.
class _RelayPainter extends CustomPainter {
  _RelayPainter({
    required this.progress,
    required this.rise,
    required this.color,
    required this.still,
  }) : super(repaint: Listenable.merge([progress, rise]));

  static const loop = Duration(milliseconds: 1200);

  static const _canvas = 160.0;
  static const _shapeRadius = 20.0;
  static const _spacing = 52.0;
  static const _shapeY = 6.0;
  static const _hop = 30.0;
  static const _hopShare = 0.25;
  static const _stagger = 1 / 6;
  static const _hopCurve = Cubic(0.3, 0, 0.3, 1);
  static const _groundY = 41.0;
  static const _groundSize = Size(44, 6);
  static const _groundInk = 0.4;

  static final _shapes = [
    _outline((_) => 1),
    _outline((angle) => 1 + 0.055 * math.cos(12 * angle)),
    _outline((angle) {
      final c = math.pow(math.cos(angle).abs(), 4.5);
      final s = math.pow(math.sin(angle).abs(), 4.5);
      return 0.92 / math.pow(c + s, 1 / 4.5);
    }),
  ];

  static Path _outline(double Function(double) radius) {
    const points = 96;
    final path = Path();
    for (var i = 0; i < points; i++) {
      final angle = i / points * 2 * math.pi;
      final point = Offset.fromDirection(angle, radius(angle));
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    return path..close();
  }

  final Animation<double> progress;
  final Animation<double> rise;
  final Color color;
  final bool still;

  double _height(double phase) {
    if (phase >= _hopShare * 2) {
      return 0;
    }
    return phase < _hopShare
        ? _hopCurve.transform(phase / _hopShare)
        : 1 - _hopCurve.transform(phase / _hopShare - 1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = rise.value;
    if (size.shortestSide <= 0 || k <= 0) {
      return;
    }
    final fade = math.min(k * 3, 1.0);
    final t = progress.value;
    final solid = Paint();
    final ground = Paint()
      ..color = color.withValues(alpha: color.a * _groundInk * fade);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    final scale = size.shortestSide / _canvas * k;
    canvas.scale(scale);
    for (var i = 0; i < _shapes.length; i++) {
      final x = (i - 1) * _spacing;
      final phase = (t - i * _stagger) % 1;
      canvas.drawRSuperellipse(
        RSuperellipse.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x, _groundY),
            width: _groundSize.width,
            height: _groundSize.height,
          ),
          Radius.circular(_groundSize.height / 2),
        ),
        ground,
      );
      final breath = 0.5 - 0.5 * math.cos(phase * 2 * math.pi);
      solid.color = color.withValues(
        alpha: color.a * fade * (still ? 0.4 + 0.6 * breath : 1),
      );
      canvas.save();
      canvas.translate(x, _shapeY - (still ? 0 : _height(phase) * _hop));
      canvas.scale(_shapeRadius);
      canvas.drawPath(_shapes[i], solid);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RelayPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.rise != rise ||
        oldDelegate.color != color ||
        oldDelegate.still != still;
  }
}

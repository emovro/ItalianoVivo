import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/context.dart';
import 'package:prism_ui/shape.dart';
import 'package:prism_ui/theme_data.dart';

/// How a [Slider] looks. It gets the box the slider laid out at, how far along
/// the thumb is, from 0 to 1 in reading direction, and how active it is.
abstract class SliderShape {
  const SliderShape();

  double get height;

  /// How far from either end of the box the thumb's center stops.
  double get thumbInset;

  void paint(
    Canvas canvas,
    Size size, {
    required double value,
    required double activation,
    required bool enabled,
    required TextDirection textDirection,
  });
}

/// A value along a track, dragged or tapped to, or moved with the arrow keys.
class Slider extends StatefulWidget {
  const Slider({
    super.key,
    required this.value,
    required this.onChanged,
    this.max = 1,
    this.shape,
  });

  final double value;
  final ValueChanged<double>? onChanged;
  final double max;

  /// Defaults to a gapped track with a bar for a thumb.
  final SliderShape? shape;

  @override
  State<Slider> createState() => _SliderState();
}

class _SliderState extends State<Slider> with SingleTickerProviderStateMixin {
  static const _activationDuration = Duration(milliseconds: 100);

  /// How far a key press or an accessibility action moves the value.
  static const _step = 0.1;

  late final _activation = AnimationController(
    vsync: this,
    duration: _activationDuration,
  );
  late final _actions = <Type, Action<Intent>>{
    _AdjustIntent: CallbackAction<_AdjustIntent>(
      onInvoke: (intent) => _adjust(intent.direction),
    ),
  };

  bool get _enabled => widget.onChanged != null;

  double get _range => widget.max - 0;

  double get _normalized =>
      _range == 0 ? 0 : ((widget.value - 0) / _range).clamp(0.0, 1.0);

  @override
  void dispose() {
    _activation.dispose();
    super.dispose();
  }

  double _snapped(double normalized) => normalized.clamp(0.0, 1.0) * _range;

  double _normalizedAt(Offset local, Size size, double inset) {
    final extent = size.width - inset * 2;
    if (extent <= 0) {
      return 0;
    }
    final t = (local.dx - inset) / extent;
    return Directionality.of(context) == TextDirection.rtl ? 1 - t : t;
  }

  void _set(double normalized) {
    final value = _snapped(normalized);
    if (value != widget.value) {
      widget.onChanged?.call(value);
    }
  }

  void _start(Offset local, Size size, double inset) {
    _activation.forward();
    _set(_normalizedAt(local, size, inset));
  }

  void _end() {
    _activation.reverse();
  }

  void _adjust(int direction) {
    if (!_enabled) {
      return;
    }
    final value = _snapped(_normalized + _step * direction);
    if (value != widget.value) {
      widget.onChanged?.call(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shape = widget.shape ?? _GappedSliderShape(context);
    final textDirection = Directionality.of(context);
    final towardEnd = textDirection == TextDirection.ltr ? 1 : -1;
    final percent = (_normalized * 100).round();
    return Semantics(
      slider: true,
      enabled: _enabled,
      value: '$percent%',
      increasedValue:
          '${((_normalized + _step).clamp(0.0, 1.0) * 100).round()}%',
      decreasedValue:
          '${((_normalized - _step).clamp(0.0, 1.0) * 100).round()}%',
      onIncrease: _enabled ? () => _adjust(1) : null,
      onDecrease: _enabled ? () => _adjust(-1) : null,
      child: FocusableActionDetector(
        enabled: _enabled,
        actions: _actions,
        shortcuts: {
          const SingleActivator(LogicalKeyboardKey.arrowRight): _AdjustIntent(
            towardEnd,
          ),
          const SingleActivator(LogicalKeyboardKey.arrowLeft): _AdjustIntent(
            -towardEnd,
          ),
        },
        mouseCursor: _enabled ? SystemMouseCursors.click : MouseCursor.defer,
        child: SizedBox(
          height: shape.height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              final inset = shape.thumbInset;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                dragStartBehavior: DragStartBehavior.down,
                onHorizontalDragStart: _enabled
                    ? (details) => _start(details.localPosition, size, inset)
                    : null,
                onHorizontalDragUpdate: _enabled
                    ? (details) => _set(
                        _normalizedAt(details.localPosition, size, inset),
                      )
                    : null,
                onHorizontalDragEnd: _enabled ? (_) => _end() : null,
                onHorizontalDragCancel: _enabled ? _end : null,
                onTapDown: _enabled
                    ? (details) => _start(details.localPosition, size, inset)
                    : null,
                onTapUp: _enabled ? (_) => _end() : null,
                onTapCancel: _enabled ? _end : null,
                child: RepaintBoundary(
                  child: CustomPaint(
                    size: size,
                    painter: _SliderPainter(
                      shape: shape,
                      value: _normalized,
                      enabled: _enabled,
                      textDirection: textDirection,
                      activation: _activation,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _AdjustIntent extends Intent {
  const _AdjustIntent(this.direction);

  final int direction;
}

class _SliderPainter extends CustomPainter {
  _SliderPainter({
    required this.shape,
    required this.value,
    required this.enabled,
    required this.textDirection,
    required this.activation,
  }) : super(repaint: activation);

  final SliderShape shape;
  final double value;
  final bool enabled;
  final TextDirection textDirection;
  final Animation<double> activation;

  @override
  void paint(Canvas canvas, Size size) {
    shape.paint(
      canvas,
      size,
      value: value,
      activation: activation.value,
      enabled: enabled,
      textDirection: textDirection,
    );
  }

  @override
  bool shouldRepaint(_SliderPainter oldDelegate) =>
      oldDelegate.shape != shape ||
      oldDelegate.value != value ||
      oldDelegate.enabled != enabled ||
      oldDelegate.textDirection != textDirection;
}

class _GappedSliderShape extends SliderShape {
  _GappedSliderShape(BuildContext context) : _colors = context.colorScheme;

  final ColorScheme _colors;

  static const _trackHeight = 16.0;
  static const _thumbHeight = 44.0;
  static const _restWidth = 4.0;
  static const _activeWidth = 2.0;
  static const _gap = 6.0;
  static const _outerRadius = Radius.circular(_trackHeight / 2);
  static const _innerRadius = Radius.circular(2);

  @override
  double get height => _thumbHeight;

  @override
  double get thumbInset => _restWidth / 2;

  void _paintTrack(
    Canvas canvas,
    Rect rect,
    Color color, {
    required bool roundsLeft,
    required bool roundsRight,
  }) {
    if (rect.width <= 0) {
      return;
    }
    canvas.drawRSuperellipse(
      RSuperellipse.fromRectAndCorners(
        rect,
        topLeft: roundsLeft ? _outerRadius : _innerRadius,
        bottomLeft: roundsLeft ? _outerRadius : _innerRadius,
        topRight: roundsRight ? _outerRadius : _innerRadius,
        bottomRight: roundsRight ? _outerRadius : _innerRadius,
      ),
      Paint()..color = color,
    );
  }

  @override
  void paint(
    Canvas canvas,
    Size size, {
    required double value,
    required double activation,
    required bool enabled,
    required TextDirection textDirection,
  }) {
    final ltr = textDirection == TextDirection.ltr;
    final top = (size.height - _trackHeight) / 2;
    final bottom = top + _trackHeight;
    final travel = size.width - thumbInset * 2;
    final x = thumbInset + travel * (ltr ? value : 1 - value);
    final active = enabled
        ? _colors.primary
        : _colors.onSurface.withValues(alpha: 0.38);
    final inactive = enabled
        ? _colors.secondaryContainer
        : _colors.onSurface.withValues(alpha: 0.12);
    final (leftColor, rightColor) = ltr
        ? (active, inactive)
        : (inactive, active);
    final thumbWidth = _restWidth + (_activeWidth - _restWidth) * activation;
    final leftEnd = x - thumbWidth / 2 - _gap;
    final rightStart = x + thumbWidth / 2 + _gap;
    _paintTrack(
      canvas,
      Rect.fromLTRB(0, top, leftEnd, bottom),
      leftColor,
      roundsLeft: true,
      roundsRight: false,
    );
    _paintTrack(
      canvas,
      Rect.fromLTRB(rightStart, top, size.width, bottom),
      rightColor,
      roundsLeft: false,
      roundsRight: true,
    );
    canvas.drawRSuperellipse(
      RSuperellipse.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(x, size.height / 2),
          width: thumbWidth,
          height: _thumbHeight,
        ),
        const Radius.circular(AppCorner.full),
      ),
      Paint()
        ..color = enabled
            ? _colors.primary
            : _colors.onSurface.withValues(alpha: 0.38),
    );
  }
}

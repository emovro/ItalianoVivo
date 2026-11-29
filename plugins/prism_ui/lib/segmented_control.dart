import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/card_surface.dart';
import 'package:prism_ui/context.dart';
import 'package:prism_ui/liquid_glass.dart';
import 'package:prism_ui/press_surface.dart';
import 'package:prism_ui/shape.dart';
import 'package:prism_ui/surface.dart';
import 'package:prism_ui/typography.dart';

/// A row of choices on a pill, the one picked filled. With the app's glass
/// on, the pill is a pane of it that lights under a press, as a bar's group
/// of buttons is.
class SegmentedControl<T> extends StatefulWidget {
  const SegmentedControl({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
  });

  static const double _height = 44;
  static const double _inset = 4;

  final List<(T, String)> segments;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  State<SegmentedControl<T>> createState() => _SegmentedControlState<T>();
}

class _SegmentedControlState<T> extends State<SegmentedControl<T>> {
  final _pointer = ValueNotifier<int?>(null);

  @override
  void dispose() {
    _pointer.dispose();
    super.dispose();
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_pointer.value == null && event.buttons & kPrimaryButton != 0) {
      _pointer.value = event.pointer;
    }
  }

  void _handlePointerEnd(PointerEvent event) {
    if (event.pointer == _pointer.value) {
      _pointer.value = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final segments = widget.segments;
    final value = widget.value;
    final count = segments.length;
    final index = segments.indexWhere((segment) => segment.$1 == value);
    final track = Padding(
      padding: const EdgeInsets.all(SegmentedControl._inset),
      child: Stack(
        children: [
          if (index >= 0)
            AnimatedAlign(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              alignment: AlignmentDirectional(
                count == 1 ? 0 : index * 2 / (count - 1) - 1,
                0,
              ),
              child: FractionallySizedBox(
                widthFactor: 1 / count,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: colorScheme.primary,
                    shape: AppShape.full,
                  ),
                ),
              ),
            ),
          Row(
            children: [
              for (final (option, label) in segments)
                Expanded(
                  child: PressSurface(
                    fill: const Color(0x00000000),
                    shape: AppShape.full,
                    look: option == value ? PressLook.none : PressLook.ink,
                    ringStandsOff: option == value,
                    selected: option == value,
                    childFills: true,
                    // A null onPressed would unfocus the selected segment.
                    onPressed: option == value
                        ? () {}
                        : () => widget.onChanged(option),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 200),
                        style: AppTextStyle.subheadline
                            .of(context, emphasized: option == value)
                            .copyWith(
                              color: option == value
                                  ? colorScheme.onPrimary
                                  : colorScheme.onSurfaceVariant,
                            ),
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
    if (!LiquidGlassScope.of(context)) {
      return Container(
        height: SegmentedControl._height,
        decoration: ShapeDecoration(
          color: context.raisedSurfaceLevel.colorOf(colorScheme),
          shape: AppShape.full,
        ),
        child: track,
      );
    }
    return SizedBox(
      height: SegmentedControl._height,
      child: Listener(
        onPointerDown: _handlePointerDown,
        onPointerUp: _handlePointerEnd,
        onPointerCancel: _handlePointerEnd,
        child: ValueListenableBuilder(
          valueListenable: _pointer,
          builder: (_, pointer, child) => LiquidGlass(
            style: LiquidGlassStyle.regular(colorScheme),
            pressed: pointer != null,
            child: child,
          ),
          child: track,
        ),
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/theme_data.dart';

const _transitionDuration = Duration(milliseconds: 300);

/// Slides the bottom navigation in and out from below, the layout above
/// growing and shrinking with it.
class AnimatedVisibility extends StatefulWidget {
  final bool visible;
  final Widget child;

  const AnimatedVisibility({
    super.key,
    required this.visible,
    required this.child,
  });

  @override
  State<AnimatedVisibility> createState() => _AnimatedVisibilityState();
}

class _AnimatedVisibilityState extends State<AnimatedVisibility>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _animation;
  late Widget _presentedChild;
  late bool _includeChild;

  @override
  void initState() {
    super.initState();
    _presentedChild = widget.child;
    _includeChild = widget.visible;
    _controller = AnimationController(
      value: widget.visible ? 1 : 0,
      duration: _transitionDuration,
      reverseDuration: _transitionDuration,
      vsync: this,
    )..addStatusListener(_handleAnimationStatus);
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Easing.standardDecelerate,
      reverseCurve: const FlippedCurve(Easing.standardAccelerate),
    );
  }

  @override
  void didUpdateWidget(covariant AnimatedVisibility oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible == oldWidget.visible) {
      if (widget.visible) {
        _presentedChild = widget.child;
      }
      return;
    }
    if (widget.visible) {
      _presentedChild = widget.child;
      _includeChild = true;
      _controller.forward();
      return;
    }
    if (_controller.isDismissed) {
      _includeChild = false;
      return;
    }
    _controller.reverse();
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status != AnimationStatus.dismissed ||
        widget.visible ||
        !_includeChild) {
      return;
    }
    setState(() {
      _includeChild = false;
    });
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleAnimationStatus);
    _animation.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = _includeChild
        ? AnimatedBuilder(
            animation: _animation,
            // Settled, it keeps what paints past its bounds: shadows, a lens.
            builder: (_, child) => ClipRect(
              clipBehavior: _controller.isCompleted ? Clip.none : Clip.hardEdge,
              child: Align(
                alignment: AlignmentDirectional.bottomStart,
                heightFactor: math.max(_animation.value, 0),
                child: child,
              ),
            ),
            child: FadeTransition(
              opacity: _animation,
              child: SlideTransition(
                position: _animation.drive(
                  Tween(begin: const Offset(0, 1), end: Offset.zero),
                ),
                child: _presentedChild,
              ),
            ),
          )
        : const SizedBox.shrink();
    return ExcludeSemantics(
      excluding: !widget.visible,
      child: ExcludeFocus(
        excluding: !widget.visible,
        child: IgnorePointer(ignoring: !widget.visible, child: content),
      ),
    );
  }
}

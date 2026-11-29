import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/scroll_behavior.dart';
import 'package:prism_ui/shape.dart';
import 'package:prism_ui/theme_data.dart';

import 'inherited.dart';

const _restThickness = 6.0;
const _activeThickness = 10.0;
const _crossAxisMargin = 2.0;
const _minThumbLength = 48.0;

// Every band the pointer strays sideways from where it grabbed the thumb
// halves how far the content moves per pixel of thumb travel.
const _scrubBandWidth = 48.0;
const _scrubRates = [1.0, 0.5, 0.25, 0.125];

class Scrollbar extends StatelessWidget {
  final ScrollController? controller;
  final Widget child;

  /// The bar a scroll behavior adds to each scroll view.
  const Scrollbar({super.key, required this.child, required this.controller});

  @override
  Widget build(BuildContext context) {
    final padding = EdgeInsets.only(top: _barClearance(context));
    if (padding == EdgeInsets.zero) {
      return _AppScrollbar(controller: controller, child: child);
    }
    // Scrollbar insets its track by MediaQuery padding, so the inset reaches it
    // through a MediaQuery of its own and the child keeps the original one.
    final mediaQuery = MediaQuery.of(context);
    return MediaQuery(
      data: mediaQuery.copyWith(padding: mediaQuery.padding + padding),
      child: _AppScrollbar(
        controller: controller,
        child: MediaQuery(data: mediaQuery, child: child),
      ),
    );
  }
}

/// What of the floating bar over the scroll view MediaQuery padding leaves to
/// cover: a page's bar pads its body, a bottom sheet's header does not.
double _barClearance(BuildContext context) {
  final overlap = FloatingBarScope.of(context) ?? 0;
  return max(0.0, overlap - MediaQuery.paddingOf(context).top);
}

class _AppScrollbar extends RawScrollbar {
  const _AppScrollbar({required super.child, super.controller})
    : super(
        interactive: true,
        shape: AppShape.full,
        minThumbLength: _minThumbLength,
        crossAxisMargin: _crossAxisMargin,
        fadeDuration: const Duration(milliseconds: 250),
        // Long enough to let go and grab the thumb again before it fades.
        timeToFade: const Duration(milliseconds: 1200),
      );

  @override
  RawScrollbarState<_AppScrollbar> createState() => _AppScrollbarState();
}

class _AppScrollbarState extends RawScrollbarState<_AppScrollbar> {
  late final AnimationController _emphasis;
  late final CurvedAnimation _emphasisCurve;
  late final AnimationController _presence;
  ValueListenable<bool>? _sheetOpen;
  var _hidden = false;
  late ColorScheme _colorScheme;
  late TargetPlatform _platform;
  var _hovered = false;
  var _dragging = false;
  Offset? _scrubOrigin;
  Offset? _scrubLast;
  Offset? _scrubPosition;
  var _scrubRate = 1.0;
  ScrubbableScrollPosition? _scrubbed;

  @override
  void initState() {
    super.initState();
    _emphasis = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    )..addListener(updateScrollbarPainter);
    _emphasisCurve = CurvedAnimation(parent: _emphasis, curve: Curves.easeOut);
    _presence = AnimationController(
      vsync: this,
      duration: widget.fadeDuration,
      value: 1,
    )..addListener(updateScrollbarPainter);
  }

  @override
  void didChangeDependencies() {
    final theme = Theme.of(context);
    _colorScheme = theme.colorScheme;
    _platform = theme.platform;
    super.didChangeDependencies();
    _watchSheet();
  }

  @override
  void didUpdateWidget(_AppScrollbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _watchSheet();
  }

  @override
  void dispose() {
    _endScrub();
    _sheetOpen?.removeListener(_syncSheet);
    _presence.dispose();
    _emphasisCurve.dispose();
    _emphasis.dispose();
    super.dispose();
  }

  @override
  bool get enableGestures => super.enableGestures && !_hidden;

  // A thumb already held keeps its drag, or its scrub would never end.
  bool get _sheetHides => !_dragging && !(_sheetOpen?.value ?? true);

  void _watchSheet() {
    final controller =
        widget.controller ?? PrimaryScrollController.maybeOf(context);
    final sheetOpen = controller is SheetScrollController
        ? controller.sheetOpen
        : null;
    if (sheetOpen == _sheetOpen) {
      return;
    }
    _sheetOpen?.removeListener(_syncSheet);
    _sheetOpen = sheetOpen?..addListener(_syncSheet);
    _hidden = _sheetHides;
    _presence.value = _hidden ? 0 : 1;
  }

  void _syncSheet() {
    final hidden = _sheetHides;
    if (hidden == _hidden) {
      return;
    }
    setState(() => _hidden = hidden);
    if (hidden) {
      _presence.reverse();
    } else {
      _presence.forward();
    }
  }

  void _beginScrub() {
    final controller =
        widget.controller ?? PrimaryScrollController.maybeOf(context);
    if (controller == null || controller.positions.length != 1) {
      return;
    }
    final position = controller.position;
    if (position is ScrubbableScrollPosition) {
      _scrubbed = position..isScrubbing = true;
    }
  }

  void _endScrub() {
    _scrubbed?.isScrubbing = false;
    _scrubbed = null;
  }

  void _syncEmphasis() {
    if (_hovered || _dragging) {
      _emphasis.forward();
    } else {
      _emphasis.reverse();
    }
  }

  double _scrubRateFor(double sidewaysDistance) {
    if (!isTouchPlatform(_platform)) {
      return 1.0;
    }
    final band = (sidewaysDistance / _scrubBandWidth).floor();
    return _scrubRates[band.clamp(0, _scrubRates.length - 1)];
  }

  @override
  void updateScrollbarPainter() {
    super.updateScrollbarPainter();
    final t = _emphasisCurve.value;
    final onSurface = _colorScheme.onSurface;
    final isDark = _colorScheme.brightness == Brightness.dark;
    final color = Color.lerp(
      onSurface.withValues(alpha: isDark ? 0.35 : 0.25),
      onSurface.withValues(alpha: isDark ? 0.65 : 0.5),
      t,
    )!;
    scrollbarPainter
      ..color = color.withValues(alpha: color.a * _presence.value)
      ..thickness = _restThickness + (_activeThickness - _restThickness) * t;
  }

  @override
  void handleThumbPressStart(Offset localPosition) {
    super.handleThumbPressStart(localPosition);
    if (getScrollbarDirection() == null) {
      return;
    }
    _beginScrub();
    _dragging = true;
    _scrubOrigin = localPosition;
    _scrubLast = localPosition;
    _scrubPosition = localPosition;
    _scrubRate = 1.0;
    _syncEmphasis();
    if (isTouchPlatform(_platform)) {
      HapticFeedback.selectionClick();
    }
  }

  // The thumb maps to an absolute offset, so a slowed scrub feeds the base
  // class a virtual pointer that advances by the scaled delta only.
  @override
  void handleThumbPressUpdate(Offset localPosition) {
    final origin = _scrubOrigin;
    final last = _scrubLast;
    final position = _scrubPosition;
    final direction = getScrollbarDirection();
    if (origin == null || last == null || position == null) {
      super.handleThumbPressUpdate(localPosition);
      return;
    }
    final Offset next;
    final double rate;
    switch (direction) {
      case Axis.vertical:
        rate = _scrubRateFor((localPosition.dx - origin.dx).abs());
        next = Offset(
          localPosition.dx,
          position.dy + (localPosition.dy - last.dy) * rate,
        );
      case Axis.horizontal:
        rate = _scrubRateFor((localPosition.dy - origin.dy).abs());
        next = Offset(
          position.dx + (localPosition.dx - last.dx) * rate,
          localPosition.dy,
        );
      case null:
        super.handleThumbPressUpdate(localPosition);
        return;
    }
    _scrubLast = localPosition;
    _scrubPosition = next;
    _scrubRate = rate;
    super.handleThumbPressUpdate(next);
  }

  @override
  void handleThumbPressEnd(Offset localPosition, Velocity velocity) {
    final position = _scrubPosition ?? localPosition;
    final slowed = _scrubRate < 1;
    _dragging = false;
    _scrubOrigin = null;
    _scrubLast = null;
    _scrubPosition = null;
    _scrubRate = 1.0;
    _syncEmphasis();
    // A fling would throw away the precision the slowed scrub just bought.
    super.handleThumbPressEnd(position, slowed ? Velocity.zero : velocity);
    _endScrub();
    _syncSheet();
  }

  @override
  void handleHover(PointerHoverEvent event) {
    super.handleHover(event);
    final hovered = isPointerOverScrollbar(
      event.position,
      event.kind,
      forHover: true,
    );
    if (hovered != _hovered) {
      _hovered = hovered;
      _syncEmphasis();
    }
  }

  @override
  void handleHoverExit(PointerExitEvent event) {
    super.handleHoverExit(event);
    if (_hovered) {
      _hovered = false;
      _syncEmphasis();
    }
  }
}

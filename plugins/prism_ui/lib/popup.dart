import 'dart:async' show Timer, scheduleMicrotask, unawaited;
import 'dart:math' as math;
import 'dart:ui' as ui show Image;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart' show SpringSimulation;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/l10n.dart';
import 'package:prism_ui/card_surface.dart';
import 'package:prism_ui/color.dart';
import 'package:prism_ui/context.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/metrics.dart';
import 'package:prism_ui/motion.dart';
import 'package:prism_ui/press_region.dart';
import 'package:prism_ui/press_surface.dart';
import 'package:prism_ui/shape.dart';
import 'package:prism_ui/surface.dart';
import 'package:prism_ui/theme_data.dart';
import 'package:prism_ui/typography.dart';

import 'goo.dart';
import 'liquid_glass.dart';
import 'navigation_dock.dart' show ElasticPress, ElasticPressHandle;
import 'text.dart';

typedef PopupAnchorResolver = Rect? Function();

typedef PopupOpen = void Function();

enum PopupPlacement { overAnchorEnd, belowPoint }

const _screenMargin = 16.0;

const _anchorOverlap = 8.0;

const _avoidGap = 8.0;

const _cardInset = 8.0;

const _itemRadius = AppCorner.md;

const _cardRadius = _itemRadius + _cardInset;

const _itemIconSize = 20.0;
const _checkSize = 16.0;

const _itemPadding = EdgeInsets.symmetric(horizontal: 12, vertical: 12);

const _itemArrowPadding = EdgeInsets.only(
  left: 12,
  top: 12,
  bottom: 12,
  right: 8,
);

const _maxContentBlur = 8.0;

const _overshootPerLongestSide = 0.1;

const _openDuration = Duration(milliseconds: 450);

const _dismissDuration = Duration(milliseconds: 500);

const _shrinkDuration = Duration(milliseconds: 200);

/// How far a popup with no control to return into shrinks toward its anchor
/// as it fades, as an iOS context menu does.
const _dismissScale = 0.8;

final _openSeconds = secondsOf(_openDuration);

final _dismissSeconds = secondsOf(_dismissDuration);

// iOS 27 returns a menu into its button as one drop of glass: the platter
// dips away, then shrinks into the button, which re-forms out of a droplet
// and rises past its place. iOS lays a menu over its button; one here opens
// beside it, so it dips half as far, or the two would part.
final _droplet = SpringSimulation(dropletSpring, 0, 1, 0);
const _dropletBlend = 28.0;
const _dropletContentOut = 0.1;
const _dropletGlyphIn = 0.47;
const _dropletGlyphCurve = Cubic(0.25, 0.1, 0.25, 1);

// Inside the button by then, the platter stops swelling it and the glass eases
// back to the button's, so the last frame is the button itself.
const _dropletAbsorbed = Interval(0.6, 0.9, curve: Curves.easeInOut);

// As measured on iOS 27: one spring
// opens the menu, a later one squares off its capsule corners.
final _open = SpringSimulation(
  SpringDescription.withDampingRatio(mass: 1, stiffness: 400, ratio: 0.754),
  0,
  1,
  0,
);
final _corners = SpringSimulation(
  SpringDescription.withDampingRatio(mass: 1, stiffness: 324, ratio: 0.75),
  1,
  0,
  0,
);
const _cornersDelay = 0.07;
const _cornersReachPerWidth = 0.48;
const _openContentBlur = 4.0;
const _openBlurBump = 1.9;
const _unseenBlur = 0.1;
const _platterInControl = 0.41;
const _dropletShare = 0.25;
const _rimDepth = 8.0;
const _glyphUnderAt = 0.25;

class AnchoredPopupRoute<T> extends PopupRoute<T> {
  AnchoredPopupRoute({
    required this.builder,
    required this.anchorOf,
    required this.barrierLabel,
    this.placement = PopupPlacement.overAnchorEnd,
    this.elevated = false,
    this.sourceColor = Colors.transparent,
    this.sourceImage,
    this.modal = true,
    this.avoid,
  }) : super(requestFocus: modal ? null : false);

  final WidgetBuilder builder;

  /// Resolves the rect of the control the popup grows out of.
  final PopupAnchorResolver anchorOf;
  final PopupPlacement placement;

  /// Whether the popup opens from a sheet's [ElevatedSurfaceTheme], which
  /// lies below the navigator the popup is pushed on.
  final bool elevated;

  /// The background of the source control, which the platter starts from.
  final Color sourceColor;

  /// A snapshot of the source control, drawn inside the platter while the
  /// control itself is hidden; null while it is still being taken.
  final ValueListenable<ui.Image?>? sourceImage;

  /// Off, focus stays on the page and touches outside pass through to it.
  final bool modal;

  /// A rect the popup keeps clear of when there is room above or below it.
  final Rect? avoid;

  @override
  final String? barrierLabel;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => _openDuration;

  @override
  Duration get reverseTransitionDuration =>
      sourceImage == null ? _shrinkDuration : _dismissDuration;

  // A controller reverses over the share of its duration it had run, so a
  // popup closed while opening would rush the return its morph times in full.
  @override
  bool didPop(T? result) {
    final controller = this.controller!;
    controller.reverseDuration =
        reverseTransitionDuration * (1 / math.max(controller.value, 1e-3));
    return super.didPop(result);
  }

  /// Whether the platter shows rather than the cards, which on glass stand
  /// bare meanwhile so that one pane, the platter's, bends what lies behind.
  final _platter = ValueNotifier<bool>(true);

  final _pin = _PopupPin();

  final _press = _CarriedPress();

  @override
  void install() {
    super.install();
    animation!
      ..addListener(_updatePlatter)
      ..addStatusListener(_handleStatusChanged);
  }

  void _handleStatusChanged(AnimationStatus _) => _updatePlatter();

  void _updatePlatter() {
    final animation = this.animation!;
    // A popup with a control to return into does so on the platter; one
    // without dissolves as it stood when it began to close.
    if (animation.status == AnimationStatus.reverse) {
      if (sourceImage != null) {
        _platter.value = true;
      }
      return;
    }
    _platter.value = !animation.isCompleted;
  }

  @override
  void dispose() {
    animation
      ?..removeListener(_updatePlatter)
      ..removeStatusListener(_handleStatusChanged);
    _platter.dispose();
    super.dispose();
  }

  void _handleDismiss() {
    if (isCurrent) {
      navigator?.pop();
    }
  }

  /// A popup that returns into its control runs a picked item once landed,
  /// so nothing the item rebuilds changes under the returning platter.
  void _runPicked(VoidCallback action) {
    if (sourceImage == null) {
      action();
      return;
    }
    unawaited(completed.whenComplete(action));
  }

  @override
  Widget buildModalBarrier() {
    return modal ? super.buildModalBarrier() : const SizedBox.shrink();
  }

  Widget _buildDismissLayer() {
    if (modal) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: _handleDismiss,
      );
    }
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _handleDismiss(),
      onPointerPanZoomStart: (_) => _handleDismiss(),
      onPointerSignal: (_) => _handleDismiss(),
    );
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return SurfaceScope(
      level: SurfaceLevel.floatingOf(context.colorScheme),
      child: _PopupScope(
        platter: _platter,
        press: _press,
        runPicked: _runPicked,
        child: builder(context),
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (elevated) {
      return ElevatedSurfaceTheme(
        child: Builder(
          builder: (context) => _buildPopup(context, animation, child),
        ),
      );
    }
    return _buildPopup(context, animation, child);
  }

  Widget _buildPopup(
    BuildContext context,
    Animation<double> animation,
    Widget child,
  ) {
    final colorScheme = context.colorScheme;
    final glass = LiquidGlassScope.of(context);
    return Stack(
      children: [
        Positioned.fill(child: _buildDismissLayer()),
        _PopupAnchorTracker(
          anchorOf: anchorOf,
          builder: (anchor, safeInsets, child) => CustomSingleChildLayout(
            delegate: _PopupLayoutDelegate(
              anchor: anchor,
              safeInsets: safeInsets,
              placement: placement,
              avoid: avoid,
              pin: _pin,
            ),
            child: _PopupMorph(
              anchor: anchor,
              animation: animation,
              platter: _platter,
              sourceColor: sourceColor,
              sourceImage: sourceImage,
              surfaceColor: SurfaceLevel.floatingOf(
                colorScheme,
              ).colorOf(colorScheme),
              shadows: menuShadows(colorScheme),
              glass: glass
                  ? (
                      from: LiquidGlassStyle.regular(colorScheme),
                      to: LiquidGlassStyle.menu(colorScheme),
                      rim: LiquidGlassRim.menu(colorScheme),
                      coarse:
                          LiquidGlassScope.qualityOf(context) ==
                          LiquidGlassQuality.standard,
                    )
                  : null,
              child: child,
            ),
          ),
          child: child,
        ),
      ],
    );
  }
}

typedef _PlatterGlass = ({
  LiquidGlassStyle from,
  LiquidGlassStyle to,
  LiquidGlassRim rim,
  bool coarse,
});

/// The press that opened a popup on its control's pointer down. Its events
/// keep reaching the control, which hands them on for the menu to follow.
class _CarriedPress {
  ValueSetter<Offset>? onMove;
  ValueSetter<Offset>? onRelease;
  VoidCallback? onCancel;
}

class _PopupScope extends InheritedWidget {
  const _PopupScope({
    required this.platter,
    required this.press,
    required this.runPicked,
    required super.child,
  });

  final ValueListenable<bool> platter;
  final _CarriedPress press;
  final ValueSetter<VoidCallback> runPicked;

  static _PopupScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PopupScope>();

  @override
  bool updateShouldNotify(_PopupScope oldWidget) =>
      platter != oldWidget.platter ||
      press != oldWidget.press ||
      runPicked != oldWidget.runPicked;
}

class _PopupMorph extends SingleChildRenderObjectWidget {
  const _PopupMorph({
    required this.anchor,
    required this.animation,
    required this.platter,
    required this.sourceColor,
    required this.sourceImage,
    required this.surfaceColor,
    required this.shadows,
    required this.glass,
    super.child,
  });

  final Rect anchor;
  final Animation<double> animation;
  final ValueListenable<bool> platter;
  final Color sourceColor;
  final ValueListenable<ui.Image?>? sourceImage;
  final Color surfaceColor;
  final List<BoxShadow> shadows;

  /// The platter's glass as it leaves the anchor and as it lands on the card,
  /// or null for a [surfaceColor] fill.
  final _PlatterGlass? glass;

  @override
  _RenderPopupMorph createRenderObject(BuildContext context) {
    return _RenderPopupMorph(
      anchor: anchor,
      animation: animation,
      platter: platter,
      sourceColor: sourceColor,
      sourceImage: sourceImage,
      surfaceColor: surfaceColor,
      shadows: shadows,
      glass: glass,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPopupMorph renderObject,
  ) {
    renderObject
      ..anchor = anchor
      ..animation = animation
      ..platter = platter
      ..sourceColor = sourceColor
      ..sourceImage = sourceImage
      ..surfaceColor = surfaceColor
      ..shadows = shadows
      ..glass = glass;
  }
}

typedef _MorphFrame = ({double time, bool platter});

typedef _Opening = ({
  Rect platter,
  double radius,
  Rect? droplet,
  double progress,
});

/// Grows the popup out of its anchor the way iOS 27 menus leave their button,
/// and returns it into its control, as one drop of glass with it, the content
/// blurring out first; with no control to return into, the popup shrinks
/// toward its anchor as it fades.
class _RenderPopupMorph extends RenderProxyBox {
  _RenderPopupMorph({
    required Rect anchor,
    required Animation<double> animation,
    required ValueListenable<bool> platter,
    required Color sourceColor,
    required ValueListenable<ui.Image?>? sourceImage,
    required Color surfaceColor,
    required List<BoxShadow> shadows,
    required _PlatterGlass? glass,
  }) : _anchor = anchor,
       _animation = animation,
       _platter = platter,
       _sourceColor = sourceColor,
       _sourceImage = sourceImage,
       _surfaceColor = surfaceColor,
       _shadows = shadows,
       _glass = glass;

  late final _pane = LiquidGlassPane(markNeedsPaint);

  Rect _anchor;

  set anchor(Rect value) {
    if (value == _anchor) {
      return;
    }
    _anchor = value;
    markNeedsPaint();
  }

  Animation<double> _animation;

  set animation(Animation<double> value) {
    if (value == _animation) {
      return;
    }
    if (attached) {
      _animation
        ..removeListener(markNeedsPaint)
        ..removeStatusListener(_handleStatusChanged);
      value
        ..addListener(markNeedsPaint)
        ..addStatusListener(_handleStatusChanged);
    }
    _animation = value;
    markNeedsPaint();
  }

  _MorphFrame? _closingFrame;
  double _closingFrom = 1;

  void _handleStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.reverse) {
      return;
    }
    _closingFrom = _animation.value;
    _closingFrame = _frame();
  }

  /// Where the opening stands, or null once it has settled.
  _MorphFrame? _frame() {
    if (_animation.value >= 1) {
      return null;
    }
    return (time: _animation.value * _openSeconds, platter: _platter.value);
  }

  ValueListenable<bool> _platter;

  set platter(ValueListenable<bool> value) {
    if (value == _platter) {
      return;
    }
    if (attached) {
      _platter.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _platter = value;
    markNeedsPaint();
  }

  Color _sourceColor;

  set sourceColor(Color value) {
    if (value == _sourceColor) {
      return;
    }
    _sourceColor = value;
    markNeedsPaint();
  }

  ValueListenable<ui.Image?>? _sourceImage;

  set sourceImage(ValueListenable<ui.Image?>? value) {
    if (value == _sourceImage) {
      return;
    }
    if (attached) {
      _sourceImage?.removeListener(markNeedsPaint);
      value?.addListener(markNeedsPaint);
    }
    _sourceImage = value;
    markNeedsPaint();
  }

  Color _surfaceColor;

  set surfaceColor(Color value) {
    if (value == _surfaceColor) {
      return;
    }
    _surfaceColor = value;
    markNeedsPaint();
  }

  List<BoxShadow> _shadows;

  set shadows(List<BoxShadow> value) {
    if (listEquals(value, _shadows)) {
      return;
    }
    _shadows = value;
    markNeedsPaint();
  }

  _PlatterGlass? _glass;

  set glass(_PlatterGlass? value) {
    if (value == _glass) {
      return;
    }
    _glass = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _animation
      ..addListener(markNeedsPaint)
      ..addStatusListener(_handleStatusChanged);
    _platter.addListener(markNeedsPaint);
    _sourceImage?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _animation
      ..removeListener(markNeedsPaint)
      ..removeStatusListener(_handleStatusChanged);
    _platter.removeListener(markNeedsPaint);
    _sourceImage?.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _pane.dispose();
    super.dispose();
  }

  @override
  bool get alwaysNeedsCompositing => child != null;

  /// The anchor in this box's coordinates; it comes in those of the layout
  /// box that places this one.
  Rect get _localAnchor =>
      _anchor.shift(-(parentData! as BoxParentData).offset);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      return;
    }
    if (_animation.status != AnimationStatus.reverse) {
      _paintFrame(context, offset, _frame());
      return;
    }
    final frame = _closingFrame;
    final from = _closingFrom;
    final dismissal = from <= 0
        ? 1.0
        : (1 - _animation.value / from).clamp(0.0, 1.0);
    if (_sourceImage != null) {
      _paintReturn(context, offset, frame, dismissal * _dismissSeconds);
      return;
    }
    final shrink = Curves.easeOut.transform(dismissal);
    final scale = lerpDouble(1, _dismissScale, shrink)!;
    final anchor = _localAnchor.center;
    final origin = Offset(
      anchor.dx.clamp(0.0, size.width),
      anchor.dy.clamp(0.0, size.height),
    );
    final transform = Matrix4.translationValues(origin.dx, origin.dy, 0)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-origin.dx, -origin.dy, 0, 1);
    context.pushTransform(
      needsCompositing,
      offset,
      transform,
      (context, offset) => LiquidGlassFade.push(
        context,
        offset,
        Color.getAlphaFromOpacity(1 - shrink),
        (context, offset) => _paintFrame(context, offset, frame),
      ),
    );
  }

  _Opening _openingOf(double time, Rect card) {
    final anchor = _localAnchor;
    final progress = _open.x(time);
    final scale = lerpDouble(
      _platterInControl * anchor.shortestSide / card.width,
      1,
      progress,
    )!;
    final height = lerpDouble(card.width, card.height, progress)!;
    final toCard = card.center.dy - anchor.center.dy;
    final distance = toCard.abs();
    final dip = _sourceImage == null
        ? 0.0
        : toCard.sign *
              (math.min(1.0, distance / 30) * 23 + 0.124 * distance) *
              riseAndFall(time, 0.098, 3.3);
    final beyond = beyondRound(anchor) * (1 - progress).clamp(0.0, 1.0);
    final platter = Rect.fromCenter(
      center:
          Offset.lerp(anchor.center, card.center, progress)! + Offset(0, dip),
      width: math.max(0.0, card.width * scale + beyond.width),
      height: math.max(0.0, height * scale + beyond.height),
    );
    final corners =
        _cardRadius +
        card.width *
            _cornersReachPerWidth *
            _corners.x(math.max(0.0, time - _cornersDelay));
    Rect? droplet;
    if (_sourceImage != null) {
      final extent = anchor.size * lerpDouble(1, _dropletShare, progress)!;
      final inner = card.deflate(
        anchor.longestSide * _dropletShare / 2 + _dropletBlend + _rimDepth,
      );
      final sunk = Offset.lerp(anchor.center, card.center, _dropletShare)!;
      final target = inner.isEmpty
          ? card.center
          : Offset(
              sunk.dx.clamp(inner.left, inner.right),
              sunk.dy.clamp(inner.top, inner.bottom),
            );
      droplet = Rect.fromCenter(
        center: Offset.lerp(anchor.center, target, progress)!,
        width: extent.width,
        height: extent.height,
      );
    }
    return (
      platter: platter,
      radius: math.max(0.0, math.min(height / 2, corners) * scale),
      droplet: droplet,
      progress: progress,
    );
  }

  void _paintFrame(PaintingContext context, Offset offset, _MorphFrame? frame) {
    final child = this.child!;
    if (frame == null || size.isEmpty) {
      _pane.clear();
      context.paintChild(child, offset);
      return;
    }
    final bounds = Offset.zero & size;
    final (:platter, :radius, :droplet, :progress) = _openingOf(
      frame.time,
      bounds,
    );
    final sourceImage = _sourceImage;
    final image = sourceImage?.value;
    // The source control stays visible until its snapshot exists, so the
    // platter would only cover it.
    if (sourceImage != null && image == null) {
      return;
    }
    final content = _contentTransform(platter, platter.width / size.width);
    // The card paints the same surface and shadow as the platter, so once a
    // sub menu leaves the root's bounds, the platter steps aside instead of
    // clipping the levels until the springs settle.
    if (!frame.platter) {
      _pane.clear();
      context.pushTransform(
        needsCompositing,
        offset,
        content,
        (context, offset) => context.paintChild(child, offset),
      );
      return;
    }
    final glass = _glass;
    final settled = progress.clamp(0.0, 1.0);
    final clip = AppShape.all(radius).getOuterPath(platter);
    final depth = droplet == null
        ? _rimDepth
        : gooPairDepth(platter, radius, droplet, _dropletBlend);
    final merged = depth >= 0;
    final outline = merged
        ? clip
        : gooPairOutline(
            platter,
            radius,
            droplet!,
            _dropletBlend,
            coarse: glass?.coarse ?? false,
          );
    final rim = merged
        ? glass?.rim.scale(settled * math.min(1.0, depth / _rimDepth))
        : null;
    final path = outline.shift(offset);
    if (glass != null) {
      final shape = outline.getBounds();
      // Frosted as the card and shadowed after, so one capture serves the morph.
      _pane.paint(
        context,
        (merged ? platter : shape).shift(offset),
        shape: merged
            ? LiquidGlassCorners.circular(radius)
            : LiquidGlassGoo(
                outline.shift(-shape.topLeft),
                [platter.shift(-shape.topLeft), droplet!.shift(-shape.topLeft)],
                const [_dropletBlend],
                firstRadius: math.max(radius, 1e-3),
              ),
        style: LiquidGlassStyle.lerp(
          glass.from,
          glass.to,
          settled,
        ).copyWith(blur: glass.to.blur),
        hold: bounds
            .expandToInclude(_localAnchor)
            .inflate(size.longestSide * _overshootPerLongestSide)
            .shift(offset),
        rim: rim,
      );
    }
    paintShadowsOutside(
      context.canvas,
      _shadows,
      path,
      platter.shift(offset),
      radius,
      settled,
    );
    final Color fill;
    if (glass == null) {
      fill = Color.lerp(_sourceColor, _surfaceColor, settled)!;
    } else {
      fill = _sourceColor.withValues(alpha: _sourceColor.a * (1 - settled));
    }
    context.canvas.drawPath(path, Paint()..color = fill);
    rim?.paintLine(context.canvas, platter.shift(offset), radius);
    if (image != null && droplet != null) {
      final under = math.min(1.0, settled / _glyphUnderAt);
      _paintSource(
        context.canvas,
        image,
        droplet.shift(offset),
        1 - under,
        blur: _openContentBlur * under,
      );
    }
    if (settled > 0) {
      context.pushClipPath(
        needsCompositing,
        offset,
        bounds,
        clip,
        (context, offset) => _paintContent(
          context,
          offset,
          settled,
          math.sqrt(
            math.pow(_openContentBlur * (1 - settled), 2) +
                math.pow(
                  _openBlurBump * riseAndFall(frame.time, 0.069, 2.1),
                  2,
                ),
          ),
          content,
        ),
      );
    }
  }

  /// The return into the control [time] seconds on, from [start] or the card.
  void _paintReturn(
    PaintingContext context,
    Offset offset,
    _MorphFrame? start,
    double time,
  ) {
    final image = _sourceImage!.value;
    if (image == null) {
      return;
    }
    final anchor = _localAnchor;
    final bounds = Offset.zero & size;
    final card = bounds;
    if (card.isEmpty) {
      _pane.clear();
      return;
    }
    final opening = start == null ? null : _openingOf(start.time, card);
    final from = opening?.platter ?? card;
    final fromRadius = opening?.radius ?? _cardRadius;
    final fromDroplet =
        opening?.droplet ??
        Rect.fromCenter(
          center: Offset.lerp(anchor.center, from.center, _dropletShare)!,
          width: anchor.width * _dropletShare,
          height: anchor.height * _dropletShare,
        );
    // The springs still ring a little when the route ends; ease that out so
    // the control takes over exactly where the droplet lands.
    final ringing =
        1 - Curves.easeIn.transform(((time - 0.4) / 0.1).clamp(0.0, 1.0));
    final progress = 1 + (_droplet.x(time) - 1) * ringing;
    final toCard = from.center.dy - anchor.center.dy;
    final away = toCard.sign;
    final dip =
        math.min(0.21 * toCard.abs(), 22.0) * riseAndFall(time, 0.072, 2.4);
    final lift =
        math.min(0.25 * toCard.abs(), 19.0) * riseAndFall(time, 0.176, 4.9);
    final scale = lerpDouble(
      1,
      _platterInControl *
          anchor.shortestSide /
          math.max(from.width, from.height),
      progress,
    )!;
    final beyond = beyondRound(anchor) * progress.clamp(0.0, 1.0);
    final platter = Rect.fromCenter(
      center:
          Offset.lerp(from.center, anchor.center, progress)! +
          Offset(0, away * dip * ringing),
      width: math.max(0.0, from.width * scale + beyond.width),
      height: math.max(
        0.0,
        lerpDouble(from.height, from.width, progress)! * scale + beyond.height,
      ),
    );
    final platterRadius = math.max(
      0.0,
      lerpDouble(fromRadius, from.width / 2, progress)! * scale,
    );
    final droplet = Rect.fromCenter(
      center:
          Offset.lerp(fromDroplet.center, anchor.center, progress)! -
          Offset(0, away * lift * ringing),
      width: lerpDouble(fromDroplet.width, anchor.width, progress)!,
      height: lerpDouble(fromDroplet.height, anchor.height, progress)!,
    );
    final absorbed = _dropletAbsorbed.transform(
      (time / _dismissSeconds).clamp(0.0, 1.0),
    );
    final blend = _dropletBlend * math.min(1.0, time / 0.05) * (1 - absorbed);
    final glass = _glass;
    final outline = gooPairOutline(
      platter,
      platterRadius,
      droplet,
      blend,
      coarse: glass?.coarse ?? false,
    );
    final shape = outline.getBounds();
    final reveal =
        (opening?.progress.clamp(0.0, 1.0) ?? 1) *
        (1 -
            Curves.easeOut.transform(
              (time / _dropletContentOut).clamp(0.0, 1.0),
            ));
    final remaining = (1 - progress).clamp(0.0, 1.0);
    final path = outline.shift(offset);
    if (glass != null) {
      _pane.paint(
        context,
        shape.shift(offset),
        shape: LiquidGlassGoo(
          outline.shift(-shape.topLeft),
          [platter.shift(-shape.topLeft), droplet.shift(-shape.topLeft)],
          [blend],
          firstRadius: math.max(platterRadius, 1e-3),
        ),
        style: LiquidGlassStyle.lerp(
          glass.from,
          glass.to,
          remaining,
        ).copyWith(blur: lerpDouble(glass.to.blur, glass.from.blur, absorbed)),
        hold: bounds
            .expandToInclude(from)
            .expandToInclude(anchor.inflate(anchor.longestSide))
            .inflate(size.longestSide * _overshootPerLongestSide)
            .shift(offset),
        holdFrost: absorbed > 0 ? glass.from.blur : null,
      );
    }
    // Returning cards keep their own shadow as they fade into the platter's,
    // which fills under them from the start so the page does not show
    // through; on glass they stand bare and the platter holds throughout.
    paintShadowsOutside(
      context.canvas,
      _shadows,
      path,
      platter.shift(offset),
      platterRadius,
      remaining * (glass == null ? 1 - reveal : 1.0),
    );
    final Color fill;
    if (glass == null) {
      fill = Color.lerp(_surfaceColor, _sourceColor, progress)!;
    } else {
      fill = _sourceColor.withValues(alpha: _sourceColor.a * (1 - remaining));
    }
    context.canvas.drawPath(path, Paint()..color = fill);
    _paintSource(
      context.canvas,
      image,
      droplet.shift(offset),
      lerpDouble(
        0.2,
        1,
        _dropletGlyphCurve.transform((time / _dropletGlyphIn).clamp(0.0, 1.0)),
      )!,
    );
    if (reveal > 0 && !size.isEmpty) {
      _paintContent(
        context,
        offset,
        reveal,
        _maxContentBlur * (1 - reveal),
        _contentTransform(
          platter,
          math.min(platter.width / card.width, platter.height / card.height),
          content: card,
        ),
      );
    }
  }

  void _paintSource(
    Canvas canvas,
    ui.Image image,
    Rect rect,
    double opacity, {
    double blur = 0,
  }) {
    if (Color.getAlphaFromOpacity(opacity) == 0) {
      return;
    }
    // [rect] is where the control itself goes; its snapshot takes in
    // [_sourceOverflow] round it, drawn at the scale [rect] draws the control.
    final control = _localAnchor;
    final scaleX = control.width <= 0 ? 1.0 : rect.width / control.width;
    final scaleY = control.height <= 0 ? 1.0 : rect.height / control.height;
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTRB(
        rect.left - _sourceOverflow * scaleX,
        rect.top - _sourceOverflow * scaleY,
        rect.right + _sourceOverflow * scaleX,
        rect.bottom + _sourceOverflow * scaleY,
      ),
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, opacity)
        ..filterQuality = FilterQuality.medium
        ..imageFilter = blur > 0
            ? ImageFilter.blur(sigmaX: blur, sigmaY: blur)
            : null,
    );
  }

  void _paintContent(
    PaintingContext context,
    Offset offset,
    double reveal,
    double blur,
    Matrix4 transform,
  ) {
    void paintChild(PaintingContext context, Offset offset) =>
        context.pushTransform(
          needsCompositing,
          offset,
          transform,
          (context, offset) => context.paintChild(child!, offset),
        );
    void paintBlurred(PaintingContext context, Offset offset) {
      if (blur < _unseenBlur) {
        paintChild(context, offset);
        return;
      }
      context.pushLayer(
        ImageFilterLayer(
          imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        ),
        paintChild,
        offset,
      );
    }

    final alpha = Color.getAlphaFromOpacity(reveal);
    if (alpha == 255) {
      paintBlurred(context, offset);
      return;
    }
    context.pushOpacity(offset, alpha, paintBlurred);
  }

  Matrix4 _contentTransform(Rect rect, double scale, {Rect? content}) {
    final source = content ?? Offset.zero & size;
    return Matrix4.translationValues(rect.center.dx, rect.center.dy, 0)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-source.center.dx, -source.center.dy, 0, 1);
  }
}

class _PopupAnchorTracker extends StatefulWidget {
  const _PopupAnchorTracker({
    required this.anchorOf,
    required this.builder,
    required this.child,
  });

  final PopupAnchorResolver anchorOf;
  final Widget Function(Rect anchor, EdgeInsets safeInsets, Widget child)
  builder;
  final Widget child;

  @override
  State<_PopupAnchorTracker> createState() => _PopupAnchorTrackerState();
}

class _PopupAnchorTrackerState extends State<_PopupAnchorTracker> {
  Rect? _anchor;
  bool _syncScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleSync();
  }

  void _scheduleSync() {
    if (_syncScheduled) {
      return;
    }
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted) {
        return;
      }
      final anchor = widget.anchorOf();
      if (anchor == null || anchor == _anchor) {
        return;
      }
      setState(() {
        _anchor = anchor;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final anchor = _anchor ??= widget.anchorOf() ?? Rect.zero;
    // padding already gives up the part of the bottom inset the keyboard
    // covers, so the sum keeps clear of the taller of the two.
    return widget.builder(
      anchor,
      mediaQuery.padding + mediaQuery.viewInsets,
      widget.child,
    );
  }
}

class _PopupLayoutDelegate extends SingleChildLayoutDelegate {
  const _PopupLayoutDelegate({
    required this.anchor,
    required this.safeInsets,
    required this.placement,
    required this.pin,
    this.avoid,
  });

  final Rect anchor;
  final EdgeInsets safeInsets;
  final PopupPlacement placement;
  final Rect? avoid;
  final _PopupPin pin;

  EdgeInsets get _insets => safeInsets + const EdgeInsets.all(_screenMargin);

  @override
  Size getSize(BoxConstraints constraints) => constraints.biggest;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final insets = _insets;
    return BoxConstraints.loose(
      Size(
        math.max(0.0, constraints.maxWidth - insets.horizontal),
        math.max(0.0, constraints.maxHeight - insets.vertical),
      ),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final insets = _insets;
    final maxX = size.width - insets.right - childSize.width;
    final maxY = size.height - insets.bottom - childSize.height;
    final pinned = pin.topRightFor(this, size);
    final (x, y) = pinned != null
        ? (pinned.dx - childSize.width, pinned.dy)
        : switch (placement) {
            PopupPlacement.overAnchorEnd => (
              anchor.right - childSize.width,
              anchor.top - _anchorOverlap,
            ),
            PopupPlacement.belowPoint => (
              anchor.left,
              _yBelowPoint(childSize.height, insets.top, maxY),
            ),
          };
    final minY = placement == PopupPlacement.belowPoint
        ? insets.top
        : math.max(safeInsets.top, math.min(insets.top, y));
    final position = Offset(
      x.clamp(insets.left, math.max(insets.left, maxX)),
      y.clamp(minY, math.max(minY, maxY)),
    );
    if (pinned == null) {
      pin.hold(this, size, position.translate(childSize.width, 0));
    }
    return position;
  }

  double _yBelowPoint(double height, double minY, double maxY) {
    final avoid = this.avoid;
    if (avoid != null) {
      final above = avoid.top - _avoidGap - height;
      if (above >= minY) {
        return above;
      }
      final below = avoid.bottom + _avoidGap;
      if (below <= maxY) {
        return below;
      }
    }
    if (anchor.bottom > maxY && anchor.top - height >= minY) {
      return anchor.top - height;
    }
    return anchor.bottom;
  }

  bool _placesLike(_PopupLayoutDelegate other) {
    return other.anchor == anchor &&
        other.safeInsets == safeInsets &&
        other.placement == placement &&
        other.avoid == avoid;
  }

  @override
  bool shouldRelayout(_PopupLayoutDelegate oldDelegate) {
    return !_placesLike(oldDelegate) || oldDelegate.pin != pin;
  }
}

/// Keeps the top right corner the menu levels stack from while a sub menu
/// unfolds, so the card neither slides nor flips around what it avoids.
class _PopupPin {
  _PopupLayoutDelegate? _placement;
  Size _size = Size.zero;
  Offset _topRight = Offset.zero;

  Offset? topRightFor(_PopupLayoutDelegate placement, Size size) {
    final held = _placement;
    if (held == null || size != _size || !held._placesLike(placement)) {
      return null;
    }
    return _topRight;
  }

  void hold(_PopupLayoutDelegate placement, Size size, Offset topRight) {
    _placement = placement;
    _size = size;
    _topRight = topRight;
  }
}

/// Opens a popup out of the button [targetBuilder] builds. A press on the
/// button opens it at once, as iOS menus do, so the finger can slide on into
/// the menu and let go on an item.
class PopupAnchor extends StatefulWidget {
  const PopupAnchor({
    super.key,
    required this.targetBuilder,
    required this.popupBuilder,
  });

  final Widget Function(PopupOpen open) targetBuilder;

  final WidgetBuilder popupBuilder;

  @override
  State<PopupAnchor> createState() => _PopupAnchorState();
}

class _PopupAnchorState extends State<PopupAnchor> {
  final _sourceKey = GlobalKey();
  final _sourceHidden = ValueNotifier<bool>(false);
  AnchoredPopupRoute<void>? _route;
  int? _pointer;
  Offset _pressOrigin = Offset.zero;
  bool _pressMoved = false;

  @override
  void dispose() {
    _sourceHidden.dispose();
    super.dispose();
  }

  Rect? _sourceRect() {
    if (!mounted) {
      return null;
    }
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.attached || !renderBox.hasSize) {
      return null;
    }
    final navigatorBox =
        Navigator.maybeOf(context)?.context.findRenderObject() as RenderBox?;
    final origin = renderBox.localToGlobal(Offset.zero, ancestor: navigatorBox);
    return origin & renderBox.size;
  }

  Color _sourceColor() {
    Color? color;
    void visit(Element element) {
      if (color != null) {
        return;
      }
      switch (element.widget) {
        case final CardSurface surface:
          color = surface.fill;
          return;
        case final Surface surface:
          color = surface.color ?? Colors.transparent;
          return;
      }
      element.visitChildren(visit);
    }

    context.visitChildElements(visit);
    final resolved = color;
    if (resolved != null && resolved.a > 0) {
      return resolved;
    }
    if (LiquidGlassScope.of(context)) {
      return Colors.transparent;
    }
    final colorScheme = context.colorScheme;
    return SurfaceLevel.floatingOf(colorScheme).colorOf(colorScheme);
  }

  void _captureSource(
    AnchoredPopupRoute<void> route,
    ValueNotifier<ui.Image?> snapshot,
  ) {
    if (!mounted || !route.isActive) {
      return;
    }
    final boundary = _sourceKey.currentContext?.findRenderObject();
    if (boundary is! _RenderSourceBoundary || !boundary.hasSize) {
      return;
    }
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    snapshot.value = LiquidGlass.withoutPanes(
      () => boundary.snapshot(pixelRatio),
    );
    _sourceHidden.value = true;
  }

  /// Whether the button takes taps, as the first pressable in it tells.
  bool _targetEnabled() {
    bool? enabled;
    void visit(Element element) {
      if (enabled != null) {
        return;
      }
      switch (element.widget) {
        case final PressSurface surface:
          enabled = surface.onPressed != null;
          return;
        case final PressRegion region:
          enabled = region.onTap != null;
          return;
      }
      element.visitChildren(visit);
    }

    context.visitChildElements(visit);
    return enabled ?? false;
  }

  bool _canOpen() => _pointer == null && _route == null && _targetEnabled();

  void _handlePress(PointerDownEvent event) {
    _pointer = event.pointer;
    _pressOrigin = event.position;
    _pressMoved = false;
    _releaseFromNavigator(event.pointer);
    _open();
    // A press around the button may hear this down after the box does.
    scheduleMicrotask(() {
      if (mounted) {
        ElasticPress.maybeOf(context)?.release();
      }
    });
  }

  // A navigator cancels the presses it tracks as it navigates (flutter#4770).
  void _releaseFromNavigator(int pointer) {
    final listener = Navigator.maybeOf(context)?.context.findRenderObject();
    if (listener is RenderPointerListener) {
      listener.onPointerCancel?.call(PointerCancelEvent(pointer: pointer));
    }
  }

  // The popup covers the button, so a press let go where it went down leaves
  // the popup open rather than picking what now lies under it.
  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _pointer) {
      return;
    }
    final slop = computeHitSlop(
      event.kind,
      MediaQuery.maybeGestureSettingsOf(context),
    );
    _pressMoved =
        _pressMoved || (event.position - _pressOrigin).distance > slop;
    if (_pressMoved) {
      _route?._press.onMove?.call(event.position);
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _pointer) {
      return;
    }
    _pointer = null;
    if (_pressMoved) {
      _route?._press.onRelease?.call(event.position);
    }
  }

  void _handlePressCancel() {
    if (_pointer == null) {
      return;
    }
    _pointer = null;
    _route?._press.onCancel?.call();
  }

  void _open() {
    if (_route != null) {
      return;
    }
    final snapshot = ValueNotifier<ui.Image?>(null);
    final route = _route = AnchoredPopupRoute<void>(
      barrierLabel: UiLocalizations.of(context).close,
      builder: (context) => widget.popupBuilder(context),
      anchorOf: _sourceRect,
      elevated: ElevatedSurfaceTheme.isIn(context),
      sourceColor: _sourceColor(),
      sourceImage: snapshot,
    );
    Navigator.of(context).push(route);
    void reveal() {
      if (mounted) {
        _sourceHidden.value = false;
      }
    }

    route.animation!.addStatusListener((status) {
      if (status.isDismissed) {
        reveal();
      }
    });
    route.completed.whenComplete(() {
      if (identical(_route, route)) {
        _route = null;
      }
      reveal();
      snapshot.value?.dispose();
      snapshot.dispose();
    });
    // The control repaints its ink as it is tapped, so it can only be
    // captured once that frame has been painted.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _captureSource(route, snapshot),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RawGestureDetector(
      excludeFromSemantics: true,
      gestures: {
        _PopupPressRecognizer:
            GestureRecognizerFactoryWithHandlers<_PopupPressRecognizer>(
              () => _PopupPressRecognizer(debugOwner: this),
              (recognizer) => recognizer
                ..delay = Scrollable.maybeOf(context) == null
                    ? Duration.zero
                    : kPressTimeout
                ..canOpen = _canOpen
                ..onPress = _handlePress
                ..onMove = _handlePointerMove
                ..onUp = _handlePointerUp
                ..onCancel = _handlePressCancel,
            ),
      },
      child: ValueListenableBuilder<bool>(
        valueListenable: _sourceHidden,
        builder: (_, hidden, child) =>
            Opacity(opacity: hidden ? 0 : 1, child: child),
        child: _SourceBoundary(
          key: _sourceKey,
          child: widget.targetBuilder(_open),
        ),
      ),
    );
  }
}

/// How far round the source control its snapshot reaches: a shadow the
/// control casts past its box comes into the snapshot whole, rather than cut
/// off square at the box's edge, which showed as a hard rectangle round a
/// pill as its popup went back into it.
const _sourceOverflow = 48.0;

class _SourceBoundary extends RepaintBoundary {
  const _SourceBoundary({super.key, super.child});

  @override
  RenderRepaintBoundary createRenderObject(BuildContext context) =>
      _RenderSourceBoundary();
}

class _RenderSourceBoundary extends RenderRepaintBoundary {
  /// The control as it shows, with [_sourceOverflow] round it on every side.
  ui.Image snapshot(double pixelRatio) {
    final layer = this.layer! as OffsetLayer;
    return layer.toImageSync(
      (Offset.zero & size).inflate(_sourceOverflow),
      pixelRatio: pixelRatio,
    );
  }
}

const _valueBlur = 4.0;

class PopupValueText extends StatelessWidget {
  const PopupValueText(this.text, {super.key});

  final String text;

  static const _alignment = AlignmentDirectional.centerEnd;

  static Widget _transition(Widget child, Animation<double> animation) {
    return FadeTransition(
      opacity: animation,
      child: AnimatedBuilder(
        animation: animation,
        builder: (_, child) {
          final sigma = _valueBlur * (1 - animation.value);
          return ImageFiltered(
            enabled: sigma > 0,
            imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            child: child,
          );
        },
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final duration = context.motionDuration(commonDuration);
    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: _alignment,
      clipBehavior: Clip.none,
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: const Interval(0.3, 1, curve: Curves.easeOut),
        switchOutCurve: const Interval(0.6, 1, curve: Curves.easeIn),
        transitionBuilder: _transition,
        // The old value takes no room, so the button sizes to the new one
        // and AnimatedSize eases it there while both are showing.
        layoutBuilder: (current, previous) => Stack(
          alignment: _alignment,
          clipBehavior: Clip.none,
          children: [
            for (final child in previous)
              SizedOverflowBox(
                size: Size.zero,
                alignment: _alignment,
                child: child,
              ),
            ?current,
          ],
        ),
        child: Text(
          text,
          key: ValueKey(text),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

/// Opens a popup on its button's pointer down and carries the press on into
/// it, claiming the pointer so the button's tap and tooltip stand down. In a
/// scroll view it waits [delay] first, so a drag scrolls instead.
class _PopupPressRecognizer extends OneSequenceGestureRecognizer {
  _PopupPressRecognizer({super.debugOwner});

  Duration delay = Duration.zero;
  bool Function()? canOpen;
  ValueSetter<PointerDownEvent>? onPress;
  ValueSetter<PointerMoveEvent>? onMove;
  ValueSetter<PointerUpEvent>? onUp;
  VoidCallback? onCancel;

  PointerDownEvent? _down;
  Timer? _timer;
  bool _pressed = false;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      _down == null &&
      event.buttons == kPrimaryButton &&
      super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (!(canOpen?.call() ?? false)) {
      return;
    }
    _down = event;
    _pressed = false;
    startTrackingPointer(event.pointer, event.transform);
    if (delay == Duration.zero) {
      _press();
    } else {
      _timer = Timer(delay, _press);
    }
  }

  void _press() {
    _timer?.cancel();
    _timer = null;
    final down = _down;
    if (down == null || _pressed) {
      return;
    }
    _pressed = true;
    resolve(GestureDisposition.accepted);
    onPress?.call(down);
  }

  @override
  void handleEvent(PointerEvent event) {
    final down = _down;
    if (down == null) {
      return;
    }
    if (event is PointerMoveEvent) {
      if (_pressed) {
        onMove?.call(event);
      } else if ((event.position - down.position).distance >
          computeHitSlop(event.kind, gestureSettings)) {
        resolve(GestureDisposition.rejected);
        _reset(event.pointer);
      }
    } else if (event is PointerUpEvent) {
      _press();
      onUp?.call(event);
      _reset(event.pointer);
    } else if (event is PointerCancelEvent) {
      if (_pressed) {
        onCancel?.call();
      } else {
        resolve(GestureDisposition.rejected);
      }
      _reset(event.pointer);
    }
  }

  @override
  void rejectGesture(int pointer) {
    final pressed = _pressed;
    _reset(pointer);
    if (pressed) {
      onCancel?.call();
    }
  }

  void _reset(int pointer) {
    _timer?.cancel();
    _timer = null;
    _down = null;
    _pressed = false;
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  String get debugDescription => 'popup press';
}

class PopupMenuItem {
  const PopupMenuItem({
    required this.label,
    this.subtitle,
    this.glyph,
    this.onPressed,
    this.danger = false,
    this.checked,
  });

  final String label;
  final String? subtitle;
  final Glyph? glyph;
  final VoidCallback? onPressed;
  final bool danger;
  final bool? checked;
}

const _menuMinWidth = 160.0;
const _menuMaxWidth = 280.0;
const _defaultMaxVisibleItems = 7;

class PopupMenu extends StatefulWidget {
  const PopupMenu({super.key, required this.items});

  final List<PopupMenuItem> items;

  @override
  State<PopupMenu> createState() => _PopupMenuState();
}

class _PopupMenuState extends State<PopupMenu> {
  ValueListenable<bool>? _platter;
  _CarriedPress? _carried;
  ValueSetter<VoidCallback>? _runPicked;
  final _menuKey = GlobalKey();
  final _checkedKey = GlobalKey();
  int? _pressed;
  bool _carrying = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealChecked());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = _PopupScope.maybeOf(context);
    _platter = scope?.platter;
    _runPicked = scope?.runPicked;
    if (!identical(_carried, scope?.press)) {
      _detachCarriedPress();
      _carried = scope?.press
        ?..onMove = _slideCarried
        ..onRelease = _releaseCarried
        ..onCancel = _cancelCarried;
    }
  }

  void _detachCarriedPress() {
    _carried
      ?..onMove = null
      ..onRelease = null
      ..onCancel = null;
  }

  @override
  void dispose() {
    _detachCarriedPress();
    super.dispose();
  }

  void _revealChecked() {
    final row = _checkedKey.currentContext;
    if (!mounted || row == null) {
      return;
    }
    // Whole rows above, not centring, keep the half row a label cut at the foot.
    const visible = _defaultMaxVisibleItems;
    const alignment = (visible ~/ 2) / (visible - 0.5);
    Scrollable.maybeOf(
      row,
    )?.position.ensureVisible(row.findRenderObject()!, alignment: alignment);
  }

  void _select(VoidCallback onPressed) {
    Navigator.of(context).pop();
    final runPicked = _runPicked;
    if (runPicked == null) {
      onPressed();
    } else {
      runPicked(onPressed);
    }
  }

  /// Hit tests where the menu paints, which a press swells or stretches.
  _MenuRow? _rowAt(Offset position) {
    final box = _menuKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || box.size.isEmpty) {
      return null;
    }
    final painted = ElasticPress.paintBoundsOf(box);
    final local = box.globalToLocal(position);
    final result = BoxHitTestResult();
    box.hitTest(
      result,
      position: Offset(
        (local.dx - painted.left) * box.size.width / painted.width,
        (local.dy - painted.top) * box.size.height / painted.height,
      ),
    );
    for (final entry in result.path) {
      if (entry.target case RenderMetaData(metaData: final _MenuRow row)) {
        return row;
      }
    }
    return null;
  }

  bool _startPress(Offset position) {
    final row = _rowAt(position);
    if (row == null) {
      return false;
    }
    _hold(row);
    return true;
  }

  void _slidePress(Offset position) {
    final row = _rowAt(position);
    final index = row?.onTap == null ? null : row!.index;
    if (index == _pressed) {
      return;
    }
    if (index != null) {
      HapticFeedback.selectionClick();
    }
    _hold(row);
  }

  void _hold(_MenuRow? row) {
    setState(() => _pressed = row?.onTap == null ? null : row!.index);
  }

  void _endPress(Offset position) {
    final onTap = _rowAt(position)?.onTap;
    _cancelPress();
    onTap?.call();
  }

  void _cancelPress() {
    if (mounted && _pressed != null) {
      setState(() => _pressed = null);
    }
  }

  ElasticPressHandle? get _elastic {
    final menu = _menuKey.currentContext;
    return menu == null ? null : ElasticPress.maybeOf(menu);
  }

  bool get _platterShows => _platter?.value ?? false;

  void _slideCarried(Offset position) {
    if (!_carrying && !_platterShows) {
      _carrying = true;
      _elastic?.press(position);
    }
    if (_carrying) {
      _elastic?.drag(position);
    }
    _slidePress(position);
  }

  void _releaseCarried(Offset position) {
    _carrying = false;
    _elastic?.release();
    _endPress(position);
  }

  void _cancelCarried() {
    _carrying = false;
    _elastic?.release();
    _cancelPress();
  }

  Widget _buildRow(
    BuildContext context, {
    required PopupMenuItem item,
    required int index,
  }) {
    final colorScheme = context.colorScheme;
    final onPressed = item.onPressed;
    final onTap = onPressed == null ? null : () => _select(onPressed);
    final enabled = onTap != null;
    final color = item.danger ? colorScheme.error : colorScheme.onSurface;
    final foregroundColor = enabled ? color : color.opacity30;
    final checked = item.checked == true;
    // A press is the menu's to follow across the rows, so the row's own ink
    // only shows hover and focus.
    final child = PressRegion(
      shape: AppShape.all(_itemRadius),
      onTap: onTap,
      overlay: PressRegion.hoverOverlay,
      hoverColor: item.danger ? colorScheme.error.opacity10 : null,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: _pressed == index
              ? (Theme.brightnessOf(context) == Brightness.dark
                    ? const Color(0x40CCCCCC)
                    : const Color(0x66BCBCBC))
              : null,
          shape: AppShape.all(_itemRadius),
        ),
        child: Padding(
          padding: checked ? _itemArrowPadding : _itemPadding,
          child: Row(
            children: [
              if (item.glyph case final glyph?) ...[
                GlyphIcon(glyph, size: _itemIconSize, color: foregroundColor),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EmojiText(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.subheadline
                          .of(context)
                          .copyWith(color: foregroundColor),
                    ),
                    if (item.subtitle case final subtitle?)
                      EmojiText(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(
                              color: enabled
                                  ? colorScheme.onSurfaceVariant
                                  : colorScheme.onSurfaceVariant.opacity30,
                            ),
                      ),
                  ],
                ),
              ),
              if (checked) ...[
                const SizedBox(width: 8),
                GlyphIcon(
                  Glyphs.check,
                  size: _checkSize,
                  color: foregroundColor,
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return MetaData(
      metaData: _MenuRow(index, onTap),
      behavior: HitTestBehavior.opaque,
      child: Semantics(
        button: true,
        enabled: enabled,
        checked: item.checked,
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final glass = LiquidGlassScope.of(context)
        ? LiquidGlassStyle.menu(colorScheme)
        : null;
    final rim = glass == null ? null : LiquidGlassRim.menu(colorScheme);
    final fill = SurfaceLevel.floatingOf(colorScheme).colorOf(colorScheme);
    final checked = widget.items.indexWhere((item) => item.checked == true);
    final rowHeight =
        _itemPadding.vertical +
        MediaQuery.textScalerOf(
          context,
        ).scale(AppTextStyle.subheadline.leading);
    return ValueListenableBuilder<bool>(
      valueListenable: _platter ?? const AlwaysStoppedAnimation(false),
      builder: (context, platter, child) => ElasticPress(
        enabled: !platter,
        pullPastEdges: true,
        child: RawGestureDetector(
          key: _menuKey,
          gestures: {
            _RowPressRecognizer:
                GestureRecognizerFactoryWithHandlers<_RowPressRecognizer>(
                  () => _RowPressRecognizer(debugOwner: this),
                  (recognizer) => recognizer
                    ..onStart = _startPress
                    ..onUpdate = _slidePress
                    ..onEnd = _endPress
                    ..onCancel = _cancelPress,
                ),
          },
          child: RepaintBoundary(
            child: _PopupMenuCard(
              fill: fill,
              shadows: menuShadows(colorScheme),
              glass: glass,
              rim: rim,
              bare: platter,
              child: child,
            ),
          ),
        ),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: _menuMinWidth,
          maxWidth: _menuMaxWidth,
          maxHeight:
              2 * _cardInset + (_defaultMaxVisibleItems + 0.5) * rowHeight,
        ),
        child: Surface.transparent(
          child: Padding(
            padding: const EdgeInsets.all(_cardInset),
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: IntrinsicWidth(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, item) in widget.items.indexed)
                      KeyedSubtree(
                        key: index == checked ? _checkedKey : null,
                        child: _buildRow(context, item: item, index: index),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuRow {
  const _MenuRow(this.index, this.onTap);

  final int index;
  final VoidCallback? onTap;
}

/// Follows a press on a row across the rows and picks the one it is let go
/// on, as iOS menus do. It claims the pointer only then, so a menu that
/// scrolls takes a drag first, and a row's own tap never fires on a press.
class _RowPressRecognizer extends OneSequenceGestureRecognizer {
  _RowPressRecognizer({super.debugOwner});

  bool Function(Offset position)? onStart;
  ValueSetter<Offset>? onUpdate;
  ValueSetter<Offset>? onEnd;
  VoidCallback? onCancel;

  int? _pointer;
  Offset? _release;
  bool _accepted = false;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      _pointer == null &&
      event.buttons == kPrimaryButton &&
      super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (!(onStart?.call(event.position) ?? false)) {
      return;
    }
    _pointer = event.pointer;
    _release = null;
    _accepted = false;
    startTrackingPointer(event.pointer, event.transform);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      onUpdate?.call(event.position);
    } else if (event is PointerUpEvent) {
      _release = event.position;
      stopTrackingPointer(event.pointer);
      if (_accepted) {
        _finish();
      } else {
        resolve(GestureDisposition.accepted);
      }
    } else if (event is PointerCancelEvent) {
      resolve(GestureDisposition.rejected);
    }
  }

  @override
  void acceptGesture(int pointer) {
    _accepted = true;
    if (pointer == _pointer && _release != null) {
      _finish();
    }
  }

  @override
  void rejectGesture(int pointer) {
    stopTrackingPointer(pointer);
    if (pointer != _pointer) {
      return;
    }
    _pointer = null;
    _release = null;
    onCancel?.call();
  }

  void _finish() {
    final release = _release!;
    _pointer = null;
    _release = null;
    onEnd?.call(release);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  String get debugDescription => 'menu row press';
}

/// The popup surface and its clipped menu rows.
class _PopupMenuCard extends SingleChildRenderObjectWidget {
  const _PopupMenuCard({
    required this.shadows,
    required this.fill,
    required this.glass,
    this.rim,
    required this.bare,
    super.child,
  });

  final List<BoxShadow> shadows;
  final Color fill;

  final LiquidGlassStyle? glass;
  final LiquidGlassRim? rim;

  /// Leaves the glass out while the popup's platter bends the backdrop.
  final bool bare;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderPopupMenuCard(
      shadows: shadows,
      fill: fill,
      glass: glass,
      rim: rim,
      bare: bare,
    );
  }

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderPopupMenuCard)
      ..shadows = shadows
      ..fill = fill
      ..glass = glass
      ..rim = rim
      ..bare = bare;
  }
}

class _RenderPopupMenuCard extends RenderProxyBox {
  _RenderPopupMenuCard({
    required List<BoxShadow> shadows,
    required Color fill,
    required LiquidGlassStyle? glass,
    required LiquidGlassRim? rim,
    required bool bare,
  }) : _shadows = shadows,
       _fill = fill,
       _glass = glass,
       _rim = rim,
       _bare = bare;

  late final _pane = LiquidGlassPane(markNeedsPaint);
  final _clip = LayerHandle<ClipPathLayer>();

  List<BoxShadow> _shadows;
  set shadows(List<BoxShadow> value) {
    if (listEquals(value, _shadows)) {
      return;
    }
    _shadows = value;
    markNeedsPaint();
  }

  Color _fill;
  set fill(Color value) {
    if (value == _fill) {
      return;
    }
    _fill = value;
    markNeedsPaint();
  }

  LiquidGlassStyle? _glass;
  set glass(LiquidGlassStyle? value) {
    if (value == _glass) {
      return;
    }
    if ((value == null) != (_glass == null)) {
      markNeedsCompositingBitsUpdate();
    }
    _glass = value;
    markNeedsPaint();
  }

  LiquidGlassRim? _rim;
  set rim(LiquidGlassRim? value) {
    if (value == _rim) {
      return;
    }
    _rim = value;
    markNeedsPaint();
  }

  bool _bare;
  set bare(bool value) {
    if (value == _bare) {
      return;
    }
    _bare = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _glass != null;

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void dispose() {
    _pane.dispose();
    _clip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    final rect = Offset.zero & size;
    if (child == null || rect.isEmpty) {
      _pane.clear();
      _clip.layer = null;
      return;
    }
    const radius = _cardRadius;
    final shape = AppShape.all(radius).getOuterPath(rect);
    final glass = _glass;
    if (glass == null) {
      final canvas = context.canvas;
      final surface = shape.shift(offset);
      final corners = AppRadius.all(radius);
      for (final shadow in _shadows) {
        canvas.drawRRect(
          corners.toRRect(rect.shift(offset + shadow.offset)),
          shadow.toPaint(),
        );
      }
      canvas.drawPath(surface, Paint()..color = _fill);
    } else if (_bare) {
      _pane.clear();
    } else {
      _pane.paint(
        context,
        rect.shift(offset),
        shape: LiquidGlassCorners.circular(radius),
        style: glass,
        shadows: _shadows,
        hold: (Offset.zero & size).shift(offset),
        rim: _rim,
      );
      _rim?.paintLine(context.canvas, rect.shift(offset), radius);
    }
    _clip.layer = context.pushClipPath(
      needsCompositing,
      offset,
      Offset.zero & size,
      shape,
      (context, offset) => context.paintChild(child, offset),
      oldLayer: _clip.layer,
    );
  }
}

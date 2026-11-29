import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/foundation.dart'
    show ValueListenable, defaultTargetPlatform, listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart' show SpringSimulation;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show PredictiveBackEvent, SwipeEdge;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/context.dart';
import 'package:prism_ui/deferred_push.dart';
import 'package:prism_ui/keyboard_inset_hold.dart';
import 'package:prism_ui/liquid_glass.dart';
import 'package:prism_ui/motion.dart';
import 'package:prism_ui/press_origin.dart';
import 'package:prism_ui/shape.dart';
import 'package:prism_ui/surface.dart';

part 'floating_card/back_gesture.dart';
part 'floating_card/carried_title.dart';
part 'floating_card/morph.dart';
part 'floating_card/motion.dart';

/// A pushed page as a card floating over the page that opened it, laid out
/// once, at rest. It comes and goes as what opened it has it ([_Motion]): out
/// of a pill and back into it, as a popup menu leaves its button; out of a
/// card on the page, carrying a line of its text, and back into that card as
/// a card into a wallet; or, for anything else, in from the screen's right
/// edge and back out to it. At rest the system's back gesture takes hold of
/// it ([_BackGesture]).
class FloatingCardRoute<T> extends PageRoute<T> with DeferredPushRouteMixin<T> {
  FloatingCardRoute({
    required this.builder,
    this.origin,
    this.lift,
    this.carries,
    this.originRadius,
    this.originTint,
    this.scrim,
  });

  final WidgetBuilder builder;

  /// What was pressed, on screen, which the card comes out of.
  final Rect? origin;

  /// Moves what was pressed as the card returns into it, so that the control
  /// itself rises past its place and settles, as a popup menu's does.
  final ValueNotifier<Offset>? lift;

  /// Text on the pressed card that rides to the page's [FloatingCardTitle].
  /// With it the card grows out of [origin]'s own shape, rather than out of a
  /// pill, and goes back into it.
  final PressedText? carries;

  /// The corners of what [origin] is, which a card growing out of it starts
  /// with.
  final double? originRadius;

  /// The see-through tint [origin] lays over the card it sits on; a card
  /// dropping out of it starts in that colour and melts back into it.
  final Color? originTint;

  /// Dims the page under the card as the card comes in, so that page steps
  /// back rather than showing round the card as a second page.
  final Color? scrim;

  final _flight = CardFlight._();

  /// Where the system's back gesture holds the card.
  final _held = ValueNotifier(_Held.none);

  _Motion get _motion => carries != null && origin != null && !origin!.isEmpty
      ? _Motion.grow
      : lift == null
      ? _Motion.slide
      : _Motion.drop;

  @override
  bool get opaque => false;

  @override
  bool get barrierDismissible => true;

  @override
  Color? get barrierColor => scrim;

  @override
  Curve get barrierCurve => Curves.easeOutCubic;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => _reduceMotion
      ? Duration.zero
      : switch (_motion) {
          _Motion.slide => _Slide.inDuration,
          _Motion.drop || _Motion.grow => _Drop.openDuration,
        };

  @override
  Duration get reverseTransitionDuration => _reduceMotion
      ? Duration.zero
      : switch (_motion) {
          _Motion.grow => _Grow.closeDuration,
          _Motion.slide => _Slide.outDuration,
          _Motion.drop => _Drop.closeDuration,
        };

  // The system's "remove animations": the card appears and goes at once.
  static bool get _reduceMotion => WidgetsBinding
      .instance
      .platformDispatcher
      .accessibilityFeatures
      .disableAnimations;

  // The card stays put under whatever opens over it, a card or a full page.
  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) => false;

  // A controller reverses over the share of its duration it had run, so a
  // card closed while opening would rush the return its morph times in full.
  @override
  bool didPop(T? result) {
    final controller = this.controller!;
    controller.reverseDuration =
        reverseTransitionDuration * (1 / math.max(controller.value, 1e-3));
    return super.didPop(result);
  }

  @override
  void dispose() {
    _flight.dispose();
    _held.dispose();
    super.dispose();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: builder(context),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final motion = _motion;
    return _BackGesture(
      route: this,
      child: KeyboardInsetHold(
        child: _FloatingCard(
          motion: motion,
          animation: animation,
          origin: origin,
          lift: lift,
          carries: motion == _Motion.grow ? carries : null,
          scrim: scrim,
          originRadius: originRadius,
          originTint: originTint,
          flight: _flight,
          held: _held,
          child: child,
        ),
      ),
    );
  }
}

/// The card laid out clear of the screen's edges and system bars, its page in
/// it seeing none of those, morphing as it comes and goes.
class _FloatingCard extends StatelessWidget {
  const _FloatingCard({
    required this.motion,
    required this.animation,
    required this.origin,
    required this.lift,
    required this.carries,
    required this.scrim,
    required this.originRadius,
    required this.originTint,
    required this.flight,
    required this.held,
    required this.child,
  });

  final _Motion motion;
  final Animation<double> animation;
  final Rect? origin;
  final ValueNotifier<Offset>? lift;
  final PressedText? carries;
  final Color? scrim;
  final double? originRadius;
  final Color? originTint;
  final CardFlight flight;
  final ValueListenable<_Held> held;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final colorScheme = context.colorScheme;
    final padding = media.padding;
    final top = padding.top + _topMargin;
    final bottom =
        media.size.height -
        math.max(padding.bottom, media.viewInsets.bottom) -
        _bottomMargin;
    final target = Rect.fromLTRB(
      padding.left + _sideMargin,
      top,
      media.size.width - padding.right - _sideMargin,
      math.max(top + _minHeight, bottom),
    );
    final pressed = origin;
    // Without a press to leave, the card swells up from its own middle.
    final anchor = pressed == null || pressed.isEmpty
        ? Rect.fromCenter(center: target.center, width: 56, height: 56)
        : pressed;
    final fill = SurfaceLevel.page.colorOf(colorScheme);
    final shadows = menuShadows(colorScheme);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fromRect(
          rect: target,
          child: _CardMorph(
            motion: motion,
            anchor: anchor,
            // Far enough right of the screen's edge that card and shadow clear
            // it.
            slide: media.size.width - target.left + shadowReach(shadows),
            animation: animation,
            lift: lift,
            carries: carries,
            scrim: scrim,
            originRadius: originRadius,
            flight: flight,
            held: held,
            sourceColor: Color.alphaBlend(
              originTint ?? const Color(0x00000000),
              SurfaceLevel.card.colorOf(colorScheme),
            ),
            surfaceColor: fill,
            shadows: shadows,
            // At rest the card paints the same surface and shadow as the
            // platter that brought it.
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: fill,
                shape: AppShape.all(_cardRadius),
                shadows: shadows,
              ),
              child: ClipRSuperellipse(
                borderRadius: AppRadius.all(_cardRadius),
                child: MediaQuery(
                  data: media
                      .removePadding(
                        removeLeft: true,
                        removeTop: true,
                        removeRight: true,
                        removeBottom: true,
                      )
                      .removeViewInsets(removeBottom: true)
                      .copyWith(size: target.size),
                  child: FloatingCardScope(flight: flight, child: child),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// What is on a floating card. A page can ask whether it is on one, and for
/// the box the card lays it out in, as a list does to learn that it runs down
/// to the card's foot.
class FloatingCardScope extends InheritedWidget {
  const FloatingCardScope({super.key, this.flight, required super.child});

  /// Through which the card draws its page's [FloatingCardTitle] while it
  /// carries the title in or back.
  final CardFlight? flight;

  static bool isIn(BuildContext context) =>
      context.getInheritedWidgetOfExactType<FloatingCardScope>() != null;

  static CardFlight? flightOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<FloatingCardScope>()?.flight;

  /// The box the card's page fills.
  static RenderBox? boxOf(BuildContext context) {
    final box = context
        .getElementForInheritedWidgetOfExactType<FloatingCardScope>()
        ?.renderObject;
    return box is RenderBox ? box : null;
  }

  @override
  bool updateShouldNotify(FloatingCardScope oldWidget) =>
      flight != oldWidget.flight;
}

part of '../floating_card.dart';

class _CardMorph extends SingleChildRenderObjectWidget {
  const _CardMorph({
    required this.motion,
    required this.anchor,
    required this.slide,
    required this.animation,
    required this.lift,
    required this.carries,
    required this.scrim,
    required this.originRadius,
    required this.flight,
    required this.held,
    required this.sourceColor,
    required this.surfaceColor,
    required this.shadows,
    super.child,
  });

  final _Motion motion;

  /// What the card comes out of, on screen.
  final Rect anchor;

  /// How far right of its place a card opened from a row starts.
  final double slide;
  final Animation<double> animation;
  final ValueNotifier<Offset>? lift;
  final PressedText? carries;
  final Color? scrim;
  final double? originRadius;
  final CardFlight flight;
  final ValueListenable<_Held> held;
  final Color sourceColor;
  final Color surfaceColor;
  final List<BoxShadow> shadows;

  @override
  _RenderCardMorph createRenderObject(BuildContext context) {
    return _RenderCardMorph(
      motion: motion,
      anchor: anchor,
      slide: slide,
      animation: animation,
      lift: lift,
      carries: carries,
      scrim: scrim,
      originRadius: originRadius,
      flight: flight,
      held: held,
      sourceColor: sourceColor,
      surfaceColor: surfaceColor,
      shadows: shadows,
    );
  }

  @override
  void updateRenderObject(BuildContext context, _RenderCardMorph renderObject) {
    renderObject
      ..motion = motion
      ..anchor = anchor
      ..slide = slide
      ..animation = animation
      ..lift = lift
      ..carries = carries
      ..scrim = scrim
      ..originRadius = originRadius
      ..flight = flight
      ..held = held
      ..sourceColor = sourceColor
      ..surfaceColor = surfaceColor
      ..shadows = shadows;
  }
}

/// Paints a floating card as it comes and goes ([_Motion]). At rest it is the
/// page's own card, shrunk and moved as the back gesture holds it if it does;
/// in between it is a platter drawn here, the page drawn into it, which a
/// menu's glass and its snapshot of the control are left out of, as a card
/// this size never hands back to one.
class _RenderCardMorph extends RenderProxyBox {
  _RenderCardMorph({
    required _Motion motion,
    required Rect anchor,
    required double slide,
    required Animation<double> animation,
    required ValueNotifier<Offset>? lift,
    required PressedText? carries,
    required Color? scrim,
    required double? originRadius,
    required CardFlight flight,
    required ValueListenable<_Held> held,
    required Color sourceColor,
    required Color surfaceColor,
    required List<BoxShadow> shadows,
  }) : _motion = motion,
       _anchor = anchor,
       _slide = slide,
       _animation = animation,
       _lift = lift,
       _carries = carries,
       _scrim = scrim,
       _originRadius = originRadius,
       _flight = flight,
       _held = held,
       _sourceColor = sourceColor,
       _surfaceColor = surfaceColor,
       _shadows = shadows;

  _Motion _motion;

  set motion(_Motion value) {
    if (value == _motion) {
      return;
    }
    _motion = value;
    markNeedsPaint();
  }

  Rect _anchor;

  set anchor(Rect value) {
    if (value == _anchor) {
      return;
    }
    _anchor = value;
    markNeedsPaint();
  }

  double _slide;

  set slide(double value) {
    if (value == _slide) {
      return;
    }
    _slide = value;
    markNeedsPaint();
  }

  Animation<double> _animation;

  set animation(Animation<double> value) {
    if (value == _animation) {
      return;
    }
    if (attached) {
      _stopFollowing(_animation);
      _follow(value);
    }
    _animation = value;
    markNeedsPaint();
  }

  /// Moves what was pressed as the card drops back into it; see [_moveControl].
  ValueNotifier<Offset>? _lift;

  set lift(ValueNotifier<Offset>? value) {
    if (value == _lift) {
      return;
    }
    _lift = value;
    markNeedsPaint();
  }

  /// The line of text a growing card carries; see [_paintGrowing].
  PressedText? _carries;

  set carries(PressedText? value) {
    if (value == _carries) {
      return;
    }
    _carries = value;
    _tellFlight();
    markNeedsPaint();
  }

  /// The dimming over the page under the card, which a card going back into
  /// a wallet takes on as it returns among that page's cards.
  Color? _scrim;

  set scrim(Color? value) {
    if (value == _scrim) {
      return;
    }
    _scrim = value;
    markNeedsPaint();
  }

  /// The corners of what a growing card grows out of.
  double? _originRadius;

  set originRadius(double? value) {
    if (value == _originRadius) {
      return;
    }
    _originRadius = value;
    markNeedsPaint();
  }

  CardFlight _flight;

  set flight(CardFlight value) {
    if (identical(value, _flight)) {
      return;
    }
    _flight = value;
    _tellFlight();
  }

  /// Where the back gesture holds the card while it rests.
  ValueListenable<_Held> _held;

  set held(ValueListenable<_Held> value) {
    if (identical(value, _held)) {
      return;
    }
    if (attached) {
      _held.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _held = value;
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

  // Where the way back set off from: the animation's value then, how far
  // into its opening the card was if it had not opened yet, and where the back
  // gesture held it.
  double _closingFrom = 1;
  double? _closedMidOpen;
  _Held _letGoAt = _Held.none;

  final _carried = _CarriedText();

  void _follow(Animation<double> animation) {
    animation
      ..addListener(_tick)
      ..addStatusListener(_handleStatus);
  }

  void _stopFollowing(Animation<double> animation) {
    animation
      ..removeListener(_tick)
      ..removeStatusListener(_handleStatus);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _follow(_animation);
    _held.addListener(markNeedsPaint);
    _tellFlight();
  }

  @override
  void detach() {
    super.detach();
    _stopFollowing(_animation);
    _held.removeListener(markNeedsPaint);
    // A card taken away mid-return leaves its control back in its place, and
    // the pressed card and the text it carried back as they were.
    final lift = _lift;
    if (lift != null && lift.value != Offset.zero) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => lift.value = Offset.zero,
      );
    }
    for (final gone in [_carries?.away, _carries?.out]) {
      if (gone != null && gone.value) {
        WidgetsBinding.instance.addPostFrameCallback((_) => gone.value = false);
      }
    }
  }

  @override
  void dispose() {
    _carried.dispose();
    super.dispose();
  }

  @override
  bool get alwaysNeedsCompositing => child != null;

  /// [_anchor] in this box's coordinates; it comes in those of the box that
  /// places this one.
  Rect get _localAnchor =>
      _anchor.shift(-(parentData! as BoxParentData).offset);

  /// How far into its opening the card is, in seconds, or null once open.
  double? get _openingTime =>
      _animation.value >= 1 ? null : _animation.value * _Drop.openSeconds;

  /// How far the card has gone back, from 0 as it begins to close to 1.
  double get _dismissal {
    final from = _closingFrom;
    return from <= 0 ? 1.0 : (1 - _animation.value / from).clamp(0.0, 1.0);
  }

  /// How far into a drop back the card is, in seconds.
  double get _dropBackTime => _dismissal * _Drop.closeSeconds;

  void _tick() {
    markNeedsPaint();
    _moveControl();
    _markAway();
  }

  void _handleStatus(AnimationStatus status) {
    _tellFlight();
    if (status == AnimationStatus.reverse) {
      _closingFrom = _animation.value;
      _closedMidOpen = _openingTime;
      _letGoAt = _held.value;
    }
    _markAway();
  }

  /// Tells the page's title whether the card draws it just now.
  void _tellFlight() => _flight._fly(
    _carries != null &&
        attached &&
        _animation.status != AnimationStatus.completed,
  );

  /// Moves the control a card drops back into ([_controlLift]). It runs as the
  /// animation ticks, ahead of the frame's build, so the control and the
  /// platter landing in it paint in step.
  void _moveControl() {
    final lift = _lift;
    if (lift == null) {
      return;
    }
    lift.value = _animation.status == AnimationStatus.reverse && hasSize
        ? _controlLift(
            _dropBackTime,
            _dropBackStart(Offset.zero & size).platter,
            _localAnchor,
          )
        : Offset.zero;
  }

  /// While a grown card goes back, the pressed card leaves the carried text's
  /// place empty until the text lands there, and its own place, in a stack,
  /// until the card hands over to it ([_Grow.handOver]). It runs as the
  /// animation ticks, ahead of the frame's build, so the pressed card and the
  /// card going back into it paint in step.
  void _markAway() {
    final carried = _carries;
    if (carried == null) {
      return;
    }
    final back = _animation.status == AnimationStatus.reverse;
    carried.away?.value = back;
    carried.out?.value = back && _dismissal < _Grow.handOver;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      return;
    }
    final status = _animation.status;
    final held = _held.value;
    if (status == AnimationStatus.completed && !held.isNone) {
      _paintHeld(context, offset, held);
      return;
    }
    final closing = status == AnimationStatus.reverse;
    switch (_motion) {
      case _Motion.grow:
        if (status == AnimationStatus.completed || size.isEmpty) {
          _paintAtRest(context, offset);
        } else if (closing) {
          _paintPutBack(context, offset);
        } else {
          _paintGrowing(context, offset);
        }
      case _Motion.slide:
        if (closing) {
          // Back out the way it came in, from where the return began.
          final time = _closedMidOpen;
          final from = time == null ? 1.0 : _slideIn(time);
          _paintSlide(
            context,
            offset,
            from * (1 - Curves.easeInOut.transform(_dismissal)),
            held: _letGoAt,
          );
        } else {
          final time = _openingTime;
          if (time == null || size.isEmpty) {
            _paintAtRest(context, offset);
          } else {
            _paintSlide(context, offset, _slideIn(time));
          }
        }
      case _Motion.drop:
        if (closing) {
          _paintDropBack(context, offset);
        } else {
          final time = _openingTime;
          if (time == null || size.isEmpty) {
            _paintAtRest(context, offset);
          } else {
            _paintDropping(context, offset, time);
          }
        }
    }
  }

  /// How far in a card sliding in is [time] seconds into its opening.
  static double _slideIn(double time) =>
      Curves.easeOutCubic.transform((time / _Drop.openSeconds).clamp(0.0, 1.0));

  void _paintAtRest(PaintingContext context, Offset offset) {
    _cover(context, offset & size, _cardRadius, _surfaceColor);
    context.paintChild(child!, offset);
  }

  /// The card at rest as the back gesture holds it: all of it, shadow and
  /// page, shrunk and moved together, the page as one image ([_paintResized])
  /// as it shrinks with the finger.
  void _paintHeld(PaintingContext context, Offset offset, _Held held) {
    final card = Offset.zero & size;
    _cover(
      context,
      held.apply(card).shift(offset),
      _cardRadius * held.scale,
      _surfaceColor,
    );
    _paintResized(context, offset, held.transformOf(card));
  }

  /// The card as a platter: [platter] with corners of [radius], filled with
  /// [fill] over its shadows at [shadow] strength, its page drawn into it
  /// through [page] at [reveal], as one image while [resizing] (see
  /// [_paintPage]). [bounds] bounds the layer the page is clipped in.
  void _paintPlatter(
    PaintingContext context,
    Offset offset, {
    required Rect platter,
    required double radius,
    required Color fill,
    required double shadow,
    required double reveal,
    required Matrix4 page,
    required Rect bounds,
    bool resizing = false,
  }) {
    final clip = AppShape.all(radius).getOuterPath(platter);
    final path = clip.shift(offset);
    paintShadowsOutside(
      context.canvas,
      _shadows,
      path,
      platter.shift(offset),
      radius,
      shadow,
    );
    _cover(context, platter.shift(offset), radius, fill);
    context.canvas.drawPath(path, Paint()..color = fill);
    if (reveal > 0) {
      context.pushClipPath(
        needsCompositing,
        offset,
        bounds,
        clip,
        (context, offset) =>
            _paintPage(context, offset, reveal, page, resizing: resizing),
      );
    }
  }

  /// A card [time] seconds into dropping out of a pill: popup.dart's platter
  /// and springs, the page growing with the platter as one image.
  void _paintDropping(PaintingContext context, Offset offset, double time) {
    final card = Offset.zero & size;
    final (:platter, :radius, :progress) = _dropOpening(
      time,
      _localAnchor,
      card,
    );
    final settled = progress.clamp(0.0, 1.0);
    _paintPlatter(
      context,
      offset,
      platter: platter,
      radius: radius,
      fill: Color.lerp(_sourceColor, _surfaceColor, settled)!,
      shadow: settled,
      reveal: settled,
      page: _pageTransform(platter, platter.width / size.width),
      bounds: card,
      resizing: true,
    );
  }

  /// A card opened from a row: it slides in from the screen's right edge, and
  /// back out to it, at its own size, opaque and with no bounce, fade or
  /// zoom. [amount] is 0 off the edge and 1 at rest; going back, it keeps the
  /// size and place the back gesture left it at ([held]).
  void _paintSlide(
    PaintingContext context,
    Offset offset,
    double amount, {
    _Held held = _Held.none,
  }) {
    final card = Offset.zero & size;
    if (card.isEmpty) {
      return;
    }
    final platter = held
        .apply(card)
        .shift(Offset(_slide * (1 - amount.clamp(0.0, 1.0)), 0));
    _paintPlatter(
      context,
      offset,
      platter: platter,
      radius: _cardRadius * held.scale,
      fill: _surfaceColor,
      shadow: 1,
      reveal: 1,
      page: _pageTransform(platter, held.scale),
      bounds: platter,
    );
  }

  /// A card growing out of the card that was pressed: from that card's own
  /// shape and colour into its own, its page showing in place behind its top
  /// corner as it grows, neither scaled nor blurred, only uncovered, and the
  /// line of text it carries riding up to the page's title.
  void _paintGrowing(PaintingContext context, Offset offset) {
    final card = Offset.zero & size;
    final progress = _Grow.opening.x(_animation.value * _Drop.openSeconds);
    final settled = progress.clamp(0.0, 1.0);
    final platter = Rect.lerp(_localAnchor, card, progress)!;
    _paintPlatter(
      context,
      offset,
      platter: platter,
      radius: lerpDouble(_originRadius ?? _cardRadius, _cardRadius, settled)!,
      fill: Color.lerp(_sourceColor, _surfaceColor, settled)!,
      shadow: settled,
      reveal: _revealAt(progress),
      page: Matrix4.translationValues(platter.left, platter.top, 0),
      bounds: card,
    );
    _paintCarried(context.canvas, offset, platter, progress);
  }

  /// A grown card going back into the card it grew out of, as a card goes
  /// back into a wallet: it closes into that card, as that card looks, its
  /// page fading out on the way, and comes over the card's place still moving
  /// down ([_descent]), then slides on into the place, in behind the card
  /// lying over it ([PressedText.pocket]), and as it lands fades into the
  /// pressed card, which shows again under it ([PressedText.out]). It starts
  /// back from wherever it was: part open, or as the back gesture held it.
  void _paintPutBack(PaintingContext context, Offset offset) {
    final carried = _carries!;
    final card = Offset.zero & size;
    final slot = _localAnchor;
    final midOpen = _closedMidOpen;
    final start = midOpen == null ? 1.0 : _Grow.opening.x(midOpen);
    final settled = start.clamp(0.0, 1.0);
    final from = midOpen == null
        ? _letGoAt.apply(card)
        : Rect.lerp(slot, card, start)!;
    // How large the page was drawn as the card set off.
    final pageScale = midOpen == null ? _letGoAt.scale : 1.0;
    final dismissal = _dismissal;
    final closed = _Grow.closing.transform(
      (dismissal / _Grow.closedAt).clamp(0.0, 1.0),
    );
    // It comes just clear of the card over its place, but never higher than
    // it set off from, so never off the screen; the last card, which nothing
    // lies over, drops in a little. Where it cannot come clear, it goes in
    // front of that card and fades into its own place there.
    final wanted = carried.pocket == null
        ? _Grow.lastDrop
        : slot.height - carried.pocket! + _Grow.pocketClearance;
    final rise = math.min(wanted, math.max(0.0, slot.top - from.top));
    final pocket =
        carried.pocket != null && rise >= wanted - _Grow.pocketClearance
        ? carried.pocket
        : null;
    final top = _descent(from.top, slot.top, rise, dismissal);
    final left = lerpDouble(from.left, slot.left, closed)!;
    final platter = Rect.fromLTWH(
      left,
      top,
      lerpDouble(from.right, slot.right, closed)! - left,
      lerpDouble(from.height, slot.height, closed)!,
    );
    final corners = _originRadius ?? _cardRadius;
    final look = _putBackLook(
      carried.look,
      corners: corners,
      settled: settled,
      pageScale: pageScale,
      closed: closed,
    );
    final shape = (look.borderRadius ?? BorderRadius.circular(corners))
        .resolve(TextDirection.ltr)
        .toRRect(platter);
    final opacity =
        1 -
        ((dismissal - _Grow.handOver) / (1 - _Grow.handOver)).clamp(0.0, 1.0);
    final reveal =
        _revealAt(start) *
        (1 -
            Curves.easeOut.transform(
              (dismissal / _Grow.pageGone).clamp(0.0, 1.0),
            ));
    // Once it has closed, clear of the card over its place, it is behind that
    // card.
    final line = pocket == null || dismissal < _Grow.closedAt
        ? null
        : slot.top + pocket;

    void paint(PaintingContext context, Offset offset) {
      if (line == null && opacity == 1) {
        _cover(context, platter.shift(offset), shape.tlRadiusX, look.color!);
      }
      final canvas = context.canvas;
      if (opacity < 1) {
        canvas.saveLayer(
          shape.outerRect
              .shift(offset)
              .inflate(shadowReach(look.boxShadow ?? const []) + 1),
          Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
        );
      }
      look.createBoxPainter()
        ..paint(
          canvas,
          platter.topLeft + offset,
          ImageConfiguration(size: platter.size),
        )
        ..dispose();
      if (opacity < 1) {
        canvas.restore();
      }
      if (reveal > 0) {
        context.pushClipPath(
          needsCompositing,
          offset,
          card,
          Path()..addRRect(shape),
          (context, offset) => _paintPage(
            context,
            offset,
            reveal,
            Matrix4.translationValues(platter.left, platter.top, 0)
              ..scaleByDouble(pageScale, pageScale, 1, 1),
          ),
        );
      }
      // The word stays whole as the card fades over the pressed one, whose
      // own word shows only once the card is gone.
      _paintCarried(
        context.canvas,
        offset,
        platter,
        start * (1 - closed),
        pageScale: pageScale,
      );
    }

    if (line == null) {
      paint(context, offset);
      return;
    }
    final bounds = card.inflate(size.longestSide);
    final corner = Radius.circular(corners);
    context.pushClipPath(
      needsCompositing,
      offset,
      bounds,
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(bounds)
        ..addRRect(
          RRect.fromLTRBAndCorners(
            slot.left,
            line,
            slot.right,
            bounds.bottom,
            topLeft: corner,
            topRight: corner,
          ),
        ),
      paint,
    );
  }

  /// How a card going back into a wallet looks [closed] of the way: from the
  /// page's card into the pressed card's own [pressed] look, in the colour of
  /// the cards it goes back among, dimmed as they are under the scrim, so that
  /// it goes back as one of them rather than as a sheet of the page, and shows
  /// against the cards it passes over.
  BoxDecoration _putBackLook(
    Decoration? pressed, {
    required double corners,
    required double settled,
    required double pageScale,
    required double closed,
  }) {
    final scrim = _scrim;
    final among = scrim == null
        ? _sourceColor
        : Color.alphaBlend(
            scrim.withValues(
              alpha: scrim.a * Curves.easeOutCubic.transform(_animation.value),
            ),
            _sourceColor,
          );
    return BoxDecoration.lerp(
      BoxDecoration(
        color: Color.lerp(_sourceColor, _surfaceColor, settled),
        borderRadius: BorderRadius.circular(
          lerpDouble(corners, _cardRadius * pageScale, settled)!,
        ),
        boxShadow: [
          for (final shadow in _shadows)
            BoxShadow(
              color: shadow.color.withValues(alpha: shadow.color.a * settled),
              offset: shadow.offset,
              blurRadius: shadow.blurRadius,
              spreadRadius: shadow.spreadRadius,
            ),
        ],
      ),
      switch (pressed) {
        final BoxDecoration box => box.copyWith(color: among),
        // A card drawn in a shape keeps that shape's shadows, so that it
        // lands with the card's own and hands over to it without a jump.
        ShapeDecoration(:final shadows) => BoxDecoration(
          color: among,
          borderRadius: BorderRadius.circular(corners),
          boxShadow: shadows,
        ),
        _ => BoxDecoration(
          color: among,
          borderRadius: BorderRadius.circular(corners),
        ),
      },
      closed,
    )!;
  }

  /// Where a drop back sets off from: the platter as far as the card had
  /// opened, or else the card as the back gesture left it.
  _Opening _dropBackStart(Rect card) {
    final time = _closedMidOpen;
    if (time != null) {
      return _dropOpening(time, _localAnchor, card);
    }
    return (
      platter: _letGoAt.apply(card),
      radius: _cardRadius * _letGoAt.scale,
      progress: 1.0,
    );
  }

  /// A card dropping back into the pill it came out of: popup.dart's return,
  /// whose drop of the control rises past its place and settles as the
  /// platter lands in it, so the card springs back into what opened it.
  void _paintDropBack(PaintingContext context, Offset offset) {
    final anchor = _localAnchor;
    final card = Offset.zero & size;
    if (card.isEmpty) {
      return;
    }
    final time = _dropBackTime;
    final start = _dropBackStart(card);
    final from = start.platter;
    final ringing = _dropRinging(time);
    final progress = 1 + (_Drop.closing.x(time) - 1) * ringing;
    final toCard = from.center.dy - anchor.center.dy;
    final dip =
        math.min(0.21 * toCard.abs(), 22.0) * riseAndFall(time, 0.072, 2.4);
    final scale = lerpDouble(
      1,
      _Drop.platterInControl *
          anchor.shortestSide /
          math.max(from.width, from.height),
      progress,
    )!;
    final beyond = beyondRound(anchor) * progress.clamp(0.0, 1.0);
    final platter = Rect.fromCenter(
      center:
          Offset.lerp(from.center, anchor.center, progress)! +
          Offset(0, toCard.sign * dip * ringing),
      width: math.max(0.0, from.width * scale + beyond.width),
      height: math.max(
        0.0,
        lerpDouble(from.height, from.width, progress)! * scale + beyond.height,
      ),
    );
    // Round early, as the opening's corners spring round: a drop shrinking
    // into the control, never a square on its way.
    final round = Curves.easeOut.transform((progress / 0.35).clamp(0.0, 1.0));
    final radius = math.max(
      0.0,
      lerpDouble(start.radius, platter.shortestSide / 2, round)!,
    );
    final absorbed = _Drop.absorbed.transform(
      (time / _Drop.closeSeconds).clamp(0.0, 1.0),
    );
    final reveal =
        start.progress.clamp(0.0, 1.0) *
        (1 - Curves.easeOut.transform((time / _Drop.pageGone).clamp(0.0, 1.0)));
    final path = AppShape.all(radius).getOuterPath(platter).shift(offset);
    // The control itself rises past its place and settles (_moveControl) as
    // the platter lands in it, and the platter never paints over it, so the
    // card is taken in by the one control rather than lying on it as a second;
    // that also hides the platter flattened at its end.
    // The hole it leaves for the control is the control's own capsule, the
    // very shape a pill is drawn in, so the platter never shows square
    // corners round it, nor overlaps it by a sliver.
    final control = anchor.shift(_lift?.value ?? Offset.zero).shift(offset);
    final canvas = context.canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect((offset & size).inflate(size.longestSide))
          ..addPath(AppShape.full.getOuterPath(control), Offset.zero),
      );
    // The card keeps its own shadow as it fades into the platter's, which
    // fills under it from the start so the page does not show through.
    paintShadowsOutside(
      canvas,
      _shadows,
      path,
      platter.shift(offset),
      radius,
      (1 - progress).clamp(0.0, 1.0) * (1 - reveal),
    );
    // No snapshot of the control re-forms around the platter here, so it
    // melts into the control over the stretch a menu's is absorbed in.
    final fill = Color.lerp(_surfaceColor, _sourceColor, progress)!;
    canvas
      ..drawPath(
        path,
        Paint()..color = fill.withValues(alpha: fill.a * (1 - absorbed)),
      )
      ..restore();
    if (reveal > 0) {
      _paintPage(
        context,
        offset,
        reveal,
        _pageTransform(
          platter,
          math.min(platter.width / card.width, platter.height / card.height),
        ),
        resizing: true,
      );
    }
  }

  /// The line of text a growing card carries, at [progress] of its growth in
  /// [platter]; see [_CarriedText].
  void _paintCarried(
    Canvas canvas,
    Offset offset,
    Rect platter,
    double progress, {
    double pageScale = 1,
  }) {
    final carried = _carries;
    final title = _flight._title?.child;
    if (carried == null ||
        title is! RenderParagraph ||
        !title.attached ||
        !title.hasSize) {
      return;
    }
    _carried.paint(
      canvas,
      offset,
      card: this,
      carried: carried,
      title: title,
      anchor: _anchor,
      platter: platter,
      progress: progress,
      pageScale: pageScale,
    );
  }

  /// Tells the glass host the card fills [rect] opaque from here up, so the
  /// glass of the page under it, which cannot show there, is neither captured
  /// nor drawn on every frame for nothing. It goes before the fill that makes
  /// it so, which glass on the card still reads.
  void _cover(PaintingContext context, Rect rect, double radius, Color fill) {
    if (fill.a == 1 && !rect.isEmpty) {
      LiquidGlassCover.push(context, rect, radius);
    }
  }

  /// The page, through [transform], at [reveal]; its own glass buttons fade
  /// with the rest of it. A page [resizing], drawn at a size that changes
  /// from frame to frame, is drawn as one image ([_paintResized]).
  void _paintPage(
    PaintingContext context,
    Offset offset,
    double reveal,
    Matrix4 transform, {
    bool resizing = false,
  }) {
    void paintPage(PaintingContext context, Offset offset) {
      if (resizing) {
        _paintResized(context, offset, transform);
        return;
      }
      context.pushTransform(
        needsCompositing,
        offset,
        transform,
        (context, offset) => context.paintChild(child!, offset),
      );
    }

    final alpha = Color.getAlphaFromOpacity(reveal);
    if (alpha == 255) {
      paintPage(context, offset);
      return;
    }
    LiquidGlassFade.push(context, offset, alpha, paintPage);
  }

  /// The page through [transform] as one image: drawn whole at its own size,
  /// then resized as a picture is. Text drawn at a size it has not been drawn
  /// at before is rasterized afresh, every glyph of it, so a page drawn
  /// through a transform that shrinks or grows it on every frame had all its
  /// text rasterized again on each; drawn this way its text keeps the one
  /// size. Its glass, which reads the page under it, keeps its capture too.
  void _paintResized(
    PaintingContext context,
    Offset offset,
    Matrix4 transform,
  ) {
    final matrix = Matrix4.translationValues(offset.dx, offset.dy, 0)
      ..multiply(transform)
      ..translateByDouble(-offset.dx, -offset.dy, 0, 1);
    context.pushLayer(
      ImageFilterLayer(
        imageFilter: ImageFilter.matrix(
          matrix.storage,
          filterQuality: FilterQuality.medium,
        ),
      ),
      (context, offset) => context.paintChild(child!, offset),
      offset,
    );
  }

  /// What draws the page, laid out at the card's size, centred in [rect] at
  /// [scale].
  Matrix4 _pageTransform(Rect rect, double scale) {
    final source = Offset.zero & size;
    return Matrix4.translationValues(rect.center.dx, rect.center.dy, 0)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-source.center.dx, -source.center.dy, 0, 1);
  }
}

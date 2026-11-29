part of '../floating_card.dart';

// How far the card keeps from the screen's edges and its system bars, the
// least height it takes, and its corners.
const _sideMargin = 10.0;
const _topMargin = 8.0;
const _bottomMargin = 10.0;
const _minHeight = 200.0;
const _cardRadius = 32.0;

/// The ways a card comes and goes.
enum _Motion {
  /// Out of a pill and back into it, as a popup menu leaves its button and
  /// returns into it; see [_Drop].
  drop,

  /// In from the screen's right edge and back out to it, opaque and with no
  /// bounce, fade or zoom; see [_Slide].
  slide,

  /// Out of a card on the page, carrying a line of its text up to the page's
  /// title, and back into that card as a card into a wallet; see [_Grow].
  grow,
}

/// popup.dart's own motion, so that a page opens out of a pill with the very
/// same drop of jelly, dip and all, as a menu leaves its button, and lands
/// back the same way. Keep the two in step.
abstract final class _Drop {
  static const openDuration = Duration(milliseconds: 450);
  static const closeDuration = Duration(milliseconds: 500);
  static final openSeconds = secondsOf(openDuration);
  static final closeSeconds = secondsOf(closeDuration);

  static final opening = SpringSimulation(
    SpringDescription.withDampingRatio(mass: 1, stiffness: 400, ratio: 0.754),
    0,
    1,
    0,
  );
  static final corners = SpringSimulation(
    SpringDescription.withDampingRatio(mass: 1, stiffness: 324, ratio: 0.75),
    1,
    0,
    0,
  );
  static final closing = SpringSimulation(dropletSpring, 0, 1, 0);
  static const cornersDelay = 0.07;
  static const cornersReachPerWidth = 0.48;

  /// How large the platter is inside the control, against the control's
  /// shorter side.
  static const platterInControl = 0.41;

  // Going back, the page fades and is gone this far in; the platter melts
  // into the control over [absorbed]. The page is not blurred on the way in
  // or out: a blur of the whole page cost each frame more than it has.
  static const pageGone = 0.1;
  static const absorbed = Interval(0.6, 0.9, curve: Curves.easeInOut);
}

/// A card opened from a row: in from the screen's right edge, and out to it.
abstract final class _Slide {
  static const inDuration = Duration(milliseconds: 380);
  static const outDuration = Duration(milliseconds: 300);
}

/// A card grown out of a card on the page. It springs open without
/// overshooting its place, as it all but fills the screen and a bounce would
/// carry it past the screen's edges. On the way back it closes into that card
/// just above the card's place and slides on down into the place in one quick
/// motion: it sets off at once, already heading for the place, and comes over
/// the place still moving, so it never stops on the way.
abstract final class _Grow {
  static final opening = SpringSimulation(
    SpringDescription.withDampingRatio(mass: 1, stiffness: 400, ratio: 1),
    0,
    1,
    0,
  );
  static const closeDuration = Duration(milliseconds: 320);

  /// How far grown the card is when its page shows in full.
  static const reveal = 0.6;

  // How far into the way back the page has faded out, the card has closed
  // over its place and goes on down into it, and it fades into the pressed
  // card, shown again under it.
  static const pageGone = 0.25;
  static const closedAt = 0.48;
  static const handOver = 0.88;

  /// The closing: quick off the mark, easing at its end.
  static const closing = Cubic(0.2, 0.55, 0.3, 1);

  // How far clear of the card lying over its place the card comes before it
  // slides down in behind that one, and how far the last card, which nothing
  // lies over, drops into its place.
  static const pocketClearance = 8.0;
  static const lastDrop = 24.0;

  /// The carried text turns from the pressed card's type into the page's over
  /// this stretch of the growth, so short that the two lie almost on each
  /// other.
  static const restyle = Interval(0, 0.1, curve: Curves.easeInOut);
}

/// The system's back gesture on a resting card: it shrinks by up to [shrink],
/// leans [lean] away from the edge the finger comes from, follows the finger
/// up or down by [follow] of its way, up to [followMost], and settles back
/// over [settle] when the gesture is called off.
abstract final class _Back {
  static const shrink = 0.15;
  static const lean = 18.0;
  static const follow = 0.1;
  static const followMost = 24.0;
  static const settle = Duration(milliseconds: 260);
}

typedef _Opening = ({Rect platter, double radius, double progress});

/// The platter [time] seconds into a drop out of [anchor] into [card].
_Opening _dropOpening(double time, Rect anchor, Rect card) {
  final progress = _Drop.opening.x(time);
  final scale = lerpDouble(
    _Drop.platterInControl * anchor.shortestSide / card.width,
    1,
    progress,
  )!;
  final height = lerpDouble(card.width, card.height, progress)!;
  // popup.dart's dip: the drop overshoots past its way to the card and
  // springs back, which is what makes a menu land as jelly.
  final toCard = card.center.dy - anchor.center.dy;
  final distance = toCard.abs();
  final dip =
      toCard.sign *
      (math.min(1.0, distance / 30) * 23 + 0.124 * distance) *
      riseAndFall(time, 0.098, 3.3);
  final beyond = beyondRound(anchor) * (1 - progress).clamp(0.0, 1.0);
  final platter = Rect.fromCenter(
    center: Offset.lerp(anchor.center, card.center, progress)! + Offset(0, dip),
    width: math.max(0.0, card.width * scale + beyond.width),
    height: math.max(0.0, height * scale + beyond.height),
  );
  final corners =
      _cardRadius +
      card.width *
          _Drop.cornersReachPerWidth *
          _Drop.corners.x(math.max(0.0, time - _Drop.cornersDelay));
  return (
    platter: platter,
    radius: math.max(0.0, math.min(height / 2, corners) * scale),
    progress: progress,
  );
}

/// How much of the springs' ringing is left [time] seconds into a drop back:
/// they still ring a little as the route ends, which eases out so that the
/// control takes over exactly where the platter lands.
double _dropRinging(double time) =>
    1 - Curves.easeIn.transform(((time - 0.4) / 0.1).clamp(0.0, 1.0));

/// How far the control is moved [time] seconds into a drop back from [from]
/// into [anchor]: as popup.dart's drop of it moves, past its place, away from
/// the card, and back before it settles.
Offset _controlLift(double time, Rect from, Rect anchor) {
  final toCard = from.center.dy - anchor.center.dy;
  // A third of popup.dart's 19, which jumps too far for a pill.
  final rise =
      math.min(0.25 * toCard.abs(), 6.0) * riseAndFall(time, 0.176, 4.9);
  return Offset(0, -toCard.sign * rise * _dropRinging(time));
}

/// How much of a growing card's page shows at [progress] of its growth.
double _revealAt(double progress) =>
    Curves.easeOut.transform((progress / _Grow.reveal).clamp(0.0, 1.0));

/// Where a card going back into a wallet has its top at [dismissal] of the
/// way, from [from] to [to]: it sets off at once, comes [rise] above [to] as
/// it finishes closing ([_Grow.closedAt]) still moving down, and eases on into
/// its place from that same speed, so it never stops between, nor goes back
/// up.
double _descent(double from, double to, double rise, double dismissal) {
  const closedAt = _Grow.closedAt;
  final above = to - rise;
  final gap = math.max(0.0, above - from);
  // Off at the first stretch's mean speed; over the place at up to three
  // times the slide's mean speed, the most it can ease to rest from, and
  // slower when the first stretch is too short to reach that without stalling
  // on the way.
  final through = math.min(3 * rise * closedAt / (1 - closedAt), 2.8 * gap);
  if (dismissal < closedAt) {
    return _hermite(from, above, gap, through, dismissal / closedAt);
  }
  return _hermite(
    above,
    to,
    through * (1 - closedAt) / closedAt,
    0,
    (dismissal - closedAt) / (1 - closedAt),
  );
}

/// The cubic from [p0] to [p1] over [t] from 0 to 1, leaving at [m0] and
/// arriving at [m1], both in distance per whole of [t].
double _hermite(double p0, double p1, double m0, double m1, double t) {
  final t2 = t * t;
  final t3 = t2 * t;
  return p0 * (2 * t3 - 3 * t2 + 1) +
      m0 * (t3 - 2 * t2 + t) +
      p1 * (3 * t2 - 2 * t3) +
      m1 * (t3 - t2);
}

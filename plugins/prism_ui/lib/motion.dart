import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

const fadeTabDuration = Duration(milliseconds: 220);

/// How long a tab takes to slide into place.
const kTabScrollDuration = Duration(milliseconds: 300);
const fadeTabCurve = Curves.easeInOut;

/// Plays [spring] over the first [seconds] of an animation, easing out the
/// remaining residual so the curve still ends exactly at 1.
class SpringCurve extends Curve {
  SpringCurve(SpringDescription spring, {required this.seconds})
    : _simulation = SpringSimulation(spring, 0, 1, 0);

  final double seconds;
  final SpringSimulation _simulation;

  late final double _residual = 1 - _simulation.x(seconds);

  @override
  double transformInternal(double t) =>
      _simulation.x(t * seconds) + _residual * t;
}

double secondsOf(Duration duration) =>
    duration.inMicroseconds / Duration.microsecondsPerSecond;

/// How much longer than round [anchor] is, which a platter or card keeps
/// where it meets it so that a capsule button takes it in as a capsule.
Size beyondRound(Rect anchor) => Size(
  math.max(0.0, anchor.width - anchor.height),
  math.max(0.0, anchor.height - anchor.width),
);

/// How far past its shape [shadows] reach.
double shadowReach(List<BoxShadow> shadows) => shadows.fold(
  0.0,
  (reach, shadow) =>
      math.max(reach, shadow.blurSigma * 3 + shadow.offset.distance),
);

/// Paints the [shadows] of [rect], rounded by [radius], at [strength], only
/// outside [path]: their blur shades under the shape too, and would show
/// through what fades in it.
void paintShadowsOutside(
  Canvas canvas,
  List<BoxShadow> shadows,
  Path path,
  Rect rect,
  double radius,
  double strength,
) {
  final reach = shadowReach(shadows);
  canvas
    ..save()
    ..clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(path.getBounds().inflate(reach))
        ..addPath(path, Offset.zero),
    );
  final corners = BorderRadius.circular(radius);
  for (final shadow in shadows) {
    canvas.drawRRect(
      corners.toRRect(rect.shift(shadow.offset)),
      shadow.toPaint()
        ..color = shadow.color.withValues(alpha: shadow.color.a * strength),
    );
  }
  canvas.restore();
}

Duration frameIntervalOf(BuildContext context) {
  final rate = View.maybeOf(context)?.display.refreshRate ?? 0;
  return rate > 0
      ? Duration(microseconds: Duration.microsecondsPerSecond ~/ rate)
      : Duration.zero;
}

/// Ends [simulation] at [end], where a controller would hold an overshoot.
class ArrivingSimulation extends Simulation {
  ArrivingSimulation(this.simulation, {required this.end})
    : _start = simulation.x(0),
      super(tolerance: simulation.tolerance);

  final Simulation simulation;
  final double end;
  final double _start;

  @override
  double x(double time) => simulation.x(time);

  @override
  double dx(double time) => simulation.dx(time);

  @override
  bool isDone(double time) =>
      simulation.isDone(time) ||
      (_start != end && (x(time) - end) * (_start - end) <= 0);
}

final dropletSpring = SpringDescription.withDampingRatio(
  mass: 1,
  stiffness: 165,
  ratio: 0.8,
);

/// Rises to 1 at [peak] and back, as iOS 27's droplets overshoot and swell.
double riseAndFall(double time, double peak, double sharpness) {
  if (time <= 0) {
    return 0;
  }
  final x = time / peak;
  return math.pow(x, sharpness) * math.exp(sharpness * (1 - x));
}

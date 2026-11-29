import 'dart:async';
import 'dart:math' as math;

import 'package:juanjuan/data/italiano.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:juanjuan/views/dashboard/style.dart';
import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/widgets.dart';

/// One day of study, as the history keeps it.
class DayStat {
  const DayStat({
    required this.date,
    required this.fresh,
    required this.reviewed,
  });

  final DateTime date;

  /// Words met for the first time that day.
  final int fresh;

  /// Words seen again.
  final int reviewed;

  int get total => fresh + reviewed;
}

String _keyOf(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// What the statistics show, worked out from a snapshot.
class StudyStats {
  StudyStats._(
    this._snapshot,
    this.today, {
    required this.activeDays,
    required this.totalNew,
    required this.totalReviewed,
  });

  factory StudyStats.of(AppSnapshot snapshot) {
    final now = DateTime.now();
    var activeDays = 0;
    var totalNew = 0;
    var totalReviewed = 0;
    for (final entry in snapshot.history.values) {
      if (entry is! Map) {
        continue;
      }
      final fresh = (entry['newWords'] as num?)?.toInt() ?? 0;
      final reviewed = (entry['reviewed'] as num?)?.toInt() ?? 0;
      totalNew += fresh;
      totalReviewed += reviewed;
      if (fresh + reviewed > 0) {
        activeDays++;
      }
    }
    return StudyStats._(
      snapshot,
      DateTime(now.year, now.month, now.day),
      activeDays: activeDays,
      totalNew: totalNew,
      totalReviewed: totalReviewed,
    );
  }

  final AppSnapshot _snapshot;
  final DateTime today;

  /// Days on which anything was studied, all told.
  final int activeDays;
  final int totalNew;
  final int totalReviewed;

  int get total => _snapshot.words.length;
  int get known => _snapshot.knownCount;
  int get learning => _snapshot.learningCount;
  int get fresh => _snapshot.freshCount;
  int get streak => _snapshot.streak;
  int get knownPercent => total == 0 ? 0 : (known / total * 100).round();

  DayStat dayOn(DateTime date) {
    final entry = _snapshot.history[_keyOf(date)];
    final map = entry is Map ? entry : const {};
    return DayStat(
      date: date,
      fresh: (map['newWords'] as num?)?.toInt() ?? 0,
      reviewed: (map['reviewed'] as num?)?.toInt() ?? 0,
    );
  }

  /// The last seven days, today last.
  late final List<DayStat> week = [
    for (var back = 6; back >= 0; back--)
      dayOn(DateTime(today.year, today.month, today.day - back)),
  ];

  int get weekNew => week.fold(0, (sum, day) => sum + day.fresh);
  int get weekReviewed => week.fold(0, (sum, day) => sum + day.reviewed);

  /// Five weeks of days, Monday first and the current week last. The days
  /// still to come are in it, with nothing studied on them.
  List<DayStat> calendar() {
    final monday = DateTime(
      today.year,
      today.month,
      today.day - (today.weekday - 1),
    );
    final start = DateTime(monday.year, monday.month, monday.day - 28);
    return [
      for (var i = 0; i < 35; i++)
        dayOn(DateTime(start.year, start.month, start.day + i)),
    ];
  }
}

const _weekdayLabels = ['一', '二', '三', '四', '五', '六', '日'];

/// A count with its thousands set off: 3164 reads 3,164.
String statCount(int value) {
  final digits = value.abs().toString();
  final out = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      out.write(',');
    }
    out.write(digits[i]);
  }
  return out.toString();
}

/// What is being learned on the statistics pages: a tint of the primary color,
/// laid over the card as the dashboard does for the second series of its
/// charts, so the learning share sits beside the known one in the theme's own
/// hue. On a dark card that mix is too dim to tell from the track, so it takes
/// more of the primary color there.
Color statLearningTint(BuildContext context) {
  final colorScheme = context.colorScheme;
  final dark = colorScheme.brightness == Brightness.dark;
  return Color.alphaBlend(
    colorScheme.primary.withValues(alpha: dark ? 0.62 : 0.45),
    DashboardColors.of(context).card,
  );
}

/// The library as the parts of one bar: what is known, then what is being
/// learned. The rest is left as the track.
List<(double, Color)> statSegments(BuildContext context, StudyStats stats) {
  final total = stats.total;
  if (total <= 0) {
    return const [];
  }
  return [
    (stats.known / total, context.colorScheme.primary),
    (stats.learning / total, statLearningTint(context)),
  ];
}

/// A colored dot standing for one of the series in a chart.
class StatDot extends StatelessWidget {
  const StatDot({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 8,
      child: DecoratedBox(
        decoration: ShapeDecoration(shape: AppShape.circle, color: color),
      ),
    );
  }
}

/// The three shares of the library side by side: a dot and what it stands for,
/// and under them how many words.
class StatTrio extends StatelessWidget {
  const StatTrio({
    super.key,
    required this.known,
    required this.learning,
    required this.fresh,
    this.compact = false,
  });

  final int known;
  final int learning;
  final int fresh;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final parts = [
      (colorScheme.primary, '已掌握', known),
      (statLearningTint(context), '学习中', learning),
      (colorScheme.onSurface.withValues(alpha: 0.18), '待学习', fresh),
    ];
    final number = (compact ? AppTextStyle.title3 : AppTextStyle.title2)
        .of(context, emphasized: true)
        .toTabular
        .copyWith(color: colorScheme.onSurface);
    final name = AppTextStyle.caption1
        .of(context)
        .copyWith(color: colorScheme.onSurfaceVariant);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (color, label, value) in parts)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  spacing: 6,
                  children: [
                    StatDot(color: color),
                    Text(label, maxLines: 1, style: name),
                  ],
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(statCount(value), maxLines: 1, style: number),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// How long after a chart is on show it starts to draw itself. The page it is
/// on is changing in that time, with the dock's glass to redraw behind it, and
/// the two at once were a hitch; one after the other is not.
const _drawDelay = Duration(milliseconds: 320);

/// Draws a chart in from nothing each time its page comes on show, not once
/// when it is built: tab pages are built before they are looked at, and a
/// chart that drew itself while nobody could see it would be still when they
/// came.
mixin _DrawsOnShow<T extends StatefulWidget> on State<T>, TickerProvider {
  Duration get drawDuration;

  late final AnimationController draw = AnimationController(
    vsync: this,
    duration: drawDuration,
  );
  Timer? _delay;
  ValueListenable<TickerModeData>? _shown;

  void _restart() {
    _delay?.cancel();
    if (context.disableAnimations) {
      draw.value = 1;
      return;
    }
    draw.value = 0;
    // Nothing to draw while the page is not on show: it starts when it is.
    if (_shown?.value.enabled ?? true) {
      _delay = Timer(_drawDelay, () {
        if (mounted) {
          draw.forward();
        }
      });
    }
  }

  void _onShown() {
    if (_shown?.value.enabled ?? false) {
      _restart();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = TickerMode.getValuesNotifier(context);
    if (!identical(shown, _shown)) {
      _shown?.removeListener(_onShown);
      _shown = shown..addListener(_onShown);
      _restart();
    }
  }

  @override
  void dispose() {
    _delay?.cancel();
    _shown?.removeListener(_onShown);
    draw.dispose();
    super.dispose();
  }
}

/// Two shares of a whole as a ring, [known] then [learning]. It sweeps round
/// once as it comes in.
class StatRing extends StatefulWidget {
  const StatRing({
    super.key,
    required this.known,
    required this.learning,
    this.child,
  });

  static const _size = 188.0;

  final int known;
  final int learning;

  /// Laid in the middle of the ring.
  final Widget? child;

  @override
  State<StatRing> createState() => _StatRingState();
}

class _StatRingState extends State<StatRing>
    with SingleTickerProviderStateMixin, _DrawsOnShow<StatRing> {
  @override
  Duration get drawDuration => const Duration(milliseconds: 950);
  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final total = widget.known + widget.learning;
    final segments = <(double, Color)>[
      if (total > 0 && widget.known > 0)
        (widget.known / total, colorScheme.primary),
      if (total > 0 && widget.learning > 0)
        (widget.learning / total, statLearningTint(context)),
    ];
    // Painted alone, in a layer of its own, and driven by the animation itself
    // rather than rebuilt with it, so that the sweep costs one small repaint a
    // frame and nothing of the page around it.
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: StatRing._size,
        child: CustomPaint(
          painter: _RingPainter(
            segments: segments,
            track: colorScheme.onSurface.withValues(alpha: 0.08),
            progress: draw,
          ),
          child: Center(child: widget.child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.segments,
    required this.track,
    required this.progress,
  }) : super(repaint: progress);

  static const stroke = 16.0;

  final List<(double, Color)> segments;
  final Color track;
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final arc = (Offset.zero & size).deflate(stroke / 2);
    final radius = arc.width / 2;
    if (radius <= 0) {
      return;
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawArc(arc, 0, math.pi * 2, false, paint..color = track);
    final grown = Curves.easeOutCubic.transform(progress.value);
    // A round cap reaches half the stroke past the end of its arc, so each
    // arc is drawn that much short of its share, and a little more besides so
    // that neighbors do not touch.
    final cap = stroke / 2 / radius;
    const gap = 0.03;
    var start = -math.pi / 2;
    for (final (share, color) in segments) {
      final sweep = share * math.pi * 2 * grown;
      // A part that is the whole ring has no neighbor to be parted from and
      // its two ends meet, so it is drawn right round, with no gap at the top.
      final whole = share >= 0.9999;
      final from = whole ? start : start + cap + gap;
      final to = whole ? start + sweep : start + sweep - cap - gap;
      paint.color = color;
      if (to > from) {
        canvas.drawArc(arc, from, to - from, false, paint);
      } else if (sweep > 0.01) {
        // Too short to be an arc: a dot at its middle.
        canvas.drawArc(arc, start + sweep / 2, 0.0001, false, paint);
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress ||
      old.track != track ||
      !listEquals(old.segments, segments);
}

/// A round-ended bar of [segments], each a share of the whole laid end to end,
/// the rest left as the track. Every part is a capsule of its own from the
/// start to where it ends, with the one that ends first lying over the others
/// and a thin gap parting them, so each part ends round. It fills in from the
/// start as the page comes on show.
class StatBar extends StatefulWidget {
  const StatBar({
    super.key,
    required this.segments,
    this.height = 12,
    this.drawsIn = true,
  });

  /// What share of the whole each part takes, in the order they are laid down.
  final List<(double, Color)> segments;
  final double height;

  /// Whether it fills in from the start as the page comes on show, or stands
  /// where it is from the first frame.
  final bool drawsIn;

  @override
  State<StatBar> createState() => _StatBarState();
}

class _StatBarState extends State<StatBar>
    with SingleTickerProviderStateMixin, _DrawsOnShow<StatBar> {
  @override
  Duration get drawDuration => const Duration(milliseconds: 800);

  @override
  void _restart() {
    if (widget.drawsIn) {
      super._restart();
    } else {
      draw.value = 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return RepaintBoundary(
      child: SizedBox(
        width: double.infinity,
        height: widget.height,
        child: CustomPaint(
          painter: _BarPainter(
            segments: widget.segments,
            track: colorScheme.onSurface.withValues(alpha: 0.09),
            gap: DashboardColors.of(context).card,
            progress: draw,
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.segments,
    required this.track,
    required this.gap,
    required this.progress,
  }) : super(repaint: progress);

  final List<(double, Color)> segments;
  final Color track;

  /// The card the bar lies on, which parts one capsule from the next.
  final Color gap;
  final Animation<double> progress;

  static const _gapWidth = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final height = size.height;
    if (size.width <= 0 || height <= 0) {
      return;
    }
    final paint = Paint()..isAntiAlias = true;
    final bar = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(height / 2),
    );
    canvas
      ..save()
      ..clipRRect(bar)
      ..drawRRect(bar, paint..color = track);
    final grown = Curves.easeOutCubic.transform(progress.value);
    if (grown > 0) {
      // Where each part ends, as a share of the whole.
      final ends = <double>[];
      var sum = 0.0;
      for (final (share, _) in segments) {
        sum = math.min(1.0, sum + math.max(0.0, share));
        ends.add(sum);
      }
      var laid = 0;
      for (var i = segments.length - 1; i >= 0; i--) {
        if (segments[i].$1 <= 0) {
          continue;
        }
        // A part is a dot at the least, so that a few words still show.
        final width = math.max(
          height * math.min(1.0, grown * 4),
          ends[i] * size.width * grown,
        );
        if (laid > 0) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(
                -_gapWidth,
                -_gapWidth,
                width + _gapWidth,
                height + _gapWidth,
              ),
              Radius.circular(height / 2 + _gapWidth),
            ),
            paint..color = gap,
          );
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(0, 0, width, height),
            Radius.circular(height / 2),
          ),
          paint..color = segments[i].$2,
        );
        laid++;
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.progress != progress ||
      old.track != track ||
      old.gap != gap ||
      !listEquals(old.segments, segments);
}

/// How far along something is: one [StatBar] in the theme's color that eases to
/// each new [value]. Every progress bar in the app is this one. Only the day's
/// card fills it in from empty as it comes on show ([drawsIn]); in a session
/// it stands at its place from the first frame, so it adds no motion of its own
/// to the card's as the card opens.
class StatProgress extends StatelessWidget {
  const StatProgress({super.key, required this.value, this.drawsIn = false});

  final double value;
  final bool drawsIn;

  @override
  Widget build(BuildContext context) {
    final share = value.clamp(0.0, 1.0);
    return Semantics(
      value: '${(share * 100).round()}%',
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: share),
        duration: context.motionDuration(const Duration(milliseconds: 450)),
        curve: Curves.easeOutCubic,
        builder: (context, shown, _) => StatBar(
          drawsIn: drawsIn,
          segments: [(shown, context.colorScheme.primary)],
        ),
      ),
    );
  }
}

/// A capsule for each of [days], filled from the base up with the words met for
/// the first time and, over them, the ones seen again; the count of each day
/// stands over its capsule and the day under it, today in the theme's color.
/// They fill once, as the chart comes in.
class WeekBars extends StatefulWidget {
  const WeekBars({super.key, required this.days});

  /// The height of a capsule.
  static const _height = 112.0;

  final List<DayStat> days;

  @override
  State<WeekBars> createState() => _WeekBarsState();
}

class _WeekBarsState extends State<WeekBars>
    with SingleTickerProviderStateMixin, _DrawsOnShow<WeekBars> {
  @override
  Duration get drawDuration => const Duration(milliseconds: 850);
  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final days = widget.days;
    final maxTotal = days.fold<int>(
      0,
      (most, day) => math.max(most, day.total),
    );
    final count = AppTextStyle.caption1
        .of(context, emphasized: true)
        .toTabular
        .copyWith(color: colorScheme.onSurface);
    return RepaintBoundary(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              for (final day in days)
                Expanded(
                  child: SizedBox(
                    height: 16,
                    child: Center(
                      child: Text(
                        day.total == 0 ? '' : '${day.total}',
                        maxLines: 1,
                        style: count,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: WeekBars._height,
            child: CustomPaint(
              painter: _BarsPainter(
                days: days,
                maxTotal: maxTotal,
                fresh: colorScheme.primary,
                seen: colorScheme.primary.withValues(alpha: 0.38),
                track: colorScheme.onSurface.withValues(alpha: 0.07),
                progress: draw,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < days.length; i++)
                Expanded(
                  child: Center(
                    child: _DayMark(
                      label: _weekdayLabels[days[i].date.weekday - 1],
                      today: i == days.length - 1,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The day under a capsule: its weekday, or for today a circle in the primary
/// color.
class _DayMark extends StatelessWidget {
  const _DayMark({required this.label, required this.today});

  final String label;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return SizedBox.square(
      dimension: 24,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: AppShape.circle,
          color: today ? colorScheme.primary : null,
        ),
        child: Center(
          child: Text(
            today ? '今' : label,
            style: AppTextStyle.caption1
                .of(context, emphasized: today)
                .copyWith(
                  color: today
                      ? colorScheme.onPrimary
                      : colorScheme.onSurfaceVariant,
                ),
          ),
        ),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.days,
    required this.maxTotal,
    required this.fresh,
    required this.seen,
    required this.track,
    required this.progress,
  }) : super(repaint: progress);

  final List<DayStat> days;
  final int maxTotal;
  final Color fresh;
  final Color seen;
  final Color track;
  final Animation<double> progress;

  static const _maxWidth = 22.0;

  @override
  void paint(Canvas canvas, Size size) {
    final grown = Curves.easeOutCubic.transform(progress.value);
    final cell = size.width / days.length;
    final width = math.min(_maxWidth, cell - 8);
    final base = size.height;
    final paint = Paint()..isAntiAlias = true;
    for (var i = 0; i < days.length; i++) {
      final day = days[i];
      final left = cell * (i + 0.5) - width / 2;
      final capsule = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 0, width, base),
        Radius.circular(width / 2),
      );
      canvas.drawRRect(capsule, paint..color = track);
      if (day.total == 0 || maxTotal == 0) {
        continue;
      }
      final height = math.max(width, day.total / maxTotal * base) * grown;
      if (height <= 0) {
        continue;
      }
      final filled = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, base - height, width, height),
        Radius.circular(width / 2),
      );
      final freshHeight = height * day.fresh / day.total;
      canvas
        ..save()
        ..clipRRect(filled)
        ..drawRect(filled.outerRect, paint..color = seen)
        ..drawRect(
          Rect.fromLTRB(left, base - freshHeight, left + width, base),
          paint..color = fresh,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.progress != progress ||
      old.maxTotal != maxTotal ||
      old.fresh != fresh ||
      old.seen != seen ||
      old.track != track ||
      !identical(old.days, days);
}

/// Weeks of days as a calendar, Monday first: a circle for each, the date in
/// it, filled with more of the primary color the more was studied that day.
class StatHeatmap extends StatelessWidget {
  const StatHeatmap({super.key, required this.cells, required this.today});

  /// Whole weeks of days from a Monday, the days still to come among them.
  final List<DayStat> cells;
  final DateTime today;

  static const _rowGap = 8.0;
  static const _maxCell = 36.0;
  static const _alphas = [0.24, 0.44, 0.68, 0.95];

  /// What a day of [level] is filled with: a faint tone for none, then more of
  /// the primary color with each step up to 4.
  static Color shade(ColorScheme colorScheme, int level) => level == 0
      ? colorScheme.onSurface.withValues(alpha: 0.07)
      : colorScheme.primary.withValues(alpha: _alphas[level - 1]);

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final most = cells.fold<int>(0, (most, day) => math.max(most, day.total));
    int levelOf(DayStat day) => day.total == 0 || most == 0
        ? 0
        : (day.total / most * 4).ceil().clamp(1, 4);
    final labelStyle = AppTextStyle.caption1
        .of(context)
        .copyWith(color: colorScheme.onSurfaceVariant);
    final weeks = cells.length ~/ 7;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cell = math.min(_maxCell, (constraints.maxWidth - 6 * 4) / 7);
        Widget row(List<Widget> children) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: children,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            row([
              for (final label in _weekdayLabels)
                SizedBox(
                  width: cell,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: labelStyle,
                  ),
                ),
            ]),
            const SizedBox(height: 10),
            for (var week = 0; week < weeks; week++)
              Padding(
                padding: EdgeInsets.only(
                  bottom: week == weeks - 1 ? 0 : _rowGap,
                ),
                child: row([
                  for (var weekday = 0; weekday < 7; weekday++)
                    _HeatCell(
                      size: cell,
                      day: cells[week * 7 + weekday],
                      level: levelOf(cells[week * 7 + weekday]),
                      isToday: cells[week * 7 + weekday].date == today,
                      future: cells[week * 7 + weekday].date.isAfter(today),
                    ),
                ]),
              ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text('少', style: labelStyle),
                const SizedBox(width: 8),
                for (var level = 0; level <= 4; level++) ...[
                  if (level > 0) const SizedBox(width: 5),
                  SizedBox.square(
                    dimension: 12,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        shape: AppShape.circle,
                        color: shade(colorScheme, level),
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                Text('多', style: labelStyle),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _HeatCell extends StatelessWidget {
  const _HeatCell({
    required this.size,
    required this.day,
    required this.level,
    required this.isToday,
    required this.future,
  });

  final double size;
  final DayStat day;
  final int level;
  final bool isToday;
  final bool future;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final fill = future
        ? colorScheme.onSurface.withValues(alpha: 0.03)
        : StatHeatmap.shade(colorScheme, level);
    final Color ink;
    if (future) {
      ink = colorScheme.onSurface.withValues(alpha: 0.28);
    } else if (level == 0) {
      ink = colorScheme.onSurfaceVariant;
    } else {
      // The date reads in white or black, whichever the shade under it asks.
      final shown = Color.alphaBlend(fill, DashboardColors.of(context).card);
      ink = shown.computeLuminance() > 0.4 ? Colors.black : Colors.white;
    }
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: AppShape.circle.copyWith(
            side: isToday
                ? BorderSide(color: colorScheme.primary, width: 2)
                : BorderSide.none,
          ),
          color: fill,
        ),
        child: Center(
          child: Text(
            '${day.date.day}',
            maxLines: 1,
            style: AppTextStyle.caption1
                .of(context, emphasized: isToday)
                .toTabular
                .copyWith(color: ink),
          ),
        ),
      ),
    );
  }
}

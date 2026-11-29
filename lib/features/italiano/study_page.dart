import 'dart:async';
import 'dart:math' as math;

import 'package:juanjuan/data/italiano.dart';
import 'package:juanjuan/features/italiano/italiano_providers.dart';
import 'package:juanjuan/features/italiano/italiano_ui.dart';
import 'package:juanjuan/features/italiano/pill_button.dart';
import 'package:juanjuan/features/italiano/stats_charts.dart';
import 'package:juanjuan/features/italiano/word_detail_page.dart';
import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:juanjuan/views/dashboard/style.dart';
import 'package:juanjuan/views/dashboard/widgets/card.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/physics.dart' show GravitySimulation, SpringSimulation;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// popup.dart's opening spring: a card turns over, or swings back from a
/// let-go short of a verdict, with the same give as a menu opening.
final _settle = SpringDescription.withDampingRatio(
  mass: 1,
  stiffness: 400,
  ratio: 0.754,
);

/// The card swings on a pivot this many card widths below its middle, so a
/// drag turns it along an arc, as on a turntable, rather than sliding it.
/// Reckoned from the width, so a card of any height swings on the same arc; a
/// wide card, as on a phone held sideways, counts only [_pivotWidthMax] of it,
/// or its arc would be too shallow to read as a turn.
const _pivotDepth = 1.4;
const _pivotWidthMax = 480.0;

/// How far the card's middle travels, as a share of its width, before a
/// let-go counts as a verdict.
const _commitShare = 0.28;

/// A flick at least this fast, in logical pixels a second, counts by itself.
const _flickSpeed = 700.0;

/// How long a card thrown from rest takes to clear the screen.
const _throwSeconds = 0.32;

/// The page's side margin plus room for the card's shadow, which the card
/// clears before the next one takes its place.
const _clearMargin = 16.0 + 24.0;

/// How small the next card waits under the one in play.
const _deckScale = 0.92;

/// The card's height at most, as a multiple of its width.
const _maxAspect = 0.9;

/// How far above the card's foot its back's examples stop: what fades them
/// into the card stays inside its rounded corners.
const _backFootInset = 8.0;

/// The gap between the card and the buttons just under it, and the room those
/// take from the card on a screen too short for its full height.
const _buttonsGap = 16.0;
const _buttonsReserve = _buttonsGap + 48.0;

/// The progress bar, and how far above the card it sits: close, but not so
/// close as to crowd it.
const _barHeight = 12.0;
const _barGap = 14.0;
const _barReserve = _barHeight + _barGap;

/// The title bar leaves this much more room under it than the card needs.
const _titleSlack = 16.0;

/// A card shorter than this, as on a phone held sideways, lays its face out
/// across rather than down.
const _compactHeight = 240.0;

/// A swing this small is a card at rest.
const _restAngle = 1e-3;

const _perspective = 0.0012;

class StudyPage extends ConsumerStatefulWidget {
  const StudyPage({super.key, required this.ids});

  final List<int> ids;

  @override
  ConsumerState<StudyPage> createState() => _StudyPageState();
}

class _StudyPageState extends ConsumerState<StudyPage>
    with TickerProviderStateMixin {
  // Half turns: 0 shows the front and 1 the back; the spring may carry past.
  late final _flip = AnimationController.unbounded(vsync: this);
  // Radians about the pivot below the card, positive toward 认识 on the right.
  late final _swing = AnimationController.unbounded(vsync: this);
  Timer? _tapTimer;

  // The answer each word got, for the tally at the end; a card taken back
  // loses its answer until it is answered again.
  final _answers = <int, bool>{};
  var _index = 0;
  var _showsBack = false;
  var _leaving = false;
  // Whether the card is pulled far enough that letting go would count.
  var _pastCommit = false;
  // Measured from the card at each layout.
  var _radius = 1.0;
  var _commitAngle = 1.0;
  var _exitAngle = math.pi / 2;

  @override
  void initState() {
    super.initState();
    // The first card says its word once the page has come up.
    Future<void>.delayed(const Duration(milliseconds: 350), _sayCard);
  }

  @override
  void dispose() {
    _tapTimer?.cancel();
    _flip.dispose();
    _swing.dispose();
    super.dispose();
  }

  /// Says the word on the card now on show, as it comes up and when it is
  /// pressed.
  void _sayCard() {
    if (!mounted || _index >= widget.ids.length) {
      return;
    }
    final word = ref
        .read(italianoProvider)
        .snapshot
        ?.wordForId(widget.ids[_index]);
    if (word != null) {
      speakWord(context, italianoText(word, 'italian'));
    }
  }

  /// Takes back the card before, and the answer it was given, to be looked at
  /// and answered again.
  Future<void> _back() async {
    if (_leaving || _index == 0) {
      return;
    }
    _tapTimer?.cancel();
    _tapTimer = null;
    Haptics.tap();
    final id = widget.ids[_index - 1];
    if (_answers.containsKey(id)) {
      _leaving = true;
      final undone = await ref.read(italianoProvider.notifier).undoRating(id);
      _leaving = false;
      if (!mounted) return;
      if (!undone) {
        _showRatingError();
        return;
      }
      _answers.remove(id);
    }
    _swing.value = 0;
    _flip.value = 0;
    setState(() {
      _index--;
      _showsBack = false;
    });
    _sayCard();
  }

  void _showRatingError() {
    if (ref.read(italianoProvider).error case final error?) {
      ref.read(italianoProvider.notifier).clearError();
      showNotice(context, error, error: true);
    }
  }

  // A second tap inside the double-tap window opens the word instead of
  // turning the card. It is timed here rather than by a double-tap
  // recognizer, which would hold up the speaker button's own tap as well.
  void _tap(int id) {
    if (_leaving) {
      return;
    }
    // The card answers at once, whether the tap turns it or opens the word.
    Haptics.tap();
    final pending = _tapTimer;
    if (pending != null && pending.isActive) {
      pending.cancel();
      _tapTimer = null;
      unawaited(BaseNavigator.push<void>(context, WordDetailPage(wordId: id)));
      return;
    }
    _tapTimer = Timer(kDoubleTapTimeout, _turn);
  }

  void _turn() {
    _tapTimer = null;
    if (_leaving || !mounted) {
      return;
    }
    _showsBack = !_showsBack;
    _flip.animateWith(
      SpringSimulation(
        _settle,
        _flip.value,
        _showsBack ? 1.0 : 0.0,
        _flip.velocity,
      ),
    );
    // A card pressed says its word.
    _sayCard();
  }

  void _dragStart(DragStartDetails _) {
    if (_leaving) {
      return;
    }
    _tapTimer?.cancel();
    _tapTimer = null;
    _pastCommit = false;
    _swing.stop();
  }

  void _drag(DragUpdateDetails details) {
    if (_leaving) {
      return;
    }
    _swing.value += details.delta.dx / _radius;
    // A tick as the card crosses the line where letting go would count, and
    // another as it comes back.
    final past = _swing.value.abs() >= _commitAngle;
    if (past != _pastCommit) {
      _pastCommit = past;
      Haptics.select();
    }
  }

  void _letGo(DragEndDetails details) {
    if (_leaving) {
      return;
    }
    _pastCommit = false;
    final speed = details.velocity.pixelsPerSecond.dx;
    final angle = _swing.value;
    final flick = speed.abs() >= _flickSpeed ? speed.sign : 0.0;
    final lean = angle.abs() >= _commitAngle ? angle.sign : 0.0;
    // A flick decides by itself, unless it throws the card back to the middle.
    final verdict = flick == 0 ? lean : (flick == -lean ? 0.0 : flick);
    if (verdict == 0) {
      _swing.animateWith(SpringSimulation(_settle, angle, 0, speed / _radius));
      return;
    }
    // Right is a word known, left one not.
    unawaited(_rate(known: verdict > 0, velocity: speed / _radius));
  }

  void _cancelDrag() {
    if (_leaving) return;
    _pastCommit = false;
    _swing.animateWith(SpringSimulation(_settle, _swing.value, 0, 0));
  }

  // [haptic] is off for a verdict given by a button, which beats for itself.
  Future<void> _rate({
    required bool known,
    double velocity = 0,
    bool haptic = true,
  }) async {
    if (_leaving || _index >= widget.ids.length) {
      return;
    }
    _leaving = true;
    if (haptic) {
      Haptics.confirm();
    }
    _tapTimer?.cancel();
    _tapTimer = null;
    final id = widget.ids[_index];
    final rating = ref
        .read(italianoProvider.notifier)
        .rateWord(id: id, known: known);
    final side = known ? 1.0 : -1.0;
    final start = _swing.value;
    // Thrown from rest the card clears the screen in [_throwSeconds]; a flick
    // only carries it out sooner.
    final distance = math.max(0.0, _exitAngle - start * side);
    final pull = 2 * distance / (_throwSeconds * _throwSeconds);
    try {
      if (distance > 0) {
        await _swing
            .animateWith(
              GravitySimulation(side * pull, start, _exitAngle, velocity),
            )
            .orCancel;
      }
      final saved = await rating;
      if (!mounted) return;
      if (saved) {
        _answers[id] = known;
        _next();
      } else {
        _swing.value = 0;
        _showRatingError();
      }
    } on TickerCanceled {
      return;
    } finally {
      _leaving = false;
    }
  }

  void _next() {
    _tapTimer?.cancel();
    _tapTimer = null;
    _swing.value = 0;
    _flip.value = 0;
    setState(() {
      _index++;
      _showsBack = false;
    });
    _sayCard();
    if (_index >= widget.ids.length) {
      Haptics.success();
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(italianoProvider).snapshot;
    final total = widget.ids.length;
    final known = _answers.values.where((value) => value).length;
    return Scaffold(
      // Beside the way out, the way back to the card before.
      titleWidget: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_index > 0) ...[
            ElasticPress(
              child: AppBarActionButton(
                data: IconButtonData(
                  glyph: AppGlyphs.undo,
                  tooltip: '上一张',
                  onPressed: _back,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text('今日学习', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Center(
            child: Text(
              '${math.min(_index + 1, total)} / $total',
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: context.colorScheme.onSurfaceVariant),
            ),
          ),
        ),
      ],
      body: snapshot == null
          ? const Center(child: ActivityIndicator.page())
          : _index >= total
          ? _DoneBody(
              known: known,
              unknown: _answers.length - known,
              onClose: () => Navigator.of(context).pop(),
            )
          : _buildDeck(context, snapshot),
    );
  }

  Widget _buildDeck(BuildContext context, AppSnapshot snapshot) {
    final ids = widget.ids;
    final word = snapshot.wordForId(ids[_index]);
    final next = _index + 1 < ids.length
        ? snapshot.wordForId(ids[_index + 1])
        : null;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        math.max(0.0, context.contentTopPadding - _titleSlack) + 12,
        16,
        16 + context.bottomInset,
      ),
      child: word == null
          ? Center(child: _MissingCard(onSkip: _next))
          : LayoutBuilder(
              builder: (context, constraints) =>
                  _buildCards(constraints.biggest, word, next),
            ),
    );
  }

  Widget _buildCards(
    Size area,
    Map<String, dynamic> word,
    Map<String, dynamic>? next,
  ) {
    final size = Size(
      area.width,
      math.max(
        1.0,
        math.min(
          area.height - _buttonsReserve - _barReserve,
          area.width * _maxAspect,
        ),
      ),
    );
    _radius = math.max(1.0, math.min(size.width, _pivotWidthMax) * _pivotDepth);
    _commitAngle = math.max(_restAngle, size.width * _commitShare / _radius);
    _exitAngle = _clearAngle(size, _radius);
    final id = italianoId(word);
    final italian = italianoText(word, 'italian');
    // The card swells under a touch and springs back, as the other controls
    // do. It swings on its own, so the press is not to stretch after the finger
    // as well.
    final card = ElasticPress(
      maxPull: 0.01,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _tap(id),
        onHorizontalDragStart: _dragStart,
        onHorizontalDragUpdate: _drag,
        onHorizontalDragEnd: _letGo,
        onHorizontalDragCancel: _cancelDrag,
        child: _FlipCard(
          turn: _flip,
          front: _FrontFace(
            word: word,
            onSpeak: () => speakWord(context, italian),
          ),
          back: _BackFace(word: word),
        ),
      ),
    );
    final under = next == null
        ? null
        : IgnorePointer(
            child: _FrontFace(word: next, onSpeak: () {}),
          );
    final deck = SizedBox.fromSize(
      size: size,
      child: AnimatedBuilder(
        animation: _swing,
        child: card,
        builder: (context, child) {
          final angle = _swing.value;
          final lean = (angle.abs() / _commitAngle).clamp(0.0, 1.0);
          final away = (angle.abs() / _exitAngle).clamp(0.0, 1.0);
          return Stack(
            fit: StackFit.expand,
            children: [
              // Always a slot, so the card above keeps its place, and its
              // drag, as the next card comes and goes. Hidden at rest, so a
              // card turning over shows no word behind it.
              if (under != null && angle.abs() > _restAngle)
                Transform.scale(
                  scale: _deckScale + (1 - _deckScale) * away,
                  child: under,
                )
              else
                const SizedBox.shrink(),
              // Turns about a point below the card, so it swings on an arc.
              Transform.rotate(
                angle: angle,
                origin: Offset(0, _radius),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    child!,
                    if (lean > 0)
                      IgnorePointer(
                        child: Center(
                          child: Opacity(
                            opacity: lean,
                            child: Transform.scale(
                              scale: 0.86 + 0.14 * lean,
                              child: _Verdict(known: angle > 0),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
    // The progress bar, the card and the buttons are one group, each close to
    // the next and the lot set high in the room. The bar fills as far as the
    // card on show, to match the count in the title bar.
    final total = widget.ids.length;
    return Align(
      alignment: const Alignment(0, -0.9),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          StatProgress(value: total == 0 ? 0 : (_index + 1) / total),
          const SizedBox(height: _barGap),
          deck,
          const SizedBox(height: _buttonsGap),
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: PillButton(
                  style: PillButtonStyle.neutral,
                  expanded: true,
                  strongFeedback: true,
                  label: '不认识',
                  onPressed: () => _rate(known: false, haptic: false),
                ),
              ),
              Expanded(
                child: PillButton(
                  expanded: true,
                  strongFeedback: true,
                  label: '认识',
                  onPressed: () => _rate(known: true, haptic: false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The swing at which the card has just cleared the side of the screen. The
/// corner nearest the pivot, trailing the swing, is the last to go.
double _clearAngle(Size card, double radius) {
  final along = radius - card.height / 2;
  final across = card.width / 2;
  final reach = math.sqrt(along * along + across * across);
  final edge = card.width / 2 + _clearMargin;
  return math.atan2(across, along) + math.asin(math.min(1.0, edge / reach));
}

/// Turns between [front] and [back] about the card's upright middle.
class _FlipCard extends StatelessWidget {
  const _FlipCard({
    required this.turn,
    required this.front,
    required this.back,
  });

  final Animation<double> turn;
  final Widget front;
  final Widget back;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: turn,
      builder: (context, _) {
        final value = turn.value;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, _perspective)
            ..rotateY(value * math.pi),
          // Past edge-on the back shows, turned once more so it reads right.
          child: value < 0.5
              ? front
              : Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.rotationY(math.pi),
                  child: back,
                ),
        );
      },
    );
  }
}

class _FrontFace extends StatelessWidget {
  const _FrontFace({required this.word, required this.onSpeak});

  final Map<String, dynamic> word;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) {
    final italian = Text(
      italianoText(word, 'italian'),
      textAlign: TextAlign.center,
      style: AppTextStyle.largeTitle.of(context, emphasized: true),
    );
    final speaker = ElasticButton(
      child: IconButton(
        tooltip: '发音',
        onPressed: onSpeak,
        icon: GlyphIcon(
          AppGlyphs.pronunciation,
          size: 24,
          color: context.colorScheme.primary,
        ),
      ),
    );
    return DashboardCard(
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // The chips, the word and the hint each have a place of their own,
          // so a card too short for all three still shows the word; on its
          // side, the speaker sits beside the word rather than under it.
          final compact = constraints.maxHeight < _compactHeight;
          return Padding(
            padding: EdgeInsets.all(compact ? 14 : 20),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Align(
                  alignment: AlignmentDirectional.topStart,
                  child: _Chips(word: word),
                ),
                Center(
                  child: compact
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 8,
                          children: [
                            Flexible(child: italian),
                            speaker,
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 12,
                          children: [italian, speaker],
                        ),
                ),
                const Align(alignment: Alignment.bottomCenter, child: _Hint()),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BackFace extends StatelessWidget {
  const _BackFace({required this.word});

  final Map<String, dynamic> word;

  @override
  Widget build(BuildContext context) {
    final examples = [
      for (final item in italianoMaps(word['examples']))
        '${italianoText(item, 'italian')}\n${italianoText(item, 'chinese')}',
    ];
    final collocations = [
      for (final item in italianoMaps(word['collocations']))
        '${italianoText(item, 'italian')} — ${italianoText(item, 'chinese')}',
    ];
    final preposition = italianoText(word, 'preposition');
    final irregular = italianoText(word, 'irregular');
    final italian = Text(
      italianoText(word, 'italian'),
      style: AppTextStyle.body
          .of(context)
          .copyWith(color: context.colorScheme.onSurfaceVariant),
    );
    final chinese = Text(
      italianoText(word, 'chinese'),
      style: AppTextStyle.title1.of(context, emphasized: true),
    );
    return DashboardCard(
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // On its side, the word and its meaning stand to one side of the
          // examples rather than over them.
          final compact = constraints.maxHeight < _compactHeight;
          final inset = compact ? 14.0 : 20.0;
          // The examples run on to the card's foot and scroll, going soft
          // into the card at either end rather than stopping at a cut.
          final details = SoftEdgeScrollView(
            color: DashboardColors.of(context).card,
            padding: EdgeInsets.only(
              top: compact ? 0 : 12,
              bottom: inset - _backFootInset,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 18,
              children: [
                if (examples.isNotEmpty) _Section(title: '例句', lines: examples),
                if (collocations.isNotEmpty)
                  _Section(title: '搭配', lines: collocations),
                if (preposition.isNotEmpty)
                  _Section(title: '介词搭配', lines: [preposition]),
                if (irregular.isNotEmpty)
                  _Section(title: '不规则变化', lines: [irregular]),
              ],
            ),
          );
          return Padding(
            padding: EdgeInsets.fromLTRB(inset, inset, inset, _backFootInset),
            child: compact
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 24,
                    children: [
                      Expanded(
                        flex: 2,
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 6,
                            children: [italian, chinese],
                          ),
                        ),
                      ),
                      Expanded(flex: 3, child: details),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 6,
                    children: [
                      italian,
                      chinese,
                      Expanded(child: details),
                    ],
                  ),
          );
        },
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.word});

  final Map<String, dynamic> word;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final key in const ['pos', 'difficulty', 'category'])
          if (italianoText(word, key) case final label when label.isNotEmpty)
            DashboardChip(label: label),
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint();

  @override
  Widget build(BuildContext context) {
    return Text(
      '单击翻转，双击查看详细',
      textAlign: TextAlign.center,
      style: AppTextStyle.footnote
          .of(context)
          .copyWith(color: context.colorScheme.onSurfaceVariant),
    );
  }
}

/// What letting go now would record, stamped on the middle of the card as it
/// leans toward it. Opaque, so the word under it does not show through and
/// muddle it, and its words set level in the middle of the pill, with no
/// line spacing above or below to push them off it.
class _Verdict extends StatelessWidget {
  const _Verdict({required this.known});

  final bool known;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final color = known ? colorScheme.primary : colorScheme.error;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          color.withValues(alpha: 0.14),
          DashboardColors.of(context).card,
        ),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color, width: 2),
        boxShadow: [
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
        child: Text(
          known ? '认识' : '不认识',
          textAlign: TextAlign.center,
          textHeightBehavior: const TextHeightBehavior(
            applyHeightToFirstAscent: false,
            applyHeightToLastDescent: false,
            leadingDistribution: TextLeadingDistribution.even,
          ),
          style: AppTextStyle.title3
              .of(context, emphasized: true)
              .copyWith(color: color),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.lines});

  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTextStyle.caption1
              .of(context, emphasized: true)
              .copyWith(color: context.colorScheme.onSurfaceVariant),
        ),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(line, style: AppTextStyle.body.of(context)),
          ),
      ],
    );
  }
}

class _MissingCard extends StatelessWidget {
  const _MissingCard({required this.onSkip});

  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return DashboardCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('词条不存在', style: AppTextStyle.title3.of(context)),
          const SizedBox(height: 8),
          Text(
            '它可能已经被删除，跳过即可。',
            style: AppTextStyle.body
                .of(context)
                .copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          PillButton(label: '跳过', onPressed: onSkip),
        ],
      ),
    );
  }
}

/// The round's end: how many words were known, and how many not.
class _DoneBody extends StatelessWidget {
  const _DoneBody({
    required this.known,
    required this.unknown,
    required this.onClose,
  });

  final int known;
  final int unknown;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GlyphIcon(AppGlyphs.checkCircle, size: 56),
            const SizedBox(height: 16),
            Text('本组完成', style: AppTextStyle.title1.of(context)),
            const SizedBox(height: 8),
            Text(
              '认识 $known 个 · 不认识 $unknown 个',
              style: AppTextStyle.subheadline
                  .of(context)
                  .copyWith(color: context.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            PillButton(label: '返回', onPressed: onClose),
          ],
        ),
      ),
    );
  }
}

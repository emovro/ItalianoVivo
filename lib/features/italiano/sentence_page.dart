import 'dart:math' as math;

import 'package:juanjuan/data/italiano.dart';
import 'package:juanjuan/features/italiano/ai_settings_page.dart';
import 'package:juanjuan/features/italiano/italiano_providers.dart';
import 'package:juanjuan/features/italiano/italiano_ui.dart';
import 'package:juanjuan/features/italiano/pill_button.dart';
import 'package:juanjuan/features/italiano/thinking_star.dart';
import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:juanjuan/views/dashboard/style.dart';
import 'package:juanjuan/views/dashboard/widgets/card.dart';
import 'package:flutter/services.dart'
    show LengthLimitingTextInputFormatter, TextCapitalization;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A sentence the AI marks is at most this long, as the app's side holds it.
const _maxSentence = 300;

/// The words worth writing a sentence with, best first: those a sentence was
/// written wrong with, the latest first; then today's words, those being
/// learned, those known and the rest, each lot shuffled so that a different
/// word comes up each time.
List<int> sentenceWordIds(AppSnapshot snapshot, math.Random random) {
  final misses = snapshot.sentenceMisses;
  final today = snapshot.history[snapshot.todayKey];
  final raw = today is Map ? today['wordIds'] : null;
  final todayIds = {
    if (raw is List)
      for (final id in raw.whereType<num>()) id.toInt(),
  };
  final ranks = <int, List<int>>{};
  final missed = <int>[];
  for (final word in snapshot.words) {
    final id = italianoId(word);
    if (misses.containsKey(id)) {
      missed.add(id);
      continue;
    }
    final entry = snapshot.progress['$id'];
    final status = entry is Map ? entry['status']?.toString() : null;
    final rank = todayIds.contains(id)
        ? 0
        : switch (status) {
            'learning' => 1,
            'known' => 2,
            _ => 3,
          };
    (ranks[rank] ??= []).add(id);
  }
  missed.sort((a, b) => misses[b]!.compareTo(misses[a]!));
  return [
    ...missed,
    for (final rank in const [0, 1, 2, 3]) ...?ranks[rank]?..shuffle(random),
  ];
}

/// The least a word's type is shrunk to keep it on one line.
const _leastScale = 0.6;

/// The learn page's way into writing: a word to write a sentence with, and
/// nothing else. Pressed, the card grows into the page that marks the
/// sentence, carrying the word up to that page's title, sliding it there, and
/// back; another word is taken up on that page.
class SentenceCard extends ConsumerStatefulWidget {
  const SentenceCard({super.key});

  @override
  ConsumerState<SentenceCard> createState() => _SentenceCardState();
}

class _SentenceCardState extends ConsumerState<SentenceCard> {
  final _random = math.Random();
  final _cardKey = GlobalKey();
  final _wordKey = GlobalKey();

  // True while the page goes back into the card: the card leaves its place
  // empty until the page has come down into it, and the word its own until
  // the word has ridden back. Left undisposed, as the page may outlive the
  // card.
  final _out = ValueNotifier(false);
  final _away = ValueNotifier(false);

  // The word the page was opened on, which it carries back; one it went on
  // to instead is not carried, and shows with the rest of the card.
  int? _carried;
  AppSnapshot? _from;
  List<int> _ids = const [];
  var _index = 0;

  /// The word on show. A new snapshot, as each load brings, keeps it, so the
  /// card does not change words under the user's eyes.
  int? _current(AppSnapshot snapshot) {
    if (!identical(snapshot, _from)) {
      final kept = _ids.isEmpty ? null : _ids[_index % _ids.length];
      _from = snapshot;
      _ids = sentenceWordIds(snapshot, _random);
      _index = kept == null ? 0 : math.max(0, _ids.indexOf(kept));
    }
    return _ids.isEmpty ? null : _ids[_index % _ids.length];
  }

  /// Opens the page out of the card, the word riding up to its title.
  void _open(int id) {
    final card = _cardKey.currentContext;
    if (card != null) {
      _carried = id;
      PressOrigin.record(
        card,
        carry: _wordKey,
        away: _away,
        radius: DashboardCorner.card,
        out: _out,
      );
    }
    BaseNavigator.push<void>(context, SentencePage(wordId: id, onWord: _show));
  }

  /// Takes up the word the page went on to, so the card shows it on return.
  void _show(int id) {
    final index = _ids.indexOf(id);
    if (index >= 0 && mounted) {
      setState(() => _index = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final snapshot = ref.watch(italianoProvider).snapshot;
    final id = snapshot == null ? null : _current(snapshot);
    final word = id == null ? null : snapshot!.wordForId(id);
    final secondary = AppTextStyle.subheadline
        .of(context)
        .copyWith(color: colorScheme.onSurfaceVariant);
    final card = DashboardCard(
      key: _cardKey,
      onTap: id == null || word == null ? null : () => _open(id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DashboardCardHeader(title: '造句练习', chevron: word != null),
          const SizedBox(height: 12),
          if (word == null)
            Text('导入单词后就能造句', style: secondary)
          else ...[
            ValueListenableBuilder<bool>(
              valueListenable: _away,
              builder: (_, away, child) => Opacity(
                opacity: away && id == _carried ? 0 : 1,
                child: child,
              ),
              child: _FittedWord(
                italianoText(word, 'italian'),
                textKey: _wordKey,
                style: _wordStyle(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              italianoText(word, 'chinese'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: secondary,
            ),
          ],
        ],
      ),
    );
    return ValueListenableBuilder<bool>(
      valueListenable: _out,
      builder: (_, out, child) => Opacity(opacity: out ? 0 : 1, child: child),
      child: card,
    );
  }
}

/// The type a word is set in, on the card and as the page's title alike, so
/// the word only slides from the one to the other.
TextStyle _wordStyle(BuildContext context) => AppTextStyle.title2
    .of(context, emphasized: true)
    .copyWith(color: context.colorScheme.onSurface);

/// How wide [text] runs on one line in [style], at the text scale.
double _lineWidth(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// A word on one line, its type shrunk as far as [_leastScale] to fit, and cut
/// short past that. Shrunk in its type, not drawn smaller, as the line a page
/// carries to its title starts from the type it is set in.
class _FittedWord extends StatelessWidget {
  const _FittedWord(this.text, {required this.style, this.textKey});

  final String text;
  final TextStyle style;
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = _lineWidth(context, text, style);
        final scale = width <= constraints.maxWidth || width <= 0
            ? 1.0
            : math.max(_leastScale, constraints.maxWidth / width * 0.99);
        return Text(
          text,
          key: textKey,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: style.copyWith(fontSize: (style.fontSize ?? 14) * scale),
        );
      },
    );
  }
}

/// [FloatingCardTitle]'s layout without its carrying: for the page's title
/// once it has gone on to another word than the card's, which the card then
/// does not carry back, as it would carry the word it gave.
class _PlainTitle extends StatelessWidget {
  const _PlainTitle(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = _lineWidth(context, text, style);
        if (width * _leastScale > constraints.maxWidth) {
          return Text(
            text,
            style: style.copyWith(
              fontSize: (style.fontSize ?? 14) * _leastScale,
            ),
          );
        }
        return FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(text, style: style, maxLines: 1, softWrap: false),
        );
      },
    );
  }
}

/// Write a sentence with a word and have the AI mark it: what is right, what
/// is wrong and why, the sentence put right, and a more natural way to say
/// it. Another sentence, or another word, follows from there.
class SentencePage extends ConsumerStatefulWidget {
  const SentencePage({super.key, required this.wordId, this.onWord});

  final int wordId;

  /// Told each word the page goes on to after [wordId].
  final ValueChanged<int>? onWord;

  @override
  ConsumerState<SentencePage> createState() => _SentencePageState();
}

class _SentencePageState extends ConsumerState<SentencePage> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  final _random = math.Random();
  late int _wordId = widget.wordId;
  late final _shown = <int>{widget.wordId};
  var _checking = false;
  // Each marking asked for; one that comes back after another word was taken
  // up, or another sentence sent, is dropped.
  var _request = 0;
  Map<String, dynamic>? _result;
  String? _error;
  // Whether the error is put right in the AI settings, which a button opens.
  var _settingsError = false;
  String _checked = '';

  @override
  void initState() {
    super.initState();
    _controller.addListener(_edited);
    // Opened from the word's card, the page says the word once it is up.
    Future<void>.delayed(const Duration(milliseconds: 350), _sayWord);
  }

  /// Says the word the page is on.
  void _sayWord() {
    if (!mounted) {
      return;
    }
    final word = ref.read(italianoProvider).snapshot?.wordForId(_wordId);
    if (word != null) {
      speakWord(context, italianoText(word, 'italian'));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  // The button waits for something to mark.
  void _edited() => setState(() {});

  Future<void> _check() async {
    final sentence = _controller.text.trim();
    if (sentence.isEmpty || _checking) {
      return;
    }
    _focus.unfocus();
    Haptics.tap();
    final request = ++_request;
    setState(() {
      _checking = true;
      _error = null;
      _result = null;
      _checked = sentence;
    });
    try {
      final result = await ref
          .read(italianoProvider.notifier)
          .checkSentence(_wordId, sentence);
      // The marking moves the word up the order, or back down it, for the
      // next word asked for.
      if (mounted && request == _request) {
        setState(() => _result = result);
      }
    } catch (error) {
      if (mounted && request == _request) {
        setState(() {
          _error = italianoErrorText(error);
          _settingsError = italianoNeedsAiSettings(error);
        });
      }
    } finally {
      if (mounted && request == _request) {
        setState(() => _checking = false);
      }
    }
  }

  /// The AI settings, for an error they put right; back from them, the
  /// sentence is marked again.
  Future<void> _openSettings() async {
    await BaseNavigator.push<void>(context, const AiSettingsPage());
    if (mounted) {
      setState(() => _error = null);
      _check();
    }
  }

  void _again() {
    _request++;
    setState(() {
      _checking = false;
      _result = null;
      _error = null;
      _controller.clear();
    });
    _focus.requestFocus();
  }

  void _anotherWord() {
    final snapshot = ref.read(italianoProvider).snapshot;
    if (snapshot == null) {
      return;
    }
    final ids = sentenceWordIds(snapshot, _random)..remove(_wordId);
    if (ids.isEmpty) {
      return;
    }
    // The best word not yet shown here, so that the words written wrong come
    // first and the rest follow, rather than the same few coming back; once
    // every word has been, the round begins again.
    var next = ids.firstWhere((id) => !_shown.contains(id), orElse: () => -1);
    if (next < 0) {
      _shown
        ..clear()
        ..add(_wordId);
      next = ids.first;
    }
    _shown.add(next);
    _request++;
    setState(() {
      _wordId = next;
      _checking = false;
      _result = null;
      _error = null;
      _controller.clear();
    });
    widget.onWord?.call(_wordId);
    _sayWord();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final snapshot = ref.watch(italianoProvider).snapshot;
    final word = snapshot?.wordForId(_wordId);
    final italian = word == null ? '' : italianoText(word, 'italian');
    final chinese = word == null ? '' : italianoText(word, 'chinese');
    final secondary = AppTextStyle.subheadline
        .of(context)
        .copyWith(color: colorScheme.onSurfaceVariant);
    final text = _controller.text.trim();
    // Once a sentence is marked the button begins the next one; edited, the
    // sentence is marked again.
    final marked = _result != null && text == _checked;
    return Scaffold(
      title: '造句练习',
      // Kept in the bar, as on the word's own page, and off the card, whose
      // width is the word's.
      iconActions: [
        if (italian.isNotEmpty)
          IconButtonData(
            glyph: AppGlyphs.pronunciation,
            tooltip: '发音',
            onPressed: () => speakWord(context, italian),
          ),
        if ((snapshot?.words.length ?? 0) > 1)
          IconButtonData(
            glyph: AppGlyphs.refresh,
            tooltip: '换一个词',
            onPressed: _anotherWord,
          ),
      ],
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          16,
          context.sectionsTopPadding + 16,
          16,
          24 + context.bottomInset,
        ),
        children: [
          // The word and the sentence written with it, on one card; the word
          // has the card's whole width, so that a long one stays on a line.
          DashboardCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The word the card was opened on rides up to here; one gone
                // on to since is plain text.
                if (_wordId == widget.wordId)
                  FloatingCardTitle(italian, style: _wordStyle(context))
                else
                  _PlainTitle(italian, style: _wordStyle(context)),
                const SizedBox(height: 4),
                Text(chinese, style: secondary),
                const SizedBox(height: 14),
                ColoredBox(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                  child: const SizedBox(height: 0.5),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _controller,
                  focusNode: _focus,
                  minLines: 3,
                  maxLines: 6,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  autocorrect: false,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(_maxSentence),
                  ],
                  style: AppTextStyle.body
                      .of(context)
                      .copyWith(color: colorScheme.onSurface),
                  decoration: InputDecoration.collapsed(
                    hintText: '写一个句子…',
                    hintStyle: AppTextStyle.body
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          PillButton(
            label: _checking
                ? '批改中…'
                : marked
                ? '再写一句'
                : '批改',
            expanded: true,
            onPressed: _checking
                ? null
                : marked
                ? _again
                : text.isEmpty
                ? null
                : _check,
          ),
          if (_checking) ...[
            const SizedBox(height: 32),
            const Center(child: ThinkingStar()),
          ] else if (_error case final error?) ...[
            const SizedBox(height: 16),
            DashboardCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    error,
                    style: AppTextStyle.subheadline
                        .of(context)
                        .copyWith(color: colorScheme.error),
                  ),
                  if (_settingsError) ...[
                    const SizedBox(height: 14),
                    PillButton(
                      glyph: AppGlyphs.settings,
                      label: '去设置',
                      style: PillButtonStyle.neutral,
                      expanded: true,
                      onPressed: _openSettings,
                    ),
                  ],
                ],
              ),
            ),
          ] else if (_result case final result?) ...[
            const SizedBox(height: 16),
            _SentenceResult(result: result, sentence: _checked),
          ],
        ],
      ),
    );
  }
}

/// The AI's marking, as briefly as it goes: the verdict; the sentence put
/// right or, right as it was, what it means; each mistake with the rule
/// behind it; and a more natural way to say it, when there is one.
class _SentenceResult extends StatelessWidget {
  const _SentenceResult({required this.result, required this.sentence});

  final Map<String, dynamic> result;
  final String sentence;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final colors = DashboardColors.of(context);
    final verdict = result['verdict']?.toString();
    final (label, color) = switch (verdict) {
      'correct' => ('完全正确', colors.ok),
      'minor' => ('基本正确', colorScheme.primary),
      _ => ('需要修改', colorScheme.error),
    };
    final corrected = italianoText(result, 'corrected');
    final translation = italianoText(result, 'translation');
    final better = italianoText(result, 'better');
    final issues = [
      if (result['issues'] case final List list)
        for (final item in list)
          if (item is Map) item.map((key, value) => MapEntry('$key', value)),
    ];
    // The AI's word on the sentence says again what its mistakes say, so it
    // shows only when no mistake is listed to say it.
    final comment = issues.isEmpty && verdict != 'correct'
        ? italianoText(result, 'comment')
        : '';
    final changed = corrected.isNotEmpty && corrected != sentence;
    final body = AppTextStyle.body.of(context);
    final secondary = AppTextStyle.subheadline
        .of(context)
        .copyWith(color: colorScheme.onSurfaceVariant);
    return DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          _Badge(label: label, color: color),
          if (changed || translation.isNotEmpty || comment.isNotEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                if (changed)
                  Text(
                    corrected,
                    style: body.copyWith(
                      color: colors.ok,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if (translation.isNotEmpty) Text(translation, style: secondary),
                if (comment.isNotEmpty) Text(comment, style: secondary),
              ],
            ),
          if (issues.isNotEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [for (final issue in issues) _Issue(issue: issue)],
            ),
          if (better.isNotEmpty && better != corrected)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  '更地道',
                  style: AppTextStyle.caption1
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
                Text(better, style: body),
              ],
            ),
        ],
      ),
    );
  }
}

/// One mistake: what was written struck through, what it should be, and the
/// rule behind it.
class _Issue extends StatelessWidget {
  const _Issue({required this.issue});

  final Map<String, dynamic> issue;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final colors = DashboardColors.of(context);
    final body = AppTextStyle.body.of(context);
    final wrong = italianoText(issue, 'wrong');
    final right = italianoText(issue, 'right');
    final reason = italianoText(issue, 'reason');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        if (wrong.isNotEmpty || right.isNotEmpty)
          Text.rich(
            TextSpan(
              children: [
                if (wrong.isNotEmpty)
                  TextSpan(
                    text: wrong,
                    style: body.copyWith(
                      color: colorScheme.error,
                      decoration: TextDecoration.lineThrough,
                      decorationColor: colorScheme.error,
                    ),
                  ),
                if (wrong.isNotEmpty && right.isNotEmpty)
                  TextSpan(
                    text: '  →  ',
                    style: body.copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                if (right.isNotEmpty)
                  TextSpan(
                    text: right,
                    style: body.copyWith(
                      color: colors.ok,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        if (reason.isNotEmpty)
          Text(
            reason,
            style: AppTextStyle.subheadline
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
      ],
    );
  }
}

/// The verdict, as a small pill in its colour.
class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: Color.alphaBlend(
          color.withValues(alpha: 0.14),
          DashboardColors.of(context).card,
        ),
        shape: AppShape.full,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        child: Text(
          label,
          style: AppTextStyle.footnote
              .of(context, emphasized: true)
              .copyWith(color: color),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:juanjuan/data/italiano.dart';
import 'package:juanjuan/features/italiano/italiano_providers.dart';
import 'package:juanjuan/features/italiano/italiano_ui.dart';
import 'package:juanjuan/features/italiano/pill_button.dart';
import 'package:juanjuan/features/italiano/stats_charts.dart';
import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:juanjuan/views/dashboard/style.dart';
import 'package:juanjuan/views/dashboard/widgets/card.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum _Kind { choice, reorder, typing }

/// One question about one word. A choice has [options] and the index of the
/// right one; a reorder has its words in [options], shuffled, and [tokens], in
/// the order they belong; a typed answer may take any of the forms in
/// [accepted].
class _Exercise {
  const _Exercise.choice({
    required this.wordId,
    required this.prompt,
    this.hint = '',
    required this.options,
    required this.answer,
    this.note = '',
    this.isWord = false,
    this.speak = '',
  }) : kind = _Kind.choice,
       tokens = const [],
       accepted = const [];

  const _Exercise.reorder({
    required this.wordId,
    required this.prompt,
    required this.options,
    required this.tokens,
  }) : kind = _Kind.reorder,
       hint = '',
       note = '',
       answer = -1,
       isWord = false,
       speak = '',
       accepted = const [];

  const _Exercise.typing({
    required this.wordId,
    required this.prompt,
    this.hint = '',
    required this.accepted,
    this.speak = '',
  }) : kind = _Kind.typing,
       options = const [],
       tokens = const [],
       note = '',
       answer = -1,
       isWord = true;

  final _Kind kind;
  final int wordId;
  final String prompt;
  final String hint;
  final List<String> options;
  final int answer;
  final List<String> tokens;
  final List<String> accepted;

  /// Whether the prompt is a single word, which is set large, rather than a
  /// sentence.
  final bool isWord;

  /// Read out when the question comes up: a question asked by ear.
  final String speak;

  /// Said after the answer, whichever it was.
  final String note;
}

/// Makes questions out of what the library holds about a word: the ones the AI
/// wrote when it read the word, and the ones the words and their examples are
/// enough for by themselves, so that a word imported before there were any
/// still has something to ask.
class _Maker {
  _Maker(List<Map<String, dynamic>> library, this.random, this.language) {
    for (final word in library) {
      if (italianoText(word, 'italian').isNotEmpty) {
        _pool.add(word);
        (_byPos[italianoText(word, 'pos')] ??= []).add(word);
      }
    }
  }

  final math.Random random;
  final Language language;

  /// The words that can stand as a wrong answer, and the same by part of speech.
  final _pool = <Map<String, dynamic>>[];
  final _byPos = <String, List<Map<String, dynamic>>>{};

  /// The word without its article.
  String core(String text) => language.withoutArticle(text);

  /// The other words in a random order, those of the same part of speech first,
  /// so that a noun is not picked out from among verbs. They are drawn only as
  /// they are asked for, since a question takes the first few: shuffling the
  /// whole library for every question held up the page as it opened.
  Iterable<Map<String, dynamic>> _others(Map<String, dynamic> word) sync* {
    final id = italianoId(word);
    final pos = italianoText(word, 'pos');
    if (_byPos[pos] case final same? when pos.isNotEmpty) {
      for (final other in _drawn(same)) {
        if (italianoId(other) != id) {
          yield other;
        }
      }
    }
    for (final other in _drawn(_pool)) {
      if (italianoId(other) != id &&
          (pos.isEmpty || italianoText(other, 'pos') != pos)) {
        yield other;
      }
    }
  }

  /// [items] in a random order, each drawn as it is asked for.
  Iterable<T> _drawn<T>(List<T> items) sync* {
    final left = [...items];
    for (var end = left.length; end > 0; end--) {
      final pick = random.nextInt(end);
      yield left[pick];
      left[pick] = left[end - 1];
    }
  }

  /// Up to [count] of [texts] that differ from each other and from [except].
  List<String> _distinct(
    Iterable<String> texts, {
    required Set<String> except,
  }) {
    final seen = {for (final text in except) text.toLowerCase()};
    final found = <String>[];
    for (final text in texts) {
      final trimmed = text.trim();
      if (trimmed.isNotEmpty && seen.add(trimmed.toLowerCase())) {
        found.add(trimmed);
        if (found.length == 3) {
          break;
        }
      }
    }
    return found;
  }

  _Exercise? meaning(Map<String, dynamic> word) {
    final italian = italianoText(word, 'italian');
    final chinese = italianoText(word, 'chinese');
    if (italian.isEmpty || chinese.isEmpty) {
      return null;
    }
    final others = _distinct(
      _others(word).map((other) => italianoText(other, 'italian')),
      except: {italian},
    );
    if (others.length < 2) {
      return null;
    }
    final options = [italian, ...others]..shuffle(random);
    return _Exercise.choice(
      wordId: italianoId(word),
      isWord: true,
      prompt: chinese,
      hint: italianoText(word, 'pos'),
      options: options,
      answer: options.indexOf(italian),
    );
  }

  _Exercise? reverse(Map<String, dynamic> word) {
    final italian = italianoText(word, 'italian');
    final chinese = italianoText(word, 'chinese');
    if (italian.isEmpty || chinese.isEmpty) {
      return null;
    }
    final others = _distinct(
      _others(word).map((other) => italianoText(other, 'chinese')),
      except: {chinese},
    );
    if (others.length < 2) {
      return null;
    }
    final options = [chinese, ...others]..shuffle(random);
    return _Exercise.choice(
      wordId: italianoId(word),
      isWord: true,
      prompt: italian,
      hint: italianoText(word, 'pos'),
      options: options,
      answer: options.indexOf(chinese),
    );
  }

  /// A question the AI wrote when it read the word, if it wrote one of [kind]
  /// that holds together.
  _Exercise? _written(Map<String, dynamic> word, String kind) {
    for (final item in italianoMaps(word['quiz'])) {
      if (italianoText(item, 'kind') != kind) {
        continue;
      }
      final prompt = italianoText(item, 'prompt');
      final answer = italianoText(item, 'answer');
      final raw = item['options'];
      final options = raw is List
          ? [for (final option in raw) option.toString()]
          : <String>[];
      if (prompt.isEmpty || options.length < 2 || !options.contains(answer)) {
        continue;
      }
      final shuffled = [...options]..shuffle(random);
      return _Exercise.choice(
        wordId: italianoId(word),
        prompt: prompt,
        hint: kind == 'cloze' ? italianoText(word, 'chinese') : '',
        options: shuffled,
        answer: shuffled.indexOf(answer),
        note: italianoText(item, 'note'),
      );
    }
    return null;
  }

  /// An example with the word blanked out of it, where it stands as written.
  _Exercise? _blanked(Map<String, dynamic> word) {
    final target = core(italianoText(word, 'italian'));
    if (target.length < 3) {
      return null;
    }
    final pattern = RegExp(
      '(?<![\\p{L}])${RegExp.escape(target)}(?![\\p{L}])',
      caseSensitive: false,
      unicode: true,
    );
    for (final example in italianoMaps(word['examples'])) {
      final sentence = italianoText(example, 'italian');
      final match = pattern.firstMatch(sentence);
      if (match == null) {
        continue;
      }
      final others = _distinct(
        _others(word).map((other) => core(italianoText(other, 'italian'))),
        except: {target},
      );
      if (others.length < 2) {
        return null;
      }
      final found = match.group(0)!;
      final options = [found, ...others]..shuffle(random);
      return _Exercise.choice(
        wordId: italianoId(word),
        prompt: sentence.replaceRange(match.start, match.end, '____'),
        hint: italianoText(example, 'chinese'),
        options: options,
        answer: options.indexOf(found),
      );
    }
    return null;
  }

  _Exercise? reorder(Map<String, dynamic> word) {
    for (final example in italianoMaps(word['examples'])) {
      final sentence = italianoText(example, 'italian').trim();
      final tokens = sentence.split(RegExp(r'\s+'));
      if (tokens.length < 3 || tokens.length > 10) {
        continue;
      }
      final shuffled = [...tokens];
      for (var i = 0; i < 8 && listEquals(shuffled, tokens); i++) {
        shuffled.shuffle(random);
      }
      if (listEquals(shuffled, tokens)) {
        continue;
      }
      final chinese = italianoText(example, 'chinese');
      return _Exercise.reorder(
        wordId: italianoId(word),
        prompt: chinese.isEmpty ? '把单词排成一句话' : chinese,
        options: shuffled,
        tokens: tokens,
      );
    }
    return null;
  }

  /// What goes before the word's core: its article, if it has one.
  String article(String text) {
    final trimmed = text.trim().replaceAll('’', "'");
    return trimmed.substring(0, trimmed.length - core(trimmed).length).trim();
  }

  /// What a question asking for the word itself says under its meaning: what
  /// kind of word it is, and the article it takes.
  String _spellHint(Map<String, dynamic> word) {
    final taken = article(italianoText(word, 'italian'));
    return [
      if (italianoText(word, 'pos') case final pos when pos.isNotEmpty) pos,
      if (taken.isNotEmpty) '冠词 $taken',
    ].join(' · ');
  }

  /// Hearing the word read out and picking it from among others.
  _Exercise? listening(Map<String, dynamic> word) {
    final italian = italianoText(word, 'italian');
    if (italian.isEmpty) {
      return null;
    }
    final others = _distinct(
      _others(word).map((other) => italianoText(other, 'italian')),
      except: {italian},
    );
    if (others.length < 2) {
      return null;
    }
    final options = [italian, ...others]..shuffle(random);
    return _Exercise.choice(
      wordId: italianoId(word),
      prompt: '听一听，选出你听到的词',
      options: options,
      answer: options.indexOf(italian),
      speak: italian,
    );
  }

  /// Writing the word out, with or without its article, as its meaning asks.
  _Exercise? typing(Map<String, dynamic> word) {
    final italian = italianoText(word, 'italian').trim();
    final chinese = italianoText(word, 'chinese');
    if (italian.isEmpty || chinese.isEmpty || italian.length > 30) {
      return null;
    }
    return _Exercise.typing(
      wordId: italianoId(word),
      prompt: chinese,
      hint: _spellHint(word),
      accepted: {italian, core(italian)}.toList(),
    );
  }

  /// Hearing the word read out and writing it down.
  _Exercise? dictation(Map<String, dynamic> word) {
    final italian = italianoText(word, 'italian').trim();
    if (italian.isEmpty || italian.length > 30) {
      return null;
    }
    return _Exercise.typing(
      wordId: italianoId(word),
      prompt: '听写：写出你听到的词',
      accepted: {italian, core(italian)}.toList(),
      speak: italian,
    );
  }

  /// The questions [word] can be asked, in the order they come: knowing it
  /// seen or heard, writing it out from its meaning or by ear, then using it
  /// in a sentence.
  List<List<_Exercise>> tiers(Map<String, dynamic> word) => [
    [?meaning(word), ?reverse(word), ?listening(word)],
    [?typing(word), ?dictation(word)],
    [
      ?(_written(word, 'cloze') ?? _blanked(word)),
      ?_written(word, 'spot'),
      ?reorder(word),
    ],
  ];

  /// Up to [count] of the questions in [tiers]: one from each tier in turn,
  /// so the questions about a word differ and those most wanted come first,
  /// then more of the rest at random.
  List<_Exercise> pick(List<List<_Exercise>> tiers, int count) {
    // With one question a word, half the words are asked to write it out
    // rather than to know it among others.
    if (count == 1 &&
        tiers.length > 1 &&
        tiers[0].isNotEmpty &&
        tiers[1].isNotEmpty &&
        random.nextBool()) {
      return [tiers[1][random.nextInt(tiers[1].length)]];
    }
    final firsts = <(int, _Exercise)>[];
    final rest = <(int, _Exercise)>[];
    for (final (tier, items) in tiers.indexed) {
      final shuffled = [...items]..shuffle(random);
      for (final (i, item) in shuffled.indexed) {
        (i == 0 ? firsts : rest).add((tier, item));
      }
    }
    rest.shuffle(random);
    final chosen = [...firsts, ...rest].take(count).toList()
      ..sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final (_, item) in chosen) item];
  }
}

/// A word's turn in the session: which question, and which time round.
class _Turn {
  const _Turn(this.exercise, this.attempt);

  final _Exercise exercise;
  final int attempt;
}

enum _Mark { none, right, wrong, dim }

/// Reviews [ids] by asking about them, not by showing them: a meaning to place,
/// a word to hear, a word to write out from its meaning or by ear, a blank to
/// fill, a sentence to put in order. Each word is asked a few different ways, the
/// easy ones first, round by round through the words; one answered wrong comes
/// back once more a few questions later, asked another way.
class PracticePage extends ConsumerStatefulWidget {
  const PracticePage({super.key, required this.ids, required this.title});

  final List<int> ids;
  final String title;

  @override
  ConsumerState<PracticePage> createState() => _PracticePageState();
}

class _PracticePageState extends ConsumerState<PracticePage> {
  static const _advanceAfter = Duration(milliseconds: 700);
  static const _comesBackAfter = 3;
  static const _triesPerWord = 2;

  // About how many questions a session asks: a few about each word, fewer
  // each when there are many, and never none.
  static const _sessionLength = 40;
  static const _mostPerWord = 4;

  late final List<_Turn> _queue;
  late final Language _language;
  final _options = <int, List<_Exercise>>{};
  final _rated = <int>{};
  final _typed = TextEditingController();
  final _random = math.Random();
  Timer? _advance;

  var _at = 0;
  var _asked = 0;
  var _right = 0;
  var _answered = false;
  var _correct = false;
  int? _picked;
  var _placed = <int>[];

  @override
  void initState() {
    super.initState();
    final snapshot = ref.read(italianoProvider).snapshot;
    _language = snapshot?.language ?? Italiano.language;
    final maker = _Maker(snapshot?.words ?? const [], _random, _language);
    final words = [for (final id in widget.ids) ?snapshot?.wordForId(id)];
    final perWord = words.isEmpty
        ? 0
        : (_sessionLength / words.length).ceil().clamp(1, _mostPerWord);
    final asked = <List<_Exercise>>[];
    for (final word in words) {
      final tiers = maker.tiers(word);
      final all = [for (final tier in tiers) ...tier];
      if (all.isEmpty) {
        continue;
      }
      _options[italianoId(word)] = all;
      asked.add(maker.pick(tiers, perWord));
    }
    // Round by round: every word once a round, its easier questions in the
    // earlier rounds, and never the same word twice in a row.
    final turns = <_Turn>[];
    for (var round = 0; round < perWord; round++) {
      final batch = [
        for (final questions in asked)
          if (round < questions.length) _Turn(questions[round], 0),
      ]..shuffle(_random);
      if (turns.isNotEmpty &&
          batch.length > 1 &&
          batch.first.exercise.wordId == turns.last.exercise.wordId) {
        batch.add(batch.removeAt(0));
      }
      turns.addAll(batch);
    }
    _queue = turns;
    WidgetsBinding.instance.addPostFrameCallback((_) => _readOut());
  }

  @override
  void dispose() {
    _advance?.cancel();
    _typed.dispose();
    super.dispose();
  }

  /// Reads out the question asked by ear, as it comes up.
  void _readOut() {
    if (!mounted || _at >= _queue.length) {
      return;
    }
    final text = _queue[_at].exercise.speak;
    if (text.isNotEmpty) {
      unawaited(_say(text));
    }
  }

  // Without the sound the question still stands on its choices.
  Future<void> _say(String text) => Italiano.speak(text);

  _Exercise get _exercise => _queue[_at].exercise;

  void _pick(int index) {
    if (_answered) {
      return;
    }
    _settle(index == _exercise.answer, picked: index);
  }

  void _place(int index) {
    if (_answered || _placed.contains(index)) {
      return;
    }
    setState(() => _placed = [..._placed, index]);
  }

  /// Checks the sentence once every word is down, not as the last one lands:
  /// a slip of the finger on the way should not count against the word.
  void _check() {
    final exercise = _exercise;
    if (_answered || _placed.length != exercise.options.length) {
      return;
    }
    final built = [for (final i in _placed) exercise.options[i]];
    _settle(listEquals(built, exercise.tokens));
  }

  void _checkTyped() {
    final exercise = _exercise;
    final typed = _language.plain(_typed.text);
    if (_answered || typed.isEmpty) {
      return;
    }
    _settle(exercise.accepted.any((form) => _language.plain(form) == typed));
  }

  void _unplace(int index) {
    if (_answered) {
      return;
    }
    setState(() => _placed = [..._placed]..remove(index));
  }

  void _settle(bool correct, {int? picked}) {
    final turn = _queue[_at];
    final id = turn.exercise.wordId;
    setState(() {
      _picked = picked;
      _answered = true;
      _correct = correct;
      _asked++;
      if (correct) {
        _right++;
      }
    });
    if (correct) {
      Haptics.confirm();
    } else {
      Haptics.error();
    }
    // The first answer a word gets is the one that counts for its progress.
    unawaited(_saveRating(id, correct));
    if (correct) {
      _advance = Timer(_advanceAfter, _next);
      return;
    }
    if (turn.attempt + 1 < _triesPerWord) {
      // Back again a few questions on, asked another way if there is one.
      final others = [
        for (final exercise in _options[id]!)
          if (!identical(exercise, turn.exercise)) exercise,
      ];
      final next = others.isEmpty
          ? turn.exercise
          : others[_random.nextInt(others.length)];
      final place = math.min(_at + 1 + _comesBackAfter, _queue.length);
      _queue.insert(place, _Turn(next, turn.attempt + 1));
    }
  }

  Future<void> _saveRating(int id, bool correct) async {
    if (!_rated.add(id)) return;
    final notifier = ref.read(italianoProvider.notifier);
    if (await notifier.rateWord(id: id, known: correct)) return;
    _rated.remove(id);
    if (!mounted) return;
    if (ref.read(italianoProvider).error case final error?) {
      notifier.clearError();
      showNotice(context, error, error: true);
    }
  }

  void _next() {
    _advance?.cancel();
    if (!mounted) {
      return;
    }
    setState(() {
      _at++;
      _picked = null;
      _placed = [];
      _answered = false;
      _correct = false;
    });
    _typed.clear();
    if (_at >= _queue.length) {
      Haptics.success();
    } else {
      _readOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      title: widget.title,
      body: _queue.isEmpty
          ? _buildEmpty(context)
          : _at >= _queue.length
          ? _buildDone(context)
          : _buildQuestion(context),
    );
  }

  Widget _buildQuestion(BuildContext context) {
    final exercise = _exercise;
    // From the top, under the bar: question, then what goes with it. Neither
    // is pushed to the foot of the page.
    return ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        context.contentTopPadding,
        20,
        24 + context.bottomInset,
      ),
      // Everything keeps to the one left edge: the question, its hint, the
      // choices, the line a sentence is built on and the words for it.
      children: [
        _buildProgress(context),
        const SizedBox(height: 26),
        _buildHero(context, exercise),
        const SizedBox(height: 24),
        ...switch (exercise.kind) {
          _Kind.reorder => [_buildReorder(context, exercise)],
          _Kind.typing => [_buildTyping(context, exercise)],
          _Kind.choice => [
            _buildOptions(exercise),
            // A right answer says nothing: the tile turns green and the next
            // question comes. A wrong one stops to be looked at.
            if (_answered && !_correct) ...[
              const SizedBox(height: 14),
              _buildWrong(context, exercise),
            ],
          ],
        },
      ],
    );
  }

  Widget _buildProgress(BuildContext context) {
    return Row(
      children: [
        Expanded(child: StatProgress(value: _at / _queue.length)),
        const SizedBox(width: 14),
        Text(
          '${_at + 1}/${_queue.length}',
          style: AppTextStyle.footnote
              .of(context)
              .copyWith(color: context.colorScheme.onSurfaceVariant)
              .toTabular,
        ),
      ],
    );
  }

  Widget _buildHero(BuildContext context, _Exercise exercise) {
    final colorScheme = context.colorScheme;
    final colors = DashboardColors.of(context);
    // A question asked by ear: what to do, and the word to hear again.
    if (exercise.speak.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            exercise.prompt,
            style: AppTextStyle.headline
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurface),
          ),
          const SizedBox(height: 14),
          PillButton(
            glyph: AppGlyphs.pronunciation,
            label: '再听一次',
            style: PillButtonStyle.neutral,
            onPressed: () => _say(exercise.speak),
          ),
        ],
      );
    }
    final style =
        (exercise.isWord
                ? AppTextStyle.title3
                      .of(context, emphasized: true)
                      .copyWith(fontSize: 26, height: 1.25)
                : AppTextStyle.headline
                      .of(context)
                      .copyWith(fontSize: 19, height: 1.55))
            .copyWith(color: colorScheme.onSurface);
    final parts = exercise.prompt.split(RegExp(r'_{2,}'));
    final Widget prompt;
    // Only a choice has the word that fills a blank.
    if (parts.length < 2 ||
        exercise.kind != _Kind.choice ||
        exercise.answer < 0) {
      prompt = Text(exercise.prompt, style: style);
    } else {
      final answer = exercise.options[exercise.answer];
      final filled = _answered ? answer : null;
      final accent = filled == null
          ? colorScheme.primary
          : _correct
          ? colors.ok
          : colorScheme.error;
      // The blank is as wide as the word that goes in it, so that a short word
      // does not leave a gap to rattle in and a long one is not squeezed.
      final measuring = TextPainter(
        text: TextSpan(text: answer, style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final width = measuring.width;
      measuring.dispose();
      prompt = Text.rich(
        TextSpan(
          style: style,
          children: [
            for (var i = 0; i < parts.length; i++) ...[
              TextSpan(text: parts[i]),
              if (i < parts.length - 1)
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: _Gap(
                    word: filled,
                    color: accent,
                    style: style,
                    width: width + 26,
                  ),
                ),
            ],
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        prompt,
        if (exercise.hint.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            exercise.hint,
            style: AppTextStyle.subheadline
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ],
    );
  }

  Widget _buildOptions(_Exercise exercise) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < exercise.options.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
            child: Appear(
              key: ValueKey('$_at-$i'),
              index: i,
              child: _OptionTile(
                letter: String.fromCharCode(65 + i),
                label: exercise.options[i],
                mark: !_answered
                    ? _Mark.none
                    : i == exercise.answer
                    ? _Mark.right
                    : i == _picked
                    ? _Mark.wrong
                    : _Mark.dim,
                onTap: _answered ? null : () => _pick(i),
              ),
            ),
          ),
      ],
    );
  }

  /// Where each word of a wrong sentence belongs, by the number of its place
  /// in the right one; null for a word already where it should be.
  List<int?> _belongs(_Exercise exercise) {
    final built = [for (final i in _placed) exercise.options[i]];
    final result = List<int?>.filled(built.length, null);
    // The places still wanting a word: those the right word is not in.
    final open = [
      for (var j = 0; j < built.length; j++)
        if (built[j] != exercise.tokens[j]) j,
    ];
    for (var i = 0; i < built.length; i++) {
      if (built[i] == exercise.tokens[i]) {
        continue;
      }
      // A misplaced word goes to the first open place that wants it.
      final at = open.indexWhere((j) => exercise.tokens[j] == built[i]);
      if (at >= 0) {
        result[i] = open.removeAt(at) + 1;
      }
    }
    return result;
  }

  /// Putting words in order: the sentence goes down on ruled lines, the words
  /// are taken from a tray under them, and a button checks it once every word
  /// is down. A wrong sentence is not answered with the right one: each word
  /// out of place carries the number of the place it belongs in, and the rest
  /// stay green.
  Widget _buildReorder(BuildContext context, _Exercise exercise) {
    final all = exercise.options.length;
    final wrong = _answered && !_correct;
    final belongs = wrong ? _belongs(exercise) : const <int?>[];
    final well = _Lines(
      rows: ((all + 3) ~/ 4).clamp(2, 4),
      tint: _answered && _correct ? DashboardColors.of(context).ok : null,
      children: [
        for (var k = 0; k < _placed.length; k++)
          _Pop(
            key: ValueKey('placed-$_at-${_placed[k]}'),
            child: _Token(
              label: exercise.options[_placed[k]],
              style: !_answered
                  ? _TokenStyle.placed
                  : !wrong || exercise.options[_placed[k]] == exercise.tokens[k]
                  ? _TokenStyle.right
                  : _TokenStyle.wrong,
              badge: wrong && k < belongs.length ? belongs[k] : null,
              onTap: _answered ? null : () => _unplace(_placed[k]),
            ),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        wrong ? Pulse(shake: true, child: well) : well,
        if (!_answered) ...[
          const SizedBox(height: 22),
          // The words run from the page's one left edge, as text does, not in
          // centred rows of every length.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < all; i++)
                _Token(
                  label: exercise.options[i],
                  // The place a word was taken from is left as a hollow, so
                  // that the rest of the tray does not shift.
                  style: _placed.contains(i)
                      ? _TokenStyle.hollow
                      : _TokenStyle.bank,
                  onTap: _placed.contains(i) ? null : () => _place(i),
                ),
            ],
          ),
        ],
        if (!_answered || wrong) ...[
          const SizedBox(height: 22),
          if (!_answered)
            PillButton(
              label: '检查',
              expanded: true,
              strongFeedback: true,
              onPressed: _placed.length == all ? _check : null,
            )
          else
            PillButton(label: '继续', expanded: true, onPressed: _next),
        ],
      ],
    );
  }

  /// Writing a word out: a field for it and a button that checks it, the
  /// keyboard's own done too. A wrong answer shows the word as it is written.
  Widget _buildTyping(BuildContext context, _Exercise exercise) {
    final colorScheme = context.colorScheme;
    final colors = DashboardColors.of(context);
    final wrong = _answered && !_correct;
    final tone = !_answered
        ? null
        : _correct
        ? colors.ok
        : colorScheme.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashboardBlock(
          radius: 20,
          color: tone == null
              ? colorScheme.onSurface.withValues(alpha: 0.05)
              : tone.withValues(alpha: 0.1),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: TextField(
            key: ValueKey('typing-$_at'),
            controller: _typed,
            autofocus: true,
            autocorrect: false,
            enabled: !_answered,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _checkTyped(),
            style: AppTextStyle.title3
                .of(context, emphasized: true)
                .copyWith(color: tone ?? colorScheme.onSurface),
            // Bare text in the block, without a field's own outline in it.
            decoration: InputDecoration.collapsed(
              hintText: '写出${_language.name}',
              hintStyle: AppTextStyle.title3
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ),
        ),
        if (wrong) ...[
          const SizedBox(height: 16),
          _buildAnswerShown(context, exercise.accepted.first),
        ],
        if (!_answered || wrong) ...[
          const SizedBox(height: 22),
          if (!_answered)
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _typed,
              builder: (context, value, _) => PillButton(
                label: '检查',
                expanded: true,
                strongFeedback: true,
                onPressed: value.text.trim().isEmpty ? null : _checkTyped,
              ),
            )
          else
            PillButton(label: '继续', expanded: true, onPressed: _next),
        ],
      ],
    );
  }

  /// The word as it should have been, under an answer that was not.
  Widget _buildAnswerShown(BuildContext context, String answer) {
    final colorScheme = context.colorScheme;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '正确答案  ',
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
          TextSpan(
            text: answer,
            style: AppTextStyle.headline
                .of(context, emphasized: true)
                .copyWith(color: DashboardColors.of(context).ok),
          ),
        ],
      ),
    );
  }

  /// What a wrong choice stops for: the reason, if there is one, and the way
  /// on. The tiles have already said which was right.
  Widget _buildWrong(BuildContext context, _Exercise exercise) {
    final colorScheme = context.colorScheme;
    final button = PillButton(label: '继续', expanded: true, onPressed: _next);
    return Appear(
      key: ValueKey('wrong-$_at'),
      index: 0,
      child: exercise.note.isEmpty
          ? button
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DashboardBlock(
                  radius: 24,
                  color: colorScheme.onSurface.withValues(alpha: 0.06),
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                  child: Text(
                    exercise.note,
                    style: AppTextStyle.subheadline
                        .of(context)
                        .copyWith(color: colorScheme.onSurface, height: 1.45),
                  ),
                ),
                const SizedBox(height: 14),
                button,
              ],
            ),
    );
  }

  /// What a session with no question to ask says.
  Widget _buildEmpty(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 40 + context.bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '这些词暂时没法出题',
              textAlign: TextAlign.center,
              style: AppTextStyle.title3.of(context, emphasized: true),
            ),
            const SizedBox(height: 8),
            Text(
              '词库里还没有足够的词或例句。',
              textAlign: TextAlign.center,
              style: AppTextStyle.subheadline
                  .of(context)
                  .copyWith(color: context.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            PillButton(
              label: '返回',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }

  /// The end of a session: how much of it was answered right, in a ring, and
  /// the way back.
  Widget _buildDone(BuildContext context) {
    final colorScheme = context.colorScheme;
    final percent = _asked == 0 ? 0 : (_right / _asked * 100).round();
    return Center(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, 24, 24, 40 + context.bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StatRing(
              known: _right,
              learning: _asked - _right,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$percent',
                          style: AppTextStyle.largeTitle
                              .of(context, emphasized: true)
                              .toTabular,
                        ),
                        TextSpan(
                          text: '%',
                          style: AppTextStyle.subheadline.of(context),
                        ),
                      ],
                    ),
                    style: TextStyle(color: colorScheme.onSurface),
                  ),
                  Text(
                    '正确率',
                    style: AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),
            PillButton(
              label: '返回',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

/// The blank in a sentence, as wide as the word that fills it: that word is put
/// there, in the color of how it went, once the question has been answered.
class _Gap extends StatelessWidget {
  const _Gap({
    required this.word,
    required this.color,
    required this.style,
    required this.width,
  });

  final String? word;
  final Color color;
  final TextStyle style;
  final double width;

  @override
  Widget build(BuildContext context) {
    // Exactly a line of the sentence high, so the line it sits in is no
    // taller than the others and the word put in it lies level with theirs.
    final line =
        MediaQuery.textScalerOf(context).scale(style.fontSize ?? 17) *
        (style.height ?? 1.2);
    return AnimatedContainer(
      duration: context.motionDuration(const Duration(milliseconds: 220)),
      curve: Curves.easeOutCubic,
      width: width,
      height: line,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        shape: AppShape.all(12),
        color: color.withValues(alpha: 0.13),
      ),
      child: word == null
          ? null
          : Text(
              word!,
              maxLines: 1,
              softWrap: false,
              style: style.copyWith(color: color),
            ),
    );
  }
}

/// A choice: a letter, the words, and once answered a mark. The right one goes
/// green with a pop, a wrong pick red with a shake, and the rest fade back.
class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.letter,
    required this.label,
    required this.mark,
    required this.onTap,
  });

  final String letter;
  final String label;
  final _Mark mark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final colors = DashboardColors.of(context);
    final accent = switch (mark) {
      _Mark.right => colors.ok,
      _Mark.wrong => colorScheme.error,
      _ => null,
    };
    final shape = AppShape.all(24);
    Widget tile = DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape,
        shadows: mark == _Mark.dim ? null : DashboardShadows.e1(context),
      ),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(
          shape: accent == null
              ? shape
              : shape.copyWith(side: BorderSide(color: accent, width: 2)),
        ),
        child: DashboardBlock(
          radius: 24,
          color: accent == null
              ? colors.card
              : Color.alphaBlend(accent.withValues(alpha: 0.12), colors.card),
          padding: const EdgeInsets.fromLTRB(14, 14, 18, 14),
          onTap: onTap,
          child: Row(
            children: [
              _Letter(letter: letter, mark: mark),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: AppTextStyle.body
                      .of(context)
                      .copyWith(
                        color: accent ?? colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    tile = ElasticPress(enabled: onTap != null, child: tile);
    return AnimatedOpacity(
      duration: context.motionDuration(const Duration(milliseconds: 220)),
      opacity: mark == _Mark.dim ? 0.45 : 1,
      child: switch (mark) {
        _Mark.right => Pulse(shake: false, child: tile),
        _Mark.wrong => Pulse(shake: true, child: tile),
        _ => tile,
      },
    );
  }
}

/// The badge at the head of a choice: its letter, or once answered the mark.
class _Letter extends StatelessWidget {
  const _Letter({required this.letter, required this.mark});

  final String letter;
  final _Mark mark;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final colors = DashboardColors.of(context);
    final accent = switch (mark) {
      _Mark.right => colors.ok,
      _Mark.wrong => colorScheme.error,
      _ => null,
    };
    return SizedBox.square(
      dimension: 32,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: AppShape.circle,
          color: accent ?? colorScheme.onSurface.withValues(alpha: 0.07),
        ),
        child: Center(
          child: accent == null
              ? Text(
                  letter,
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                )
              : GlyphIcon(
                  mark == _Mark.right ? Glyphs.check : AppGlyphs.close,
                  size: 18,
                  color: colorScheme.onPrimary,
                ),
        ),
      ),
    );
  }
}

/// The ruled lines a sentence is written on: a well a shade off the page with
/// a line under each row of words, tinted once the sentence has been checked.
class _Lines extends StatelessWidget {
  const _Lines({required this.rows, required this.children, this.tint});

  /// A row of words and the gap under it: the height of a token and what
  /// [Wrap] puts between rows.
  static const pitch = _Token.height + 12;

  /// How far in from the well's sides its words start.
  static const inset = 14.0;

  final int rows;
  final List<Widget> children;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return AnimatedContainer(
      duration: context.motionDuration(const Duration(milliseconds: 240)),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.fromLTRB(inset, 14, inset, 8),
      decoration: ShapeDecoration(
        shape: AppShape.all(28),
        color: tint == null
            ? colorScheme.onSurface.withValues(alpha: 0.05)
            : tint!.withValues(alpha: 0.1),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _LinesPainter(
                color: colorScheme.onSurface.withValues(alpha: 0.13),
                rows: rows,
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: rows * pitch),
            child: Wrap(
              spacing: 8,
              runSpacing: pitch - _Token.height,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

class _LinesPainter extends CustomPainter {
  const _LinesPainter({required this.color, required this.rows});

  final Color color;
  final int rows;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    // A line under every row there is: long words may take more rows than
    // the well was ruled for.
    final count = math.max(
      rows,
      ((size.height + _Lines.pitch - _Token.height) / _Lines.pitch).floor(),
    );
    for (var row = 0; row < count; row++) {
      final y = row * _Lines.pitch + _Token.height + 6;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_LinesPainter old) =>
      old.color != color || old.rows != rows;
}

/// Swells in past its size and settles, as a word does when it lands on the
/// line.
class _Pop extends StatelessWidget {
  const _Pop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: context.motionDuration(const Duration(milliseconds: 320)),
      curve: Curves.easeOutBack,
      builder: (context, t, child) =>
          Transform.scale(scale: 0.8 + 0.2 * t, child: child),
      child: child,
    );
  }
}

enum _TokenStyle { bank, placed, hollow, right, wrong }

/// A word of a sentence being put in order: raised in the tray, tinted on the
/// line, hollow where it was taken from, green or red once checked. A red one
/// can carry a [badge]: the number of the place it belongs in.
class _Token extends StatelessWidget {
  const _Token({
    required this.label,
    required this.style,
    this.badge,
    required this.onTap,
  });

  static const height = 38.0;
  static const _radius = 12.0;

  final String label;
  final _TokenStyle style;
  final int? badge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final colors = DashboardColors.of(context);
    final shape = AppShape.all(_radius);
    Color tint(Color color, double alpha) =>
        Color.alphaBlend(color.withValues(alpha: alpha), colors.card);
    final (fill, text, border) = switch (style) {
      _TokenStyle.bank => (colors.card, colorScheme.onSurface, null),
      _TokenStyle.placed => (
        tint(colorScheme.primary, 0.12),
        colorScheme.primary,
        colorScheme.primary.withValues(alpha: 0.4),
      ),
      _TokenStyle.hollow => (
        colorScheme.onSurface.withValues(alpha: 0.06),
        const Color(0x00000000),
        null,
      ),
      _TokenStyle.right => (
        tint(colors.ok, 0.16),
        colors.ok,
        colors.ok.withValues(alpha: 0.5),
      ),
      _TokenStyle.wrong => (
        tint(colorScheme.error, 0.12),
        colorScheme.error,
        colorScheme.error.withValues(alpha: 0.5),
      ),
    };
    final raised = style == _TokenStyle.bank || style == _TokenStyle.placed;
    final chip = ElasticPress(
      enabled: onTap != null,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: shape,
          shadows: raised ? DashboardShadows.e1(context) : null,
        ),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: ShapeDecoration(
            shape: border == null
                ? shape
                : shape.copyWith(side: BorderSide(color: border, width: 1.5)),
          ),
          child: DashboardBlock(
            radius: _radius,
            color: fill,
            onTap: onTap,
            child: SizedBox(
              height: height,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: AppTextStyle.body
                        .of(context)
                        .copyWith(
                          color: text,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final number = badge;
    if (number == null) {
      return chip;
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        chip,
        Positioned(
          top: -8,
          right: -6,
          child: SizedBox.square(
            dimension: 24,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: AppShape.circle,
                color: colorScheme.error,
              ),
              child: Center(
                child: Text(
                  '$number',
                  style: AppTextStyle.caption1
                      .of(context, emphasized: true)
                      .toTabular
                      .copyWith(color: colorScheme.onError),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

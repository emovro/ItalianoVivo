import 'package:juanjuan/data/italiano.dart';
import 'package:juanjuan/features/italiano/ai_settings_page.dart';
import 'package:juanjuan/features/italiano/italiano_ui.dart';
import 'package:juanjuan/features/italiano/pill_button.dart';
import 'package:juanjuan/features/italiano/thinking_star.dart';
import 'package:juanjuan/features/italiano/word_detail_page.dart';
import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:juanjuan/views/dashboard/style.dart';
import 'package:juanjuan/views/dashboard/widgets/card.dart';
import 'package:flutter/widgets.dart';

/// The review page's way into the words most easily mixed up.
class ConfusablesCard extends StatelessWidget {
  const ConfusablesCard({super.key});

  @override
  Widget build(BuildContext context) {
    return DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardCardHeader(
            title: '易混词辨析',
            trailing: [DashboardLabel(label: 'AI')],
          ),
          const SizedBox(height: 16),
          PillButton(
            label: '开始辨析',
            expanded: true,
            onPressed: () =>
                BaseNavigator.push<void>(context, const ConfusablesPage()),
          ),
        ],
      ),
    );
  }
}

/// The words in the library the AI finds most easily mixed up, each with the
/// words it is mixed up with, in the library or not, a group to a card, each
/// group its questions first, and those answered wrong before at the top.
/// The analysis is kept, the library changed or not, until the bar's button
/// asks afresh; a dot on it says the library has changed since.
class ConfusablesPage extends StatefulWidget {
  const ConfusablesPage({super.key});

  @override
  State<ConfusablesPage> createState() => _ConfusablesPageState();
}

class _ConfusablesPageState extends State<ConfusablesPage> {
  var _loading = true;
  // Each analysis asked for; an older one coming back late is dropped.
  var _request = 0;
  String? _error;
  // Whether the error is put right in the AI settings, which a button opens.
  var _settingsError = false;
  String _note = '';
  List<Map<String, dynamic>> _groups = const [];

  // The analysis shown was made before the library last changed: it stands
  // until the refresh button, which a dot marks, asks for a new one.
  var _stale = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    final request = ++_request;
    if (!_loading || _error != null) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final result = await Italiano.findConfusables(refresh: refresh);
      if (mounted && request == _request) {
        setState(() {
          _groups = italianoMaps(result['groups']);
          _note = italianoText(result, 'note');
          _stale = result['stale'] == true;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted && request == _request) {
        setState(() {
          _error = italianoErrorText(error);
          _settingsError = italianoNeedsAiSettings(error);
          _loading = false;
        });
      }
    }
  }

  /// The AI settings, for an error they put right; back from them, the
  /// analysis is asked for again.
  Future<void> _openSettings() async {
    await BaseNavigator.push<void>(context, const AiSettingsPage());
    if (mounted) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final secondary = AppTextStyle.subheadline
        .of(context)
        .copyWith(color: colorScheme.onSurfaceVariant);
    final Widget body;
    if (_loading) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ThinkingStar(size: 48),
            const SizedBox(height: 14),
            Text('正在分析词库…', style: secondary),
          ],
        ),
      );
    } else if (_error case final error?) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                error,
                textAlign: TextAlign.center,
                style: AppTextStyle.body.of(context),
              ),
              const SizedBox(height: 20),
              if (_settingsError)
                PillButton(
                  glyph: AppGlyphs.settings,
                  label: '去设置',
                  onPressed: _openSettings,
                )
              else
                PillButton(label: '重试', onPressed: _load),
            ],
          ),
        ),
      );
    } else if (_groups.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _note.isEmpty ? '暂时没有找到容易混淆的词。' : _note,
            textAlign: TextAlign.center,
            style: secondary,
          ),
        ),
      );
    } else {
      body = ListView.separated(
        padding: EdgeInsets.fromLTRB(
          16,
          context.sectionsTopPadding + 16,
          16,
          24 + context.bottomInset,
        ),
        itemCount: _groups.length,
        separatorBuilder: (_, _) => const SizedBox(height: 16),
        itemBuilder: (context, index) => _GroupCard(group: _groups[index]),
      );
    }
    return Scaffold(
      title: '易混词辨析',
      iconActions: [
        IconButtonData(
          glyph: AppGlyphs.refresh,
          tooltip: '重新分析',
          badge: _stale && !_loading,
          onPressed: _loading ? null : () => _load(refresh: true),
        ),
      ],
      body: body,
    );
  }
}

/// One group of words mixed up, its questions and nothing more until one is
/// answered wrong: then how the words are each used opens under them, in
/// words alone, with no examples and no words laid out again. A group without
/// questions shows its words, and how they are used, from the start.
class _GroupCard extends StatefulWidget {
  const _GroupCard({required this.group});

  final Map<String, dynamic> group;

  @override
  State<_GroupCard> createState() => _GroupCardState();
}

class _GroupCardState extends State<_GroupCard> {
  late var _explained = italianoMaps(widget.group['quiz']).isEmpty;

  void _answered(Map<String, dynamic> item, bool right) {
    // Answered wrong, the group and the question come first next time.
    final ids = [
      for (final word in italianoMaps(widget.group['words']))
        if ((word['id'] as num?)?.toInt() case final id? when id > 0) id,
    ];
    Italiano.answerConfusable(
      ids: ids,
      prompt: italianoText(item, 'prompt'),
      right: right,
    ).catchError((_) {});
    if (!right && !_explained) {
      setState(() => _explained = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final words = italianoMaps(group['words']);
    final quiz = italianoMaps(group['quiz']);
    final tip = italianoText(group, 'tip');
    // Set on a block of its own, so that it does not read as the last
    // question's answer.
    final usage = DashboardBlock(
      radius: 14,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Text(tip, style: AppTextStyle.subheadline.of(context)),
    );
    final Widget explanation;
    if (quiz.isNotEmpty) {
      explanation = tip.isEmpty
          ? const SizedBox(width: double.infinity)
          : Padding(padding: const EdgeInsets.only(top: 20), child: usage);
    } else {
      explanation = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final word in words) _WordTile(word: word)],
          ),
          if (tip.isNotEmpty) ...[const SizedBox(height: 12), usage],
        ],
      );
    }
    return DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, item) in quiz.indexed) ...[
            if (index > 0) const SizedBox(height: 22),
            _Question(
              item: item,
              onAnswered: (right) => _answered(item, right),
            ),
          ],
          AnimatedSize(
            duration: context.motionDuration(const Duration(milliseconds: 280)),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _explained
                ? explanation
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// A word of the group, and what it means; one in the library opens the
/// word's page.
class _WordTile extends StatelessWidget {
  const _WordTile({required this.word});

  final Map<String, dynamic> word;

  @override
  Widget build(BuildContext context) {
    final id = (word['id'] as num?)?.toInt() ?? 0;
    final tile = DecoratedBox(
      decoration: ShapeDecoration(
        color: DashboardColors.of(context).tone,
        shape: AppShape.all(14),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: [
            Text(
              italianoText(word, 'italian'),
              style: AppTextStyle.headline.of(context, emphasized: true),
            ),
            Text(
              italianoText(word, 'chinese'),
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: context.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
    if (id <= 0) {
      return tile;
    }
    return ElasticPress(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Haptics.tap();
          BaseNavigator.push<void>(context, WordDetailPage(wordId: id));
        },
        child: tile,
      ),
    );
  }
}

/// A question's sentence and what it means: the meaning as the AI gives it
/// apart, or as it puts it in brackets at the end of the sentence.
(String, String) _promptOf(Map<String, dynamic> item) {
  final prompt = italianoText(item, 'prompt');
  final meaning = italianoText(item, 'promptChinese');
  if (meaning.isNotEmpty) {
    return (prompt, meaning);
  }
  final bracketed = _bracketedMeaning.firstMatch(prompt);
  if (bracketed == null) {
    return (prompt, '');
  }
  return (bracketed.group(1)!.trim(), bracketed.group(2)!.trim());
}

/// A sentence ending in brackets that hold Chinese.
final _bracketedMeaning = RegExp(
  r'^(.*?)\s*[（(]([^（）()]*[一-鿿][^（）()]*)[）)]\s*$',
);

/// A question setting the group's words against each other: pick one, and
/// the right one shows; picked wrong, so does why.
class _Question extends StatefulWidget {
  const _Question({required this.item, required this.onAnswered});

  final Map<String, dynamic> item;

  /// Told whether the pick was right.
  final ValueChanged<bool> onAnswered;

  @override
  State<_Question> createState() => _QuestionState();
}

class _QuestionState extends State<_Question> {
  String? _picked;

  void _pick(String option, String answer) {
    final right = option == answer;
    if (right) {
      Haptics.confirm();
    } else {
      Haptics.tap();
    }
    setState(() => _picked = option);
    widget.onAnswered(right);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final (prompt, meaning) = _promptOf(widget.item);
    final answer = italianoText(widget.item, 'answer');
    final note = italianoText(widget.item, 'note');
    final options = [
      if (widget.item['options'] case final List list)
        for (final option in list) '$option',
    ];
    final picked = _picked;
    final secondary = AppTextStyle.subheadline
        .of(context)
        .copyWith(color: colorScheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(prompt, style: AppTextStyle.body.of(context)),
        if (meaning.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(meaning, style: secondary),
        ],
        const SizedBox(height: 12),
        // All on one row and as wide as each other: a long word is set a
        // little smaller rather than sent down to a row of its own.
        Row(
          spacing: 8,
          children: [
            for (final option in options)
              Expanded(
                child: _Option(
                  label: option,
                  mark: picked == null
                      ? _Mark.none
                      : option == answer
                      ? _Mark.right
                      : option == picked
                      ? _Mark.wrong
                      : _Mark.dim,
                  onTap: picked == null ? () => _pick(option, answer) : null,
                ),
              ),
          ],
        ),
        // A right pick needs no more said; a wrong one is told why, which
        // opens under the answers as the group's usage does under its
        // questions.
        AnimatedSize(
          duration: context.motionDuration(const Duration(milliseconds: 280)),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: double.infinity,
            child: picked != null && picked != answer && note.isNotEmpty
                ? Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(note, style: secondary),
                  )
                : null,
          ),
        ),
      ],
    );
  }
}

enum _Mark { none, right, wrong, dim }

/// An answer to pick, its words in the middle of its share of the row. Once
/// the pick is made, the right answer goes green with a pop and a wrong pick
/// red with a shake, as a practice question's answers do, and the rest fade
/// back; each keeps its size, so none moves.
class _Option extends StatelessWidget {
  const _Option({required this.label, required this.mark, required this.onTap});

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
    final duration = context.motionDuration(const Duration(milliseconds: 220));
    final shape = AppShape.all(12);
    // Built alike before the pick and after, so the press springs back
    // undisturbed and the colours run from the one to the other.
    return ElasticPress(
      enabled: onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedOpacity(
          duration: duration,
          opacity: mark == _Mark.dim ? 0.45 : 1,
          child: Pulse(
            landed: accent != null,
            shake: mark == _Mark.wrong,
            child: AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                color: accent == null
                    ? colors.tone
                    : Color.alphaBlend(
                        accent.withValues(alpha: 0.14),
                        colors.card,
                      ),
                shape: shape,
              ),
              // The ring is drawn over the option, so it takes no room, and
              // is there from the start, clear until the pick, so it fades in.
              foregroundDecoration: ShapeDecoration(
                shape: shape.copyWith(
                  side: BorderSide(
                    color: accent ?? const Color(0x00000000),
                    width: 1.5,
                  ),
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: AnimatedDefaultTextStyle(
                  duration: duration,
                  style: AppTextStyle.body
                      .of(context)
                      .copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: accent ?? colorScheme.onSurface,
                      ),
                  child: Text(label, maxLines: 1),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

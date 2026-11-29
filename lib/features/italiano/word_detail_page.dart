import 'package:juanjuan/data/italiano.dart';
import 'package:juanjuan/features/form/form_row.dart';
import 'package:juanjuan/features/italiano/ai_settings_page.dart';
import 'package:juanjuan/features/italiano/italiano_providers.dart';
import 'package:juanjuan/features/italiano/italiano_ui.dart';
import 'package:juanjuan/features/italiano/thinking_star.dart';
import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:juanjuan/views/dashboard/style.dart';
import 'package:juanjuan/views/dashboard/widgets/card.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class WordDetailPage extends ConsumerStatefulWidget {
  const WordDetailPage({super.key, required this.wordId});

  final int wordId;

  @override
  ConsumerState<WordDetailPage> createState() => _WordDetailPageState();
}

class _WordDetailPageState extends ConsumerState<WordDetailPage> {
  Map<String, dynamic>? _explanation;
  var _explaining = false;
  String? _explanationError;
  // Whether the explanation failed in a way the AI settings put right.
  var _explanationNeedsSettings = false;

  @override
  void initState() {
    super.initState();
    // A word's card pressed, wherever it was, opens this page saying the word,
    // once the page has come up.
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (!mounted) {
        return;
      }
      final word = ref
          .read(italianoProvider)
          .snapshot
          ?.wordForId(widget.wordId);
      if (word != null) {
        speakWord(context, italianoText(word, 'italian'));
      }
    });
  }

  Future<void> _explain() async {
    setState(() {
      _explaining = true;
      _explanationError = null;
    });
    try {
      final result = await Italiano.explainWord(widget.wordId);
      if (!mounted) {
        return;
      }
      setState(() {
        _explanation = result;
        _explaining = false;
      });
      Haptics.success();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _explanationError = italianoErrorText(error);
        _explanationNeedsSettings = italianoNeedsAiSettings(error);
        _explaining = false;
      });
      Haptics.error();
    }
  }

  /// The AI settings, for an explanation that failed in a way they put
  /// right; back from them, the explanation is asked for again.
  Future<void> _openAiSettings() async {
    await BaseNavigator.push<void>(context, const AiSettingsPage());
    if (mounted) {
      _explain();
    }
  }

  Future<void> _edit(Map<String, dynamic> word) async {
    await BaseNavigator.push<void>(
      context,
      WordEditPage(word: Map<String, dynamic>.from(word)),
    );
    if (mounted) {
      await ref.read(italianoProvider.notifier).load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(italianoProvider).snapshot;
    final word = snapshot?.wordForId(widget.wordId);
    return Scaffold(
      // The word stands large at the head of the page; the bar does not say it
      // again beside the back button.
      title: '',
      iconActions: [
        if (word != null)
          IconButtonData(
            glyph: AppGlyphs.pronunciation,
            tooltip: '发音',
            onPressed: () => speakWord(context, italianoText(word, 'italian')),
          ),
        if (word != null)
          IconButtonData(
            glyph: AppGlyphs.edit,
            tooltip: '编辑',
            onPressed: () => _edit(word),
          ),
      ],
      body: word == null
          ? Center(child: Text('单词不存在', style: AppTextStyle.body.of(context)))
          : ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                context.sectionsTopPadding + 16,
                16,
                20 + context.bottomInset,
              ),
              children: [
                _WordHeader(word: word),
                const SizedBox(height: 24),
                _FixedSection(word: word, explanation: _explanation),
                _AiSection(
                  explanation: _explanation,
                  loading: _explaining,
                  error: _explanationError,
                  needsSettings: _explanationNeedsSettings,
                  onExplain: _explain,
                  onSettings: _openAiSettings,
                ),
                const SizedBox(height: 20),
                _ExamplesSection(items: italianoMaps(word['examples'])),
              ],
            ),
    );
  }
}

class _WordHeader extends StatelessWidget {
  const _WordHeader({required this.word});

  final Map<String, dynamic> word;

  @override
  Widget build(BuildContext context) {
    final pos = italianoText(word, 'pos');
    final difficulty = italianoText(word, 'difficulty');
    final category = italianoText(word, 'category');
    return DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (pos.isNotEmpty) DashboardChip(label: pos),
              if (difficulty.isNotEmpty) DashboardChip(label: difficulty),
              if (category.isNotEmpty) DashboardChip(label: category),
            ],
          ),
          const SizedBox(height: 16),
          // The word tapped in the wallet rides up to here.
          FloatingCardTitle(
            italianoText(word, 'italian'),
            style: AppTextStyle.largeTitle
                .of(context, emphasized: true)
                .copyWith(color: context.colorScheme.onSurface),
          ),
          const SizedBox(height: 8),
          Text(
            italianoText(word, 'chinese'),
            style: AppTextStyle.title3.of(context),
          ),
        ],
      ),
    );
  }
}

typedef _Fixed = ({
  String pattern,
  String chinese,
  String example,
  String exampleChinese,
});

/// What the word has to go with: the preposition it takes, then the fixed
/// phrases and patterns it is used in, each with its meaning and, from the
/// AI's explanation once there is one, an example. Hidden while there is
/// nothing to show.
class _FixedSection extends StatelessWidget {
  const _FixedSection({required this.word, required this.explanation});

  final Map<String, dynamic> word;
  final Map<String, dynamic>? explanation;

  List<_Fixed> _items() {
    final items = <_Fixed>[];
    final seen = <String>{};
    void add(String pattern, String chinese, String example, String said) {
      final trimmed = pattern.trim();
      if (trimmed.isEmpty || !seen.add(trimmed.toLowerCase())) {
        return;
      }
      items.add((
        pattern: trimmed,
        chinese: chinese.trim(),
        example: example.trim(),
        exampleChinese: said.trim(),
      ));
    }

    final fixed = explanation?['fixed'];
    if (fixed is List) {
      for (final item in fixed) {
        if (item is Map) {
          String text(String key) => item[key]?.toString() ?? '';
          add(
            text('pattern'),
            text('chinese'),
            text('example'),
            text('exampleChinese'),
          );
        }
      }
    }
    for (final item in italianoMaps(word['collocations'])) {
      add(italianoText(item, 'italian'), italianoText(item, 'chinese'), '', '');
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final preposition = italianoText(word, 'preposition');
    final items = _items();
    if (preposition.isEmpty && items.isEmpty) {
      return const SizedBox.shrink();
    }
    final note = AppTextStyle.footnote
        .of(context)
        .copyWith(color: colorScheme.onSurfaceVariant);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: DashboardCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DashboardCardHeader(
              glyph: AppGlyphs.link,
              glyphColor: colorScheme.primary,
              title: '固定搭配',
            ),
            if (preposition.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Row(
                  children: [
                    Text(
                      '必须接介词',
                      style: AppTextStyle.subheadline
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(width: 10),
                    DashboardChip(label: preposition),
                  ],
                ),
              ),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.pattern,
                      style: AppTextStyle.headline
                          .of(context, emphasized: true)
                          .copyWith(color: colorScheme.primary),
                    ),
                    if (item.chinese.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.chinese,
                        style: AppTextStyle.subheadline
                            .of(context)
                            .copyWith(color: colorScheme.onSurface),
                      ),
                    ],
                    if (item.example.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        item.example,
                        style: note.copyWith(
                          color: colorScheme.onSurface,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      if (item.exampleChinese.isNotEmpty)
                        Text(item.exampleChinese, style: note),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ExamplesSection extends StatelessWidget {
  const _ExamplesSection({required this.items});

  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: generateSection(
        title: '例句',
        items: [
          for (final item in items)
            ListItem(
              title: Text(italianoText(item, 'italian')),
              subtitle: Text(italianoText(item, 'chinese')),
            ),
        ],
      ),
    );
  }
}

class _AiSection extends StatefulWidget {
  const _AiSection({
    required this.explanation,
    required this.loading,
    required this.error,
    required this.needsSettings,
    required this.onExplain,
    required this.onSettings,
  });

  final Map<String, dynamic>? explanation;
  final bool loading;
  final String? error;

  /// Whether the [error] is put right in the AI settings, which the card then
  /// opens instead of asking again.
  final bool needsSettings;
  final VoidCallback onExplain;
  final VoidCallback onSettings;

  @override
  State<_AiSection> createState() => _AiSectionState();
}

class _AiSectionState extends State<_AiSection>
    with SingleTickerProviderStateMixin {
  // One loop of the star's colors, which runs while the explanation is being
  // written.
  late final _thinking = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void initState() {
    super.initState();
    if (widget.loading) {
      _thinking.repeat();
    }
  }

  @override
  void didUpdateWidget(_AiSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loading && !_thinking.isAnimating) {
      _thinking.repeat();
    } else if (!widget.loading && _thinking.isAnimating) {
      _thinking
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _thinking.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final explanation = widget.explanation;
    final error = widget.error;
    final colorScheme = context.colorScheme;
    final primary = colorScheme.primary;
    // The explanation is the card and nothing after it: the examples the AI
    // writes with it are not shown.
    return DashboardCard(
      // The card itself asks for the explanation; once that is on show, or
      // while it is being written, there is nothing more to ask.
      onTap: explanation != null || widget.loading
          ? null
          : error != null && widget.needsSettings
          ? widget.onSettings
          : widget.onExplain,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The star changes color while the explanation is being written, in
          // place of a spinner.
          AnimatedBuilder(
            animation: _thinking,
            builder: (context, _) => DashboardCardHeader(
              glyph: AppGlyphs.sparkle,
              glyphColor: widget.loading
                  ? thinkingColorAt(_thinking.value, primary)
                  : primary,
              title: 'AI 讲解',
            ),
          ),
          // What is written grows into the card, rather than jumping in.
          AnimatedSize(
            duration: context.motionDuration(const Duration(milliseconds: 420)),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.loading) const _AiPlaceholder(),
                if (error != null)
                  _AiCallout(
                    glyph: AppGlyphs.warning,
                    title: widget.needsSettings ? '请先设置 AI，点击前往' : '讲解失败，点击重试',
                    text: error,
                    color: colorScheme.error,
                  ),
                if (explanation != null) ..._buildExplanation(explanation),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The explanation in the order it is read: what the word means, how it is
  /// used, then the two things worth a box of their own.
  List<Widget> _buildExplanation(Map<String, dynamic> explanation) {
    final colorScheme = context.colorScheme;
    final core = italianoText(explanation, 'core');
    final usages = [for (final usage in explanation['usage'] as List) '$usage'];
    final contrast = italianoText(explanation, 'contrast');
    final mistake = italianoText(explanation, 'mistake');
    final level = italianoText(explanation, 'levelNote');
    return [
      if (core.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Text(
            core,
            style: AppTextStyle.headline
                .of(context)
                .copyWith(color: colorScheme.onSurface, height: 1.4),
          ),
        ),
      if (usages.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Text(
                '用法',
                style: AppTextStyle.caption1
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
              for (var i = 0; i < usages.length; i++)
                _AiNumbered(number: i + 1, text: usages[i]),
            ],
          ),
        ),
      if (contrast.isNotEmpty)
        _AiCallout(glyph: AppGlyphs.swap, title: '辨析', text: contrast),
      if (mistake.isNotEmpty)
        _AiCallout(
          glyph: AppGlyphs.warning,
          title: '常见错误',
          text: mistake,
          color: colorScheme.error,
        ),
      if (level.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: GlyphIcon(
                  AppGlyphs.target,
                  size: 14,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  level,
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
    ];
  }
}

/// Lines that stand where the explanation will be, pulsing, while it is being
/// written.
class _AiPlaceholder extends StatelessWidget {
  const _AiPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          SkeletonPill(width: double.infinity),
          SkeletonPill(width: 250),
          SkeletonPill(width: 170),
        ],
      ),
    );
  }
}

/// One use of the word, under the number it goes by.
class _AiNumbered extends StatelessWidget {
  const _AiNumbered({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox.square(
          dimension: 22,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: AppShape.circle,
              color: colorScheme.primary.withValues(alpha: 0.12),
            ),
            child: Center(
              child: Text(
                '$number',
                style: AppTextStyle.caption1
                    .of(context, emphasized: true)
                    .toTabular
                    .copyWith(color: colorScheme.primary),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              text,
              style: AppTextStyle.body
                  .of(context)
                  .copyWith(color: colorScheme.onSurface),
            ),
          ),
        ),
      ],
    );
  }
}

/// A part of the explanation set in a box of its own: tinted by [color], or a
/// tone off the card when there is none.
class _AiCallout extends StatelessWidget {
  const _AiCallout({
    required this.glyph,
    required this.title,
    required this.text,
    this.color,
  });

  final Glyph glyph;
  final String title;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final accent = color ?? colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: DashboardBlock(
        radius: 18,
        color: color == null
            ? DashboardColors.of(context).tone
            : color!.withValues(alpha: 0.09),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GlyphIcon(glyph, size: 16, color: accent),
                const SizedBox(width: 6),
                Text(
                  title,
                  style: AppTextStyle.caption1
                      .of(context, emphasized: true)
                      .copyWith(color: accent),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              text,
              style: AppTextStyle.body
                  .of(context)
                  .copyWith(color: colorScheme.onSurface),
            ),
          ],
        ),
      ),
    );
  }
}

class WordEditPage extends ConsumerStatefulWidget {
  const WordEditPage({super.key, required this.word});

  final Map<String, dynamic> word;

  @override
  ConsumerState<WordEditPage> createState() => _WordEditPageState();
}

class _WordEditPageState extends ConsumerState<WordEditPage> {
  late final _italianController = TextEditingController(
    text: italianoText(widget.word, 'italian'),
  );
  late final _chineseController = TextEditingController(
    text: italianoText(widget.word, 'chinese'),
  );
  late final _posController = TextEditingController(
    text: italianoText(widget.word, 'pos'),
  );
  late final _categoryController = TextEditingController(
    text: italianoText(widget.word, 'category'),
  );
  late final _difficultyController = TextEditingController(
    text: italianoText(widget.word, 'difficulty'),
  );
  late final _examples = [
    for (final item in italianoMaps(widget.word['examples'])) _Pair(item),
  ];
  late final _collocations = [
    for (final item in italianoMaps(widget.word['collocations'])) _Pair(item),
  ];

  @override
  void dispose() {
    for (final controller in [
      _italianController,
      _chineseController,
      _posController,
      _categoryController,
      _difficultyController,
    ]) {
      controller.dispose();
    }
    for (final pair in [..._examples, ..._collocations]) {
      pair.dispose();
    }
    super.dispose();
  }

  void _add(List<_Pair> pairs) {
    setState(() => pairs.add(_Pair(const {})));
  }

  void _remove(List<_Pair> pairs, _Pair pair) {
    setState(() => pairs.remove(pair));
    // Its fields let go of the controllers as this frame drops them.
    WidgetsBinding.instance.addPostFrameCallback((_) => pair.dispose());
  }

  // Rows left blank on both sides are dropped rather than saved empty.
  static List<Map<String, dynamic>> _jsonOf(List<_Pair> pairs) => [
    for (final pair in pairs)
      if (!pair.isBlank) pair.toJson(),
  ];

  Future<void> _save() async {
    final word = Map<String, dynamic>.from(widget.word)
      ..['italian'] = _italianController.text.trim()
      ..['chinese'] = _chineseController.text.trim()
      ..['pos'] = _posController.text.trim()
      ..['category'] = _categoryController.text.trim()
      ..['difficulty'] = _difficultyController.text.trim()
      ..['examples'] = _jsonOf(_examples)
      ..['collocations'] = _jsonOf(_collocations);
    try {
      await ref.read(italianoProvider.notifier).saveWord(word);
    } catch (error) {
      if (mounted) {
        Haptics.error();
        showNotice(context, '保存失败：${italianoErrorText(error)}', error: true);
      }
      return;
    }
    if (mounted) {
      Haptics.success();
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      title: '编辑单词',
      confirmationAction: IconButtonData(
        glyph: Glyphs.check,
        tooltip: '保存',
        onPressed: _save,
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          context.sectionsTopPadding,
          16,
          20 + context.bottomInset,
        ),
        children: [
          generateSection(
            title: '基本信息',
            items: [
              FormRow(
                title: Italiano.language.name,
                trailing: FormRowTextField(
                  controller: _italianController,
                  hintText: Italiano.language.native,
                ),
              ),
              FormRow(
                title: '中文释义',
                trailing: FormRowTextField(
                  controller: _chineseController,
                  hintText: '中文',
                ),
              ),
              FormRow(
                title: '词性',
                trailing: FormRowTextField(
                  controller: _posController,
                  hintText: '名词 / 动词 …',
                ),
              ),
              FormRow(
                title: '分类',
                trailing: FormRowTextField(
                  controller: _categoryController,
                  hintText: '分类',
                ),
              ),
              FormRow(
                title: '难度',
                trailing: FormRowTextField(
                  controller: _difficultyController,
                  hintText: 'A1 / A2 / B1 …',
                ),
              ),
            ],
          ),
          ..._pairSections(
            label: '例句',
            pairs: _examples,
            italianHint: '例句',
            chineseHint: '翻译',
          ),
          ..._pairSections(
            label: '搭配',
            pairs: _collocations,
            italianHint: '搭配',
            chineseHint: '释义',
          ),
        ],
      ),
    );
  }

  /// One section for each example or collocation, with its own delete, and
  /// a row after them that adds another.
  List<Widget> _pairSections({
    required String label,
    required List<_Pair> pairs,
    required String italianHint,
    required String chineseHint,
  }) {
    final accent = context.colorScheme.primary;
    return [
      for (final (index, pair) in pairs.indexed)
        Padding(
          key: ObjectKey(pair),
          padding: const EdgeInsets.only(top: 16),
          child: generateSection(
            title: '$label ${index + 1}',
            actions: [
              IconButtonData(
                glyph: AppGlyphs.delete,
                tooltip: '删除',
                onPressed: () => _remove(pairs, pair),
              ),
            ],
            items: [
              FormRow(
                title: Italiano.language.name,
                trailing: FormRowTextField(
                  controller: pair.italian,
                  hintText: italianHint,
                ),
              ),
              FormRow(
                title: '中文',
                trailing: FormRowTextField(
                  controller: pair.chinese,
                  hintText: chineseHint,
                ),
              ),
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: generateSection(
          items: [
            FormRow(
              title: '添加$label',
              titleStyle: AppTextStyle.body.of(context).copyWith(color: accent),
              leading: GlyphIcon(AppGlyphs.add, size: 20, color: accent),
              onPressed: () => _add(pairs),
            ),
          ],
        ),
      ),
    ];
  }
}

/// One example or collocation under edit: its Italian and its Chinese.
class _Pair {
  _Pair(this.source)
    : italian = TextEditingController(text: italianoText(source, 'italian')),
      chinese = TextEditingController(text: italianoText(source, 'chinese'));

  final Map<String, dynamic> source;
  final TextEditingController italian;
  final TextEditingController chinese;

  bool get isBlank =>
      italian.text.trim().isEmpty && chinese.text.trim().isEmpty;

  Map<String, dynamic> toJson() => {
    ...source,
    'italian': italian.text.trim(),
    'chinese': chinese.text.trim(),
  };

  void dispose() {
    italian.dispose();
    chinese.dispose();
  }
}

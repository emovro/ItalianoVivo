import 'package:juanjuan/data/italiano.dart';
import 'package:juanjuan/features/italiano/import_page.dart';
import 'package:juanjuan/features/italiano/italiano_providers.dart';
import 'package:juanjuan/features/italiano/italiano_ui.dart';
import 'package:juanjuan/features/italiano/pill_button.dart';
import 'package:juanjuan/features/italiano/word_detail_page.dart';
import 'package:juanjuan/features/italiano/word_wallet.dart';
import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum _WordFilter { all, fresh, learning, known }

class VocabularyPage extends ConsumerStatefulWidget {
  const VocabularyPage({super.key});

  @override
  ConsumerState<VocabularyPage> createState() => _VocabularyPageState();
}

class _VocabularyPageState extends ConsumerState<VocabularyPage>
    with SingleTickerProviderStateMixin {
  final _scrollController = ScrollController();
  final _titleOpacity = ValueNotifier<double>(1);
  late final _wave = WalletWave(this);
  var _query = '';
  var _filter = _WordFilter.all;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    Future.microtask(() => ref.read(italianoProvider.notifier).load());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _titleOpacity.dispose();
    _wave.dispose();
    super.dispose();
  }

  void _handleScroll() {
    final offset = _scrollController.offset;
    _wave.scrolled(offset);
    final opacity = (1 - offset / 120).clamp(0.0, 1.0).toDouble();
    if (_titleOpacity.value != opacity) {
      _titleOpacity.value = opacity;
    }
  }

  Future<void> _openImport() async {
    await BaseNavigator.push<void>(context, const ImportPage());
    if (mounted) {
      await ref.read(italianoProvider.notifier).load();
    }
  }

  Future<void> _openWord(Map<String, dynamic> word) async {
    await BaseNavigator.push<void>(
      context,
      WordDetailPage(wordId: italianoId(word)),
    );
    if (mounted) {
      await ref.read(italianoProvider.notifier).load();
    }
  }

  bool _matches(AppSnapshot snapshot, Map<String, dynamic> word) {
    final query = _query.trim().toLowerCase();
    if (query.isNotEmpty) {
      final italian = italianoText(word, 'italian').toLowerCase();
      final chinese = italianoText(word, 'chinese').toLowerCase();
      if (!italian.contains(query) && !chinese.contains(query)) {
        return false;
      }
    }
    final entry = snapshot.progress['${italianoId(word)}'];
    final status = entry is Map ? entry['status']?.toString() : null;
    return switch (_filter) {
      _WordFilter.all => true,
      _WordFilter.fresh => status == null || status == 'new',
      _WordFilter.learning => status == 'learning',
      _WordFilter.known => status == 'known',
    };
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(italianoProvider);
    final snapshot = state.snapshot;
    final words = snapshot == null
        ? const <Map<String, dynamic>>[]
        : snapshot.words.where((word) => _matches(snapshot, word)).toList();
    return Scaffold(
      titleWidget: ValueListenableBuilder<double>(
        valueListenable: _titleOpacity,
        builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
        child: const Text('词汇'),
      ),
      searchState: AppBarSearchState(
        onSearch: (value) => setState(() {
          _query = value;
          _wave.reset();
        }),
      ),
      iconActions: [
        IconButtonData(
          glyph: AppGlyphs.addCircle,
          tooltip: '导入单词',
          onPressed: _openImport,
        ),
      ],
      body: snapshot == null
          ? ItalianoLoading(error: state.error)
          // Where the finger is, which the cards trail the farther from it.
          : Listener(
              onPointerDown: (event) => _wave.touch(event.position.dy),
              onPointerMove: (event) => _wave.touch(event.position.dy),
              child: CustomScrollView(
                controller: _scrollController,
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      context.sectionsTopPadding + 16,
                      16,
                      12,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: ElasticPress(
                        pullPastEdges: true,
                        child: SegmentedControl<_WordFilter>(
                          segments: const [
                            (_WordFilter.all, '全部'),
                            (_WordFilter.fresh, '新词'),
                            (_WordFilter.learning, '学习中'),
                            (_WordFilter.known, '已掌握'),
                          ],
                          value: _filter,
                          onChanged: (value) => setState(() {
                            _filter = value;
                            _wave.reset();
                          }),
                        ),
                      ),
                    ),
                  ),
                  if (words.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              GlyphIcon(
                                AppGlyphs.profiles,
                                size: 48,
                                color: context.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                snapshot.words.isEmpty ? '词库还是空的' : '没有符合条件的单词',
                                style: AppTextStyle.body
                                    .of(context)
                                    .copyWith(
                                      color:
                                          context.colorScheme.onSurfaceVariant,
                                    ),
                              ),
                              if (snapshot.words.isEmpty) ...[
                                const SizedBox(height: 20),
                                PillButton(
                                  glyph: AppGlyphs.add,
                                  label: '导入单词',
                                  onPressed: _openImport,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      // Room under the last card for the whole of it.
                      padding: EdgeInsets.fromLTRB(
                        16,
                        6,
                        16,
                        20 +
                            context.bottomInset +
                            walletCardHeight -
                            walletPeek,
                      ),
                      // The words as a wallet's cards: each lies over the one
                      // before it, so only that one's top shows, and the last
                      // shows whole.
                      sliver: SliverFixedExtentList(
                        itemExtent: walletPeek,
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => WalletSlot(
                            wave: _wave,
                            index: index,
                            // Moved as a whole, without being painted again.
                            child: RepaintBoundary(
                              child: WordWalletCard(
                                word: words[index],
                                last: index == words.length - 1,
                                onOpen: _openWord,
                              ),
                            ),
                          ),
                          childCount: words.length,
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

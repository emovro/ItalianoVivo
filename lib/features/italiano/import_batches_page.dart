import 'package:juanjuan/common/common.dart';
import 'package:juanjuan/features/italiano/import_page.dart';
import 'package:juanjuan/features/italiano/italiano_providers.dart';
import 'package:juanjuan/features/italiano/italiano_ui.dart';
import 'package:juanjuan/features/italiano/pill_button.dart';
import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ImportBatchesPage extends ConsumerStatefulWidget {
  const ImportBatchesPage({super.key});

  @override
  ConsumerState<ImportBatchesPage> createState() => _ImportBatchesPageState();
}

class _ImportBatchesPageState extends ConsumerState<ImportBatchesPage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(italianoProvider.notifier).load());
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(italianoProvider);
    final snapshot = state.snapshot;
    final batches = <String, List<Map<String, dynamic>>>{};
    if (snapshot != null) {
      for (final word in snapshot.words) {
        final batchId = italianoText(word, 'batchId');
        if (batchId.isEmpty) {
          continue;
        }
        batches.putIfAbsent(batchId, () => []).add(word);
      }
    }
    return Scaffold(
      title: '导入批次',
      body: snapshot == null
          ? ItalianoLoading(error: state.error)
          : ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                context.sectionsTopPadding,
                16,
                20 + context.bottomInset,
              ),
              children: [
                if (batches.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 60),
                    child: Column(
                      children: [
                        GlyphIcon(
                          AppGlyphs.layers,
                          size: 48,
                          color: context.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '还没有导入批次',
                          style: AppTextStyle.body
                              .of(context)
                              .copyWith(
                                color: context.colorScheme.onSurfaceVariant,
                              ),
                        ),
                        const SizedBox(height: 20),
                        PillButton(
                          glyph: AppGlyphs.add,
                          label: '导入单词',
                          onPressed: () => BaseNavigator.push<void>(
                            context,
                            const ImportPage(),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  generateSection(
                    title: '批次',
                    items: [
                      for (final entry in batches.entries)
                        ListItem(
                          leading: GlyphIcon(AppGlyphs.layers),
                          title: Text(_batchDate(entry.value)),
                          subtitle: Text('${entry.value.length} 个单词'),
                          onTap: () => BaseNavigator.push<void>(
                            context,
                            _BatchDetailPage(batchId: entry.key),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
    );
  }
}

/// The day a batch came in, as MM-DD.
String _batchDate(List<Map<String, dynamic>> words) {
  var latest = 0;
  for (final word in words) {
    final value = word['importedAt'];
    if (value is int && value > latest && value <= 8640000000000000) {
      latest = value;
    }
  }
  if (latest == 0) return '';
  final date = DateTime.fromMillisecondsSinceEpoch(latest);
  return '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

class _BatchDetailPage extends ConsumerWidget {
  const _BatchDetailPage({required this.batchId});
  final String batchId;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showMessage(
      title: '删除批次',
      message: const TextSpan(text: '这个批次里的单词和学习进度都会被删除，确定吗？'),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final deleted = await ref
        .read(italianoProvider.notifier)
        .deleteBatch(batchId);
    if (!context.mounted) {
      return;
    }
    if (deleted) {
      Navigator.of(context).pop();
    } else {
      _showError(context, ref);
    }
  }

  void _showError(BuildContext context, WidgetRef ref) {
    if (ref.read(italianoProvider).error case final error?) {
      ref.read(italianoProvider.notifier).clearError();
      showNotice(context, error, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(italianoProvider).snapshot;
    final words = snapshot == null
        ? const <Map<String, dynamic>>[]
        : snapshot.words
              .where((word) => italianoText(word, 'batchId') == batchId)
              .toList();
    final date = _batchDate(words);
    return Scaffold(
      title: date.isEmpty ? '批次详情' : '批次 $date',
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          context.sectionsTopPadding,
          16,
          20 + context.bottomInset,
        ),
        children: [
          generateSection(
            title: '操作',
            items: [
              ListItem(
                leading: GlyphIcon(AppGlyphs.export),
                title: const Text('导出 CSV'),
                onTap: () async {
                  final saved = await ref
                      .read(italianoProvider.notifier)
                      .exportBatchCsv(batchId);
                  if (!context.mounted) return;
                  if (saved) showNotice(context, '已导出 CSV');
                  _showError(context, ref);
                },
              ),
              ListItem(
                leading: GlyphIcon(AppGlyphs.delete),
                title: const Text('删除批次'),
                onTap: () => _delete(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 16),
          generateSection(
            title: '单词（${words.length}）',
            items: [
              for (final word in words)
                ListItem(
                  leading: GlyphIcon(AppGlyphs.profiles),
                  title: Text(italianoText(word, 'italian')),
                  subtitle: Text(italianoText(word, 'chinese')),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

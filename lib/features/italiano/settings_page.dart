import 'package:juanjuan/common/common.dart';
import 'package:juanjuan/data/italiano.dart';
import 'package:juanjuan/features/italiano/ai_settings_page.dart';
import 'package:juanjuan/features/italiano/import_batches_page.dart';
import 'package:juanjuan/features/italiano/import_page.dart';
import 'package:juanjuan/features/italiano/italiano_providers.dart';
import 'package:juanjuan/features/italiano/italiano_ui.dart';
import 'package:juanjuan/features/italiano/statistics_page.dart';
import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:juanjuan/views/theme.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ItalianoSettingsPage extends ConsumerStatefulWidget {
  const ItalianoSettingsPage({super.key});

  @override
  ConsumerState<ItalianoSettingsPage> createState() =>
      _ItalianoSettingsPageState();
}

class _ItalianoSettingsPageState extends ConsumerState<ItalianoSettingsPage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(italianoProvider.notifier).load());
  }

  Future<void> _reset() async {
    final confirmed = await showMessage(
      title: '重置学习进度',
      message: const TextSpan(text: '只清除学习进度和历史，保留每日目标、发音速度和导入的词。确定吗？'),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    if (await ref.read(italianoProvider.notifier).resetProgress() && mounted) {
      showNotice(context, '学习进度已清除');
    }
  }

  // A failure shows through the error listener in build.
  Future<void> _importBackup() async {
    if (await ref.read(italianoProvider.notifier).importBackup() && mounted) {
      showNotice(context, '已导入备份');
    }
  }

  Future<void> _exportBackup() async {
    if (await ref.read(italianoProvider.notifier).exportBackup() && mounted) {
      showNotice(context, '备份已导出');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(italianoProvider.select((state) => state.error), (_, next) {
      if (next == null || !mounted) {
        return;
      }
      // Cleared once shown, so the same error a second time is shown again.
      ref.read(italianoProvider.notifier).clearError();
      showNotice(context, next, error: true);
    });
    final state = ref.watch(italianoProvider);
    final snapshot = state.snapshot;
    final goal = snapshot?.dailyGoal ?? 20;
    final audioRate = snapshot?.audioRate ?? 1.0;
    final goalOptions = <int>{10, 15, 20, 30, 50, 100, goal}.toList()..sort();
    return Scaffold(
      title: '设置',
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
                generateSection(
                  title: '学习偏好',
                  items: [
                    ListItem<Language>.options(
                      leading: GlyphIcon(AppGlyphs.languages),
                      title: const Text('学习语言'),
                      options: Language.all,
                      value: snapshot.language,
                      textBuilder: (language) => language.name,
                      onChanged: (language) => ref
                          .read(italianoProvider.notifier)
                          .setLanguage(language),
                    ),
                    ListItem<int>.options(
                      leading: GlyphIcon(AppGlyphs.target),
                      title: const Text('每日目标'),
                      options: goalOptions,
                      value: goal,
                      textBuilder: (value) => '$value 个词',
                      onChanged: (value) => ref
                          .read(italianoProvider.notifier)
                          .setDailyGoal(value),
                    ),
                    ListItem<double>.options(
                      leading: GlyphIcon(AppGlyphs.pronunciation),
                      title: const Text('发音'),
                      options: const [0.75, 1.0, 1.25, 1.5],
                      value: audioRate,
                      textBuilder: (value) => '${value}x',
                      onChanged: (value) => ref
                          .read(italianoProvider.notifier)
                          .setAudioRate(value),
                    ),
                    ListItem.open(
                      leading: GlyphIcon(AppGlyphs.statistics),
                      title: const Text('统计'),
                      widget: const StatisticsPage(),
                    ),
                    ListItem.open(
                      leading: GlyphIcon(AppGlyphs.palette),
                      title: const Text('主题'),
                      widget: const ThemeView(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                generateSection(
                  title: 'AI 与导入',
                  items: [
                    ListItem.open(
                      leading: GlyphIcon(AppGlyphs.sparkle),
                      title: const Text('AI 模型'),
                      widget: const AiSettingsPage(),
                    ),
                    ListItem.open(
                      leading: GlyphIcon(AppGlyphs.photos),
                      title: const Text('单词导入'),
                      widget: const ImportPage(),
                    ),
                    ListItem.open(
                      leading: GlyphIcon(AppGlyphs.layers),
                      title: const Text('导入批次'),
                      widget: const ImportBatchesPage(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                generateSection(
                  title: '数据',
                  items: [
                    ListItem(
                      leading: GlyphIcon(AppGlyphs.importFile),
                      title: const Text('导入备份'),
                      onTap: _importBackup,
                    ),
                    ListItem(
                      leading: GlyphIcon(AppGlyphs.export),
                      title: const Text('导出备份'),
                      onTap: _exportBackup,
                    ),
                    ListItem(
                      leading: GlyphIcon(AppGlyphs.reset),
                      title: const Text('重置学习进度'),
                      onTap: _reset,
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

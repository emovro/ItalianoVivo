import 'package:juanjuan/features/italiano/day_card.dart';
import 'package:juanjuan/features/italiano/import_page.dart';
import 'package:juanjuan/features/italiano/italiano_providers.dart';
import 'package:juanjuan/features/italiano/italiano_ui.dart';
import 'package:juanjuan/features/italiano/pill_button.dart';
import 'package:juanjuan/features/italiano/quick_import_card.dart';
import 'package:juanjuan/features/italiano/sentence_page.dart';
import 'package:juanjuan/features/italiano/study_page.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LearnPage extends ConsumerStatefulWidget {
  const LearnPage({super.key});

  @override
  ConsumerState<LearnPage> createState() => _LearnPageState();
}

class _LearnPageState extends ConsumerState<LearnPage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(italianoProvider.notifier).load());
  }

  /// How many more new words a press takes up once the day's goal is met.
  static const _extra = 5;

  Future<void> _startStudy({int extra = 0}) async {
    final notifier = ref.read(italianoProvider.notifier);
    final ids = await notifier.startSession(extra: extra);
    if (!mounted || ids.isEmpty) {
      return;
    }
    await BaseNavigator.push<void>(context, StudyPage(ids: ids));
    if (mounted) {
      await notifier.load();
    }
  }

  /// The way words come in, for an empty library.
  Future<void> _import() async {
    await BaseNavigator.push<void>(context, const ImportPage());
    if (mounted) {
      await ref.read(italianoProvider.notifier).load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(italianoProvider);
    final snapshot = state.snapshot;
    final done = snapshot?.newToday ?? 0;
    final goal = snapshot?.dailyGoal ?? 20;
    // With no words the way in is to bring some in; with every word learned
    // there is nothing to start; with the goal met, a few more can be.
    final empty = snapshot == null || snapshot.words.isEmpty;
    final exhausted = !empty && snapshot.freshCount == 0;
    final reached = done >= goal;
    return Scaffold(
      title: '今日',
      body: snapshot == null
          ? ItalianoLoading(error: state.error)
          : ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                16,
                context.sectionsTopPadding + 16,
                16,
                20 + context.bottomInset,
              ),
              children: [
                DayCard(
                  title: '今日目标',
                  done: done,
                  total: goal,
                  action: PillButton(
                    label: empty
                        ? '先导入单词'
                        : exhausted
                        ? '词库已学完'
                        : reached
                        ? '再学 $_extra 个'
                        : '开始学习',
                    expanded: true,
                    onPressed: empty
                        ? _import
                        : exhausted
                        ? null
                        : () => _startStudy(extra: reached ? _extra : 0),
                  ),
                ),
                const SizedBox(height: 16),
                const QuickImportCard(),
                const SizedBox(height: 16),
                const SentenceCard(),
              ],
            ),
    );
  }
}

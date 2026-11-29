import 'package:juanjuan/data/italiano.dart';
import 'package:juanjuan/features/italiano/confusables_page.dart';
import 'package:juanjuan/features/italiano/day_card.dart';
import 'package:juanjuan/features/italiano/italiano_providers.dart';
import 'package:juanjuan/features/italiano/italiano_ui.dart';
import 'package:juanjuan/features/italiano/pill_button.dart';
import 'package:juanjuan/features/italiano/practice_page.dart';
import 'package:juanjuan/features/italiano/review_stats_card.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The words one day brought, as the history keeps them.
class _ReviewDay {
  const _ReviewDay(this.key, this.ids);

  final String key;
  final List<int> ids;
}

class ReviewPage extends ConsumerStatefulWidget {
  const ReviewPage({super.key});

  @override
  ConsumerState<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends ConsumerState<ReviewPage> {
  /// How many days back the menu goes.
  static const _daysOffered = 10;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(italianoProvider.notifier).load());
  }

  Future<void> _start(List<int> ids, String title) async {
    if (ids.isEmpty) {
      return;
    }
    await BaseNavigator.push<void>(
      context,
      PracticePage(ids: ids, title: title),
    );
    if (mounted) {
      await ref.read(italianoProvider.notifier).load();
    }
  }

  /// The days there is something to review from, the latest first.
  List<_ReviewDay> _daysOf(AppSnapshot snapshot) {
    final days = <_ReviewDay>[];
    for (final entry in snapshot.history.entries) {
      final value = entry.value;
      final raw = value is Map ? value['wordIds'] : null;
      if (raw is! List) {
        continue;
      }
      final ids = [
        for (final id in raw.whereType<num>())
          if (snapshot.wordForId(id.toInt()) != null) id.toInt(),
      ];
      if (ids.isNotEmpty) {
        days.add(_ReviewDay(entry.key, ids));
      }
    }
    days.sort((a, b) => b.key.compareTo(a.key));
    return days.take(_daysOffered).toList();
  }

  String _labelOf(String key, String today) {
    if (key == today) {
      return '今天';
    }
    final now = DateTime.now();
    if (DateTime.tryParse(key) == DateTime(now.year, now.month, now.day - 1)) {
      return '昨天';
    }
    final parts = key.split('-');
    if (parts.length != 3) {
      return key;
    }
    return '${int.tryParse(parts[1]) ?? parts[1]}月${int.tryParse(parts[2]) ?? parts[2]}日';
  }

  List<int> _idsOf(Map<String, dynamic> entry) {
    final raw = entry['wordIds'];
    if (raw is! List) {
      return const [];
    }
    return [for (final id in raw.whereType<num>()) id.toInt()];
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(italianoProvider);
    final snapshot = state.snapshot;
    final todayIds = snapshot == null
        ? const <int>[]
        : _idsOf(snapshot.todayEntry);
    final total = todayIds.length;
    // A word reviewed twice counts twice; the card shows no more than all.
    final reviewed = (snapshot?.reviewedToday ?? 0).clamp(0, total);
    final days = snapshot == null ? const <_ReviewDay>[] : _daysOf(snapshot);
    return Scaffold(
      title: '复习',
      body: snapshot == null
          ? ItalianoLoading(error: state.error)
          : ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                context.sectionsTopPadding + 16,
                16,
                20 + context.bottomInset,
              ),
              children: [
                // The same card the Today page opens on.
                DayCard(
                  title: '今日复习',
                  done: reviewed,
                  total: total,
                  // One day's words are reviewed straight off; with more than
                  // one, the menu asks which day's.
                  action: PopupAnchor(
                    targetBuilder: (open) => PillButton(
                      label: '开始复习',
                      expanded: true,
                      onPressed: days.isEmpty
                          ? null
                          : days.length == 1
                          ? () => _start(days.first.ids, '复习')
                          : open,
                    ),
                    popupBuilder: (_) => PopupMenu(
                      items: [
                        for (final day in days)
                          PopupMenuItem(
                            label: _labelOf(day.key, snapshot.todayKey),
                            subtitle: '${day.ids.length} 个词',
                            onPressed: () => _start(
                              day.ids,
                              '复习 · ${_labelOf(day.key, snapshot.todayKey)}',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const ReviewStatsCard(),
                const SizedBox(height: 16),
                const ConfusablesCard(),
              ],
            ),
    );
  }
}

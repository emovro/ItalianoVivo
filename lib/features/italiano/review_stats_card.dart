import 'package:juanjuan/features/italiano/italiano_providers.dart';
import 'package:juanjuan/features/italiano/stats_charts.dart';
import 'package:juanjuan/features/italiano/statistics_page.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:juanjuan/views/dashboard/style.dart';
import 'package:juanjuan/views/dashboard/widgets/card.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The statistics in small, for under the day's review: how much of the library
/// is known as a figure, the library as one bar, the three counts under it, and
/// the page of them all behind a press.
class ReviewStatsCard extends ConsumerWidget {
  const ReviewStatsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(italianoProvider).snapshot;
    if (snapshot == null) {
      return const SizedBox.shrink();
    }
    final stats = StudyStats.of(snapshot);
    final colorScheme = context.colorScheme;
    return DashboardCard(
      onTap: () => BaseNavigator.push<void>(context, const StatisticsPage()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const DashboardCardHeader(title: '学习统计', chevron: true),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${stats.knownPercent}',
                style: DashboardText.figure(
                  context,
                  AppTextStyle.largeTitle,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(width: 2),
              Text(
                '%',
                style: AppTextStyle.headline
                    .of(context)
                    .copyWith(color: colorScheme.primary),
              ),
              const SizedBox(width: 8),
              Text(
                '已掌握',
                style: AppTextStyle.subheadline
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 12),
          StatBar(height: 10, segments: statSegments(context, stats)),
          const SizedBox(height: 16),
          StatTrio(
            known: stats.known,
            learning: stats.learning,
            fresh: stats.fresh,
            compact: true,
          ),
        ],
      ),
    );
  }
}

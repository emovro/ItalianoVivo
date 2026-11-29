import 'package:juanjuan/data/italiano.dart';
import 'package:juanjuan/features/italiano/italiano_providers.dart';
import 'package:juanjuan/features/italiano/italiano_ui.dart';
import 'package:juanjuan/features/italiano/stats_charts.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:juanjuan/views/dashboard/style.dart';
import 'package:juanjuan/views/dashboard/widgets/card.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How the study is going: what is known of the library, and what the last
/// week and the last weeks looked like. Every color on it is the theme's
/// primary color or a tint of it.
class StatisticsPage extends ConsumerStatefulWidget {
  const StatisticsPage({super.key});

  @override
  ConsumerState<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends ConsumerState<StatisticsPage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(italianoProvider.notifier).load());
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(italianoProvider);
    final snapshot = state.snapshot;
    return Scaffold(
      title: '统计',
      body: snapshot == null
          ? ItalianoLoading(error: state.error)
          : _buildBody(context, snapshot),
    );
  }

  Widget _buildBody(BuildContext context, AppSnapshot snapshot) {
    final stats = StudyStats.of(snapshot);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        context.sectionsTopPadding + 16,
        16,
        20 + context.bottomInset,
      ),
      children: [
        _MasteryCard(stats: stats),
        const SizedBox(height: 16),
        _WeekCard(stats: stats),
        const SizedBox(height: 16),
        _TotalsCard(stats: stats),
        const SizedBox(height: 16),
        _CalendarCard(stats: stats),
      ],
    );
  }
}

/// How much of the library is known, as a big figure, with the library as one
/// bar under it and the three counts under that.
class _MasteryCard extends StatelessWidget {
  const _MasteryCard({required this.stats});

  final StudyStats stats;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardCardHeader(
            title: '掌握进度',
            trailing: [DashboardLabel(label: '共 ${statCount(stats.total)} 词')],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${stats.knownPercent}',
                style: DashboardText.figure(
                  context,
                  AppTextStyle.display,
                  color: colorScheme.primary,
                ).copyWith(fontSize: 52, height: 1.0),
              ),
              const SizedBox(width: 2),
              Text(
                '%',
                style: AppTextStyle.title2
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.primary),
              ),
              const SizedBox(width: 10),
              Text(
                '已掌握',
                style: AppTextStyle.subheadline
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 16),
          StatBar(height: 14, segments: statSegments(context, stats)),
          const SizedBox(height: 20),
          StatTrio(
            known: stats.known,
            learning: stats.learning,
            fresh: stats.fresh,
          ),
        ],
      ),
    );
  }
}

/// The last seven days, a capsule each.
class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.stats});

  final StudyStats stats;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final legend = AppTextStyle.caption1
        .of(context)
        .copyWith(color: colorScheme.onSurfaceVariant);
    return DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardCardHeader(
            title: '近 7 天',
            trailing: [
              StatDot(color: colorScheme.primary),
              Text('新词', style: legend),
              StatDot(color: colorScheme.primary.withValues(alpha: 0.38)),
              Text('复习', style: legend),
            ],
          ),
          const SizedBox(height: 16),
          WeekBars(days: stats.week),
          const SizedBox(height: 16),
          Text(
            '本周新学 ${stats.weekNew} 词，复习 ${stats.weekReviewed} 次',
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// Four numbers that add up everything so far, in a grid ruled by hairlines
/// rather than boxed in tiles.
class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.stats});

  final StudyStats stats;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final rule = ColoredBox(
      color: colorScheme.onSurface.withValues(alpha: 0.08),
    );
    Widget pair(Widget start, Widget end) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: start),
          SizedBox(width: 1, child: rule),
          Expanded(child: end),
        ],
      ),
    );
    return DashboardCard(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: DashboardCardHeader(title: '累计'),
          ),
          const SizedBox(height: 4),
          pair(
            _Total(
              value: '${stats.streak}',
              unit: '天',
              label: '连续学习',
              accent: true,
            ),
            _Total(value: '${stats.activeDays}', unit: '天', label: '学习天数'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SizedBox(height: 1, child: rule),
          ),
          pair(
            _Total(value: statCount(stats.totalNew), unit: '词', label: '新学单词'),
            _Total(
              value: statCount(stats.totalReviewed),
              unit: '次',
              label: '复习次数',
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the totals: the number large, its unit small beside it, and what it
/// counts under both. The one that is [accent]ed is set in the theme's color.
class _Total extends StatelessWidget {
  const _Total({
    required this.value,
    required this.unit,
    required this.label,
    this.accent = false,
  });

  final String value;
  final String unit;
  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: value,
                    style: DashboardText.figure(
                      context,
                      AppTextStyle.title1,
                      color: accent
                          ? colorScheme.primary
                          : colorScheme.onSurface,
                    ),
                  ),
                  TextSpan(
                    text: ' $unit',
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
              maxLines: 1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// The last five weeks as a calendar, a circle a day.
class _CalendarCard extends StatelessWidget {
  const _CalendarCard({required this.stats});

  final StudyStats stats;

  @override
  Widget build(BuildContext context) {
    return DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const DashboardCardHeader(
            title: '学习日历',
            trailing: [DashboardLabel(label: '近 5 周')],
          ),
          const SizedBox(height: 16),
          StatHeatmap(cells: stats.calendar(), today: stats.today),
        ],
      ),
    );
  }
}

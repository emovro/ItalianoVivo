import 'package:juanjuan/features/italiano/stats_charts.dart';
import 'package:juanjuan/ui/ui.dart';
import 'package:juanjuan/views/dashboard/style.dart';
import 'package:juanjuan/views/dashboard/widgets/card.dart';
import 'package:flutter/widgets.dart';

/// The card at the head of a day's page: what the day asks and how far along it
/// is, as a big figure over a bar, and the way in underneath. It says nothing
/// more than that: no count of what is left and no percentage. The Today page
/// and the Review page both open on this card, so the two read as one app. It
/// uses the theme's color and nothing else.
class DayCard extends StatelessWidget {
  const DayCard({
    super.key,
    required this.title,
    required this.done,
    required this.total,
    required this.action,
  });

  final String title;
  final int done;
  final int total;

  /// What is pressed to begin, laid across the foot of the card.
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final ratio = total <= 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    final figure = DashboardText.figure(
      context,
      AppTextStyle.display,
      color: colorScheme.primary,
    ).copyWith(fontSize: 52, height: 1.0);
    return DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardCardHeader(title: title),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              // The figure counts up to where it now stands, as the bar grows.
              TweenAnimationBuilder<double>(
                tween: Tween(end: done.toDouble()),
                duration: context.motionDuration(
                  const Duration(milliseconds: 600),
                ),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) =>
                    Text('${value.round()}', style: figure),
              ),
              const SizedBox(width: 8),
              Text(
                '/ $total',
                style: AppTextStyle.title2
                    .of(context)
                    .toTabular
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 16),
          StatProgress(value: ratio, drawsIn: true),
          const SizedBox(height: 18),
          action,
        ],
      ),
    );
  }
}

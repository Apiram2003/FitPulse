import 'package:flutter/material.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/widgets/app_card.dart';
import '../models/fitness_goal.dart';
import '../models/goal_calculation_engine.dart';

/// Reusable Daily Goal Progress widget for M07.7 Fitness Goals and M07.8
/// Main Dashboard integration.
class DailyGoalProgressWidget extends StatelessWidget {
  const DailyGoalProgressWidget({
    super.key,
    required this.summary,
    this.onTap,
  });

  final DailyGoalProgressSummary summary;
  final VoidCallback? onTap;

  IconData _categoryIcon(GoalCategory category) {
    switch (category) {
      case GoalCategory.workout:
        return Icons.fitness_center;
      case GoalCategory.nutrition:
        return Icons.restaurant_outlined;
      case GoalCategory.hydration:
        return Icons.water_drop_outlined;
      case GoalCategory.sleep:
        return Icons.bedtime_outlined;
      case GoalCategory.weight:
        return Icons.monitor_weight_outlined;
    }
  }

  String _categoryStatusText(DailyCategoryProgress cat) {
    if (cat.isRestDay) return 'Rest day';
    if (!cat.isApplicable) return 'Not configured';
    if (cat.isAchieved) return 'Achieved';
    if (!cat.hasData) return 'Missing data';
    return 'In progress';
  }

  IconData _statusIcon(DailyCategoryProgress cat) {
    if (cat.isRestDay) return Icons.self_improvement;
    if (!cat.isApplicable) return Icons.remove_circle_outline;
    if (cat.isAchieved) return Icons.check_circle_outline;
    if (!cat.hasData) return Icons.help_outline;
    return Icons.timelapse;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pct = summary.percentage;
    final pctLabel = pct == null ? 'N/A' : '${pct.toStringAsFixed(0)}%';
    final progressValue = pct == null ? 0.0 : (pct / 100.0).clamp(0.0, 1.0);
    final subtitle = summary.hasApplicableGoals
        ? '${summary.achievedCategories} / ${summary.applicableCategories} categories achieved'
        : 'No applicable daily goals';

    return Semantics(
      label: 'Daily Goal Progress: $pctLabel, $subtitle',
      child: AppCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 68,
                  height: 68,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: progressValue,
                        strokeWidth: 7,
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                      ),
                      Text(pctLabel, style: theme.textTheme.titleMedium),
                    ],
                  ),
                ),
                const SizedBox(width: AppDimensions.space16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Daily Goal Progress',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppDimensions.space4),
                      Text(subtitle, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: AppDimensions.space4),
                      Text(
                        'Date: ${summary.date}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.space12),
            for (final cat in GoalCalculationEngine.dailyCategories) ...[
              Builder(
                builder: (context) {
                  final item = summary.categories[cat]!;
                  final statusText = _categoryStatusText(item);
                  final statusColor = item.isAchieved
                      ? theme.colorScheme.primary
                      : (item.isApplicable
                            ? theme.colorScheme.secondary
                            : theme.colorScheme.outline);
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppDimensions.space4,
                    ),
                    child: Row(
                      children: [
                        Icon(_categoryIcon(cat), size: 18, color: statusColor),
                        const SizedBox(width: AppDimensions.space8),
                        Expanded(
                          child: Text(
                            '${cat.label} goal',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        Icon(_statusIcon(item), size: 16, color: statusColor),
                        const SizedBox(width: AppDimensions.space4),
                        Flexible(
                          child: Text(
                            statusText,
                            textAlign: TextAlign.end,
                            style: theme.textTheme.bodySmall!.copyWith(
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

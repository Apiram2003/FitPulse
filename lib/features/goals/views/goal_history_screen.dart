import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/sync_status_indicator.dart';
import '../models/fitness_goal.dart';
import '../viewmodels/goals_viewmodel.dart';

/// Goal History & Weekly Achievement Overview screen (M07.7).
class GoalHistoryScreen extends StatefulWidget {
  const GoalHistoryScreen({super.key});

  @override
  State<GoalHistoryScreen> createState() => _GoalHistoryScreenState();
}

class _GoalHistoryScreenState extends State<GoalHistoryScreen> {
  GoalCategory? _categoryFilter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<GoalsViewModel>();
    final goalsById = {for (final g in vm.goals) g.goalId: g};

    final entries = vm.historyEntries.where((entry) {
      if (_categoryFilter == null) return true;
      final goal = goalsById[entry.goalId];
      return goal?.category == _categoryFilter;
    }).toList();

    final achievedCount = entries
        .where((e) => e.achievementStatus == GoalAchievementStatus.achieved)
        .length;

    return Scaffold(
      appBar: AppBar(title: const Text('Goal History')),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Achievement Overview',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  '${entries.length} snapshots recorded · $achievedCount achieved',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: AppDimensions.space8),
                FilledButton.icon(
                  onPressed: vm.isSaving
                      ? null
                      : () async {
                          await vm.recordHistorySnapshots();
                        },
                  icon: const Icon(Icons.save_alt),
                  label: const Text('Save Today Snapshot'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
          Wrap(
            spacing: AppDimensions.space8,
            runSpacing: AppDimensions.space8,
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: _categoryFilter == null,
                onSelected: (_) => setState(() => _categoryFilter = null),
              ),
              for (final cat in GoalCategory.values)
                ChoiceChip(
                  label: Text(cat.label),
                  selected: _categoryFilter == cat,
                  onSelected: (_) => setState(() => _categoryFilter = cat),
                ),
            ],
          ),
          const SizedBox(height: AppDimensions.space12),
          if (entries.isEmpty)
            const EmptyStateWidget(
              icon: Icons.history,
              title: 'No goal history yet',
              description:
                  'Tap Save Today Snapshot to record historical goal progress.',
            )
          else
            for (final entry in entries) ...[
              Builder(
                builder: (context) {
                  final goal = goalsById[entry.goalId];
                  final title = goal?.goalName ?? entry.goalId;
                  final unit =
                      (entry.targetSnapshot['unit'] as String?) ?? '';
                  final targetVal = entry.targetSnapshot['targetValue'];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppDimensions.space8),
                    child: AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '$title · ${entry.recordDate}',
                                  style: theme.textTheme.titleSmall,
                                ),
                              ),
                              if (entry.hasPendingWrites || entry.isFromCache)
                                SyncStatusIndicator(
                                  status: entry.hasPendingWrites
                                      ? SyncStatus.pending
                                      : SyncStatus.offline,
                                ),
                            ],
                          ),
                          const SizedBox(height: AppDimensions.space4),
                          Text(
                            'Status: ${entry.achievementStatus.label}'
                            '${entry.progressPercentage != null ? ' (${entry.progressPercentage!.toStringAsFixed(0)}%)' : ''}',
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: AppDimensions.space4),
                          Text(
                            'Actual: ${entry.actualValue != null ? '${entry.actualValue!.toStringAsFixed(1)} $unit' : 'Missing data'}'
                            '${targetVal != null ? ' · Snapshot target: $targetVal $unit' : ''}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/sync_status_indicator.dart';
import '../../settings/viewmodels/settings_viewmodel.dart';
import '../viewmodels/sync_viewmodel.dart';

/// M09 Sync Centre screen showing network state, module sync status, pending
/// writes, cached-data notices, and manual Sync / Retry controls.
class SyncCentreScreen extends StatelessWidget {
  const SyncCentreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final syncVm = context.watch<SyncViewModel>();
    final settingsVm = context.watch<SettingsViewModel>();
    final modules = syncVm.moduleStates;

    final lastSyncText = syncVm.lastConfirmedSyncAt == null
        ? 'Not yet confirmed in this session'
        : '${settingsVm.formatIsoDate(FitPulseDateTime.formatLocalDate(syncVm.lastConfirmedSyncAt!))} '
              '${settingsVm.formatTime(syncVm.lastConfirmedSyncAt!)}';

    return Scaffold(
      appBar: AppBar(title: const Text('Sync Centre')),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Synchronisation Overview',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    SyncStatusIndicator(status: syncVm.overallStatus),
                  ],
                ),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  'Network: ${syncVm.networkState.label}',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: AppDimensions.space4),
                Text(
                  'Last confirmed sync: $lastSyncText',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppDimensions.space4),
                Text(
                  syncVm.hasAnyPendingWrites
                      ? 'Pending local changes detected. Keep the app online to finish server acknowledgement.'
                      : 'No pending local writes detected across loaded modules.',
                  style: theme.textTheme.bodySmall,
                ),
                if (syncVm.hasAnyCachedData) ...[
                  const SizedBox(height: AppDimensions.space8),
                  Text(
                    'Cached-data notice: Some modules are currently displaying locally cached Firestore records.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.tertiary,
                    ),
                  ),
                ],
                const SizedBox(height: AppDimensions.space12),
                AppButton(
                  label: syncVm.hasAnyError ? 'Retry Sync' : 'Sync Now',
                  icon: Icons.sync,
                  loading: syncVm.isSyncing,
                  onPressed: syncVm.syncNow,
                ),
              ],
            ),
          ),
          if (syncVm.syncError != null)
            AppCard(
              child: Text(
                syncVm.syncError!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          if (syncVm.syncMessage != null)
            AppCard(
              child: Text(
                syncVm.syncMessage!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'How Automatic Synchronisation Works',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppDimensions.space4),
                Text(
                  'FitPulse uses Cloud Firestore offline persistence. Eligible changes made offline are queued locally and synchronised automatically when Firebase becomes reachable. Last-write-wins applies to concurrent field updates.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space8),
          Text(
            'Module Status',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: AppDimensions.space8),
          for (final mod in modules)
            Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.space8),
              child: AppCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(mod.id.label, style: theme.textTheme.bodyLarge),
                          if (mod.detail != null) ...[
                            const SizedBox(height: AppDimensions.space4),
                            Text(
                              mod.detail!,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: AppDimensions.space8),
                    SyncStatusIndicator(status: mod.status),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

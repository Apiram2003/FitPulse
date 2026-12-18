import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/sync_status_indicator.dart';
import '../viewmodels/settings_viewmodel.dart';
import '../viewmodels/theme_viewmodel.dart';

/// M08.2 Application Settings screen supporting Light/Dark theme, English,
/// Metric units, date/time formats, first day of week, default analytics
/// period, and M08.3 notification preference preparation.
class ApplicationSettingsScreen extends StatelessWidget {
  const ApplicationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<SettingsViewModel>();
    final themeVm = context.watch<ThemeViewModel>();
    final s = vm.settings;

    return Scaffold(
      appBar: AppBar(title: const Text('Application Settings')),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          if (!vm.isGuest &&
              (vm.hasPendingWrites || vm.isFromCache || vm.syncMessage != null))
            Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.space12),
              child: SyncStatusIndicator(
                status: vm.syncMessage != null
                    ? SyncStatus.error
                    : (vm.hasPendingWrites
                          ? SyncStatus.pending
                          : SyncStatus.offline),
              ),
            ),
          if (vm.isGuest)
            Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.space12),
              child: Text(
                'Guest Mode saves display preferences locally on this device only.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Appearance & Locale', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppDimensions.space8),
                DropdownButtonFormField<String>(
                  initialValue: themeVm.mode == ThemeMode.dark
                      ? 'dark'
                      : 'light',
                  decoration: const InputDecoration(labelText: 'Theme'),
                  items: const [
                    DropdownMenuItem(value: 'light', child: Text('Light')),
                    DropdownMenuItem(value: 'dark', child: Text('Dark')),
                  ],
                  onChanged: (v) async {
                    if (v == null) return;
                    await themeVm.select(
                      v == 'dark' ? ThemeMode.dark : ThemeMode.light,
                    );
                    await vm.updateSettings(s.copyWith(themeMode: v));
                  },
                ),
                const SizedBox(height: AppDimensions.space12),
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Language'),
                  subtitle: Text('English (en)'),
                ),
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Measurement System'),
                  subtitle: Text('Metric (kg, cm, ml, kcal)'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Display & Analytics', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppDimensions.space8),
                DropdownButtonFormField<String>(
                  initialValue: s.dateFormat,
                  decoration: const InputDecoration(labelText: 'Date Format'),
                  items: const [
                    DropdownMenuItem(
                      value: 'yyyy-MM-dd',
                      child: Text('YYYY-MM-DD (2026-12-18)'),
                    ),
                    DropdownMenuItem(
                      value: 'dd/MM/yyyy',
                      child: Text('DD/MM/YYYY (18/12/2026)'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      vm.updateSettings(s.copyWith(dateFormat: v));
                    }
                  },
                ),
                const SizedBox(height: AppDimensions.space12),
                DropdownButtonFormField<String>(
                  initialValue: s.timeFormat,
                  decoration: const InputDecoration(labelText: 'Time Format'),
                  items: const [
                    DropdownMenuItem(
                      value: '24h',
                      child: Text('24-hour (18:30)'),
                    ),
                    DropdownMenuItem(
                      value: '12h',
                      child: Text('12-hour (6:30 PM)'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      vm.updateSettings(s.copyWith(timeFormat: v));
                    }
                  },
                ),
                const SizedBox(height: AppDimensions.space12),
                DropdownButtonFormField<String>(
                  initialValue: s.firstDayOfWeek,
                  decoration: const InputDecoration(
                    labelText: 'First Day of Week',
                  ),
                  items: const [
                    DropdownMenuItem(value: 'monday', child: Text('Monday')),
                    DropdownMenuItem(value: 'sunday', child: Text('Sunday')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      vm.updateSettings(s.copyWith(firstDayOfWeek: v));
                    }
                  },
                ),
                const SizedBox(height: AppDimensions.space12),
                DropdownButtonFormField<String>(
                  initialValue: s.defaultAnalyticsPeriod,
                  decoration: const InputDecoration(
                    labelText: 'Default Analytics Period',
                  ),
                  items: const [
                    DropdownMenuItem(value: '7d', child: Text('7 Days (7D)')),
                    DropdownMenuItem(value: '30d', child: Text('30 Days (30D)')),
                    DropdownMenuItem(value: '90d', child: Text('90 Days (90D)')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      vm.updateSettings(
                        s.copyWith(defaultAnalyticsPeriod: v),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Notification Preferences (Prepared for M08.3)',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppDimensions.space4),
                Text(
                  'Preference storage is prepared for M08.3. Local Android notification scheduling and delivery are not yet active in M08.2.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  'Master reminders: ${s.notificationPreferences.enabled ? 'Enabled' : 'Disabled'} · Quiet hours: ${s.quietHours.enabled ? '${s.quietHours.startTime}–${s.quietHours.endTime}' : 'Disabled'} · Privacy: ${s.notificationPrivacy}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

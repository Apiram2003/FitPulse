import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/sync_status_indicator.dart';
import '../../settings/models/app_settings.dart';
import '../../settings/viewmodels/settings_viewmodel.dart';
import '../models/notification_schedule_config.dart';
import '../services/notification_service.dart';
import '../viewmodels/notifications_viewmodel.dart';

/// M08.3 Local Notifications Settings screen.
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<NotificationsViewModel>().refreshPermissionStatus();
    });
  }

  Future<void> _pickTime({
    required String currentHhmm,
    required ValueChanged<String> onSelected,
  }) async {
    final mins = ReminderTimeUtils.toMinutes(currentHhmm) ?? 8 * 60;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: mins ~/ 60, minute: mins % 60),
    );
    if (picked == null || !mounted) return;
    final formatted = ReminderTimeUtils.fromMinutes(
      picked.hour * 60 + picked.minute,
    );
    onSelected(formatted);
  }

  Future<void> _updatePrefs(
    SettingsViewModel settingsVm,
    NotificationsViewModel notifVm,
    AppSettings next,
  ) async {
    await settingsVm.updateSettings(next);
    await notifVm.updateDependencies(settings: next);
  }

  String _formatTimeLabel(SettingsViewModel settingsVm, String hhmm) {
    final mins = ReminderTimeUtils.toMinutes(hhmm);
    if (mins == null) return hhmm;
    final now = DateTime.now();
    return settingsVm.formatTime(
      DateTime(now.year, now.month, now.day, mins ~/ 60, mins % 60),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settingsVm = context.watch<SettingsViewModel>();
    final notifVm = context.watch<NotificationsViewModel>();
    final settings = settingsVm.settings;
    final prefs = settings.notificationPreferences;
    final quiet = settings.quietHours;
    final config = notifVm.config;

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: settingsVm.isLoading || notifVm.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppDimensions.screenPadding),
              children: [
                if (settingsVm.hasPendingWrites || settingsVm.isFromCache)
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: AppDimensions.space12,
                    ),
                    child: SyncStatusIndicator(
                      status: settingsVm.hasPendingWrites
                          ? SyncStatus.pending
                          : SyncStatus.offline,
                    ),
                  ),
                _buildPermissionCard(theme, notifVm),
                if (settingsVm.errorMessage != null ||
                    notifVm.errorMessage != null)
                  AppCard(
                    child: Text(
                      settingsVm.errorMessage ?? notifVm.errorMessage!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                if (notifVm.statusMessage != null)
                  AppCard(
                    child: Text(
                      notifVm.statusMessage!,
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
                        'Account-Synchronised Preferences',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppDimensions.space4),
                      Text(
                        'Stored in your account preferences. Reminder times and intervals below are stored locally on this device (${notifVm.timeZoneName}).',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppDimensions.space8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Enable Reminders'),
                        subtitle: const Text(
                          'Master switch for all local FitPulse reminders',
                        ),
                        value: prefs.enabled,
                        onChanged: (v) => _updatePrefs(
                          settingsVm,
                          notifVm,
                          settings.copyWith(
                            notificationPreferences: prefs.copyWith(enabled: v),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimensions.space8),
                _buildCategorySection(
                  theme: theme,
                  title: 'Workout Reminders',
                  subtitle:
                      'Uses scheduled workout plans and your preferred workout days.',
                  enabled: prefs.enabled && prefs.workoutReminders,
                  masterEnabled: prefs.enabled,
                  onToggle: (v) => _updatePrefs(
                    settingsVm,
                    notifVm,
                    settings.copyWith(
                      notificationPreferences: prefs.copyWith(
                        workoutReminders: v,
                      ),
                    ),
                  ),
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: config.workoutLeadMinutes,
                      decoration: const InputDecoration(
                        labelText: 'Notify Before Workout',
                      ),
                      items: NotificationScheduleConfig
                          .allowedWorkoutLeadMinutes
                          .map(
                            (m) => DropdownMenuItem(
                              value: m,
                              child: Text(
                                m == 0 ? 'At scheduled time' : '$m minutes before',
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: prefs.enabled && prefs.workoutReminders
                          ? (v) {
                              if (v == null) return;
                              notifVm.updateScheduleConfig(
                                config.copyWith(workoutLeadMinutes: v),
                              );
                            }
                          : null,
                    ),
                    const SizedBox(height: AppDimensions.space8),
                    _TimeRow(
                      label: 'Default Workout Time',
                      value: _formatTimeLabel(
                        settingsVm,
                        config.workoutFallbackTime,
                      ),
                      enabled: prefs.enabled && prefs.workoutReminders,
                      onTap: () => _pickTime(
                        currentHhmm: config.workoutFallbackTime,
                        onSelected: (t) => notifVm.updateScheduleConfig(
                          config.copyWith(workoutFallbackTime: t),
                        ),
                      ),
                    ),
                  ],
                ),
                _buildCategorySection(
                  theme: theme,
                  title: 'Meal Reminders',
                  subtitle:
                      'Reminders do not record meals automatically. Log meals after eating.',
                  enabled: prefs.enabled && prefs.mealReminders,
                  masterEnabled: prefs.enabled,
                  onToggle: (v) => _updatePrefs(
                    settingsVm,
                    notifVm,
                    settings.copyWith(
                      notificationPreferences: prefs.copyWith(mealReminders: v),
                    ),
                  ),
                  children: [
                    _TimeRow(
                      label: 'Breakfast Time',
                      value: _formatTimeLabel(settingsVm, config.breakfastTime),
                      enabled: prefs.enabled && prefs.mealReminders,
                      onTap: () => _pickTime(
                        currentHhmm: config.breakfastTime,
                        onSelected: (t) => notifVm.updateScheduleConfig(
                          config.copyWith(breakfastTime: t),
                        ),
                      ),
                    ),
                    _TimeRow(
                      label: 'Lunch Time',
                      value: _formatTimeLabel(settingsVm, config.lunchTime),
                      enabled: prefs.enabled && prefs.mealReminders,
                      onTap: () => _pickTime(
                        currentHhmm: config.lunchTime,
                        onSelected: (t) => notifVm.updateScheduleConfig(
                          config.copyWith(lunchTime: t),
                        ),
                      ),
                    ),
                    _TimeRow(
                      label: 'Dinner Time',
                      value: _formatTimeLabel(settingsVm, config.dinnerTime),
                      enabled: prefs.enabled && prefs.mealReminders,
                      onTap: () => _pickTime(
                        currentHhmm: config.dinnerTime,
                        onSelected: (t) => notifVm.updateScheduleConfig(
                          config.copyWith(dinnerTime: t),
                        ),
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Snack Reminder'),
                      value: config.snackEnabled,
                      onChanged: prefs.enabled && prefs.mealReminders
                          ? (v) => notifVm.updateScheduleConfig(
                              config.copyWith(snackEnabled: v),
                            )
                          : null,
                    ),
                    if (config.snackEnabled)
                      _TimeRow(
                        label: 'Snack Time',
                        value: _formatTimeLabel(settingsVm, config.snackTime),
                        enabled: prefs.enabled && prefs.mealReminders,
                        onTap: () => _pickTime(
                          currentHhmm: config.snackTime,
                          onSelected: (t) => notifVm.updateScheduleConfig(
                            config.copyWith(snackTime: t),
                          ),
                        ),
                      ),
                  ],
                ),
                _buildCategorySection(
                  theme: theme,
                  title: 'Water Reminders',
                  subtitle:
                      'Periodic hydration check-ins within your daily window.',
                  enabled: prefs.enabled && prefs.waterReminders,
                  masterEnabled: prefs.enabled,
                  onToggle: (v) => _updatePrefs(
                    settingsVm,
                    notifVm,
                    settings.copyWith(
                      notificationPreferences: prefs.copyWith(
                        waterReminders: v,
                      ),
                    ),
                  ),
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: config.waterIntervalHours,
                      decoration: const InputDecoration(
                        labelText: 'Reminder Interval',
                      ),
                      items: NotificationScheduleConfig.allowedWaterIntervals
                          .map(
                            (h) => DropdownMenuItem(
                              value: h,
                              child: Text('Every $h hour${h == 1 ? '' : 's'}'),
                            ),
                          )
                          .toList(),
                      onChanged: prefs.enabled && prefs.waterReminders
                          ? (v) {
                              if (v == null) return;
                              notifVm.updateScheduleConfig(
                                config.copyWith(waterIntervalHours: v),
                              );
                            }
                          : null,
                    ),
                    const SizedBox(height: AppDimensions.space8),
                    _TimeRow(
                      label: 'Window Start',
                      value: _formatTimeLabel(
                        settingsVm,
                        config.waterStartTime,
                      ),
                      enabled: prefs.enabled && prefs.waterReminders,
                      onTap: () => _pickTime(
                        currentHhmm: config.waterStartTime,
                        onSelected: (t) => notifVm.updateScheduleConfig(
                          config.copyWith(waterStartTime: t),
                        ),
                      ),
                    ),
                    _TimeRow(
                      label: 'Window End',
                      value: _formatTimeLabel(settingsVm, config.waterEndTime),
                      enabled: prefs.enabled && prefs.waterReminders,
                      onTap: () => _pickTime(
                        currentHhmm: config.waterEndTime,
                        onSelected: (t) => notifVm.updateScheduleConfig(
                          config.copyWith(waterEndTime: t),
                        ),
                      ),
                    ),
                  ],
                ),
                _buildCategorySection(
                  theme: theme,
                  title: 'Sleep Reminders',
                  subtitle:
                      'Configurable bedtime reminder. Sleep is logged manually.',
                  enabled: prefs.enabled && prefs.sleepReminders,
                  masterEnabled: prefs.enabled,
                  onToggle: (v) => _updatePrefs(
                    settingsVm,
                    notifVm,
                    settings.copyWith(
                      notificationPreferences: prefs.copyWith(
                        sleepReminders: v,
                      ),
                    ),
                  ),
                  children: [
                    _TimeRow(
                      label: 'Bedtime Reminder',
                      value: _formatTimeLabel(settingsVm, config.sleepBedtime),
                      enabled: prefs.enabled && prefs.sleepReminders,
                      onTap: () => _pickTime(
                        currentHhmm: config.sleepBedtime,
                        onSelected: (t) => notifVm.updateScheduleConfig(
                          config.copyWith(sleepBedtime: t),
                        ),
                      ),
                    ),
                  ],
                ),
                _buildCategorySection(
                  theme: theme,
                  title: 'Goal & Daily Summary Reminders',
                  subtitle:
                      'Goal reminders respect each goal\'s reminder toggle. Summary reminders use generic prompts.',
                  enabled:
                      prefs.enabled &&
                      (prefs.goalReminders || prefs.dailySummaryReminders),
                  masterEnabled: prefs.enabled,
                  showTopSwitch: false,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Fitness Goal Reminders'),
                      value: prefs.goalReminders,
                      onChanged: prefs.enabled
                          ? (v) => _updatePrefs(
                              settingsVm,
                              notifVm,
                              settings.copyWith(
                                notificationPreferences: prefs.copyWith(
                                  goalReminders: v,
                                ),
                              ),
                            )
                          : null,
                    ),
                    _TimeRow(
                      label: 'Goal Check-in Time',
                      value: _formatTimeLabel(
                        settingsVm,
                        config.goalReminderTime,
                      ),
                      enabled: prefs.enabled && prefs.goalReminders,
                      onTap: () => _pickTime(
                        currentHhmm: config.goalReminderTime,
                        onSelected: (t) => notifVm.updateScheduleConfig(
                          config.copyWith(goalReminderTime: t),
                        ),
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Daily Summary Reminder'),
                      value: prefs.dailySummaryReminders,
                      onChanged: prefs.enabled
                          ? (v) => _updatePrefs(
                              settingsVm,
                              notifVm,
                              settings.copyWith(
                                notificationPreferences: prefs.copyWith(
                                  dailySummaryReminders: v,
                                ),
                              ),
                            )
                          : null,
                    ),
                    _TimeRow(
                      label: 'Daily Summary Time',
                      value: _formatTimeLabel(
                        settingsVm,
                        config.dailySummaryTime,
                      ),
                      enabled: prefs.enabled && prefs.dailySummaryReminders,
                      onTap: () => _pickTime(
                        currentHhmm: config.dailySummaryTime,
                        onSelected: (t) => notifVm.updateScheduleConfig(
                          config.copyWith(dailySummaryTime: t),
                        ),
                      ),
                    ),
                  ],
                ),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Quiet Hours & Notification Privacy',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppDimensions.space4),
                      Text(
                        'Reminders scheduled inside Quiet Hours (including overnight) are skipped.',
                        style: theme.textTheme.bodySmall,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Enable Quiet Hours'),
                        value: quiet.enabled,
                        onChanged: (v) => _updatePrefs(
                          settingsVm,
                          notifVm,
                          settings.copyWith(
                            quietHours: quiet.copyWith(enabled: v),
                          ),
                        ),
                      ),
                      _TimeRow(
                        label: 'Quiet Hours Start',
                        value: _formatTimeLabel(settingsVm, quiet.startTime),
                        enabled: quiet.enabled,
                        onTap: () => _pickTime(
                          currentHhmm: quiet.startTime,
                          onSelected: (t) => _updatePrefs(
                            settingsVm,
                            notifVm,
                            settings.copyWith(
                              quietHours: quiet.copyWith(startTime: t),
                            ),
                          ),
                        ),
                      ),
                      _TimeRow(
                        label: 'Quiet Hours End',
                        value: _formatTimeLabel(settingsVm, quiet.endTime),
                        enabled: quiet.enabled,
                        onTap: () => _pickTime(
                          currentHhmm: quiet.endTime,
                          onSelected: (t) => _updatePrefs(
                            settingsVm,
                            notifVm,
                            settings.copyWith(
                              quietHours: quiet.copyWith(endTime: t),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppDimensions.space12),
                      DropdownButtonFormField<String>(
                        initialValue: settings.notificationPrivacy,
                        decoration: const InputDecoration(
                          labelText: 'Notification Privacy',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'private',
                            child: Text('Private (Recommended)'),
                          ),
                          DropdownMenuItem(
                            value: 'full',
                            child: Text('Full Context'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          _updatePrefs(
                            settingsVm,
                            notifVm,
                            settings.copyWith(notificationPrivacy: v),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimensions.space8),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Verification & Pending Schedules',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppDimensions.space4),
                      Text(
                        'Pending local notifications on this device: ${notifVm.pending.length}. Android battery management may delay inexact reminders.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppDimensions.space12),
                      Wrap(
                        spacing: AppDimensions.space8,
                        runSpacing: AppDimensions.space8,
                        children: [
                          if (kDebugMode)
                            AppButton(
                              label: 'Send Test Notification (5s)',
                              icon: Icons.notifications_active_outlined,
                              onPressed: notifVm.scheduleTestNotification,
                            ),
                          AppButton(
                            label: 'Cancel All Pending',
                            icon: Icons.notifications_off_outlined,
                            variant: AppButtonVariant.outlined,
                            onPressed: notifVm.cancelAll,
                          ),
                        ],
                      ),
                      if (notifVm.pending.isNotEmpty) ...[
                        const SizedBox(height: AppDimensions.space12),
                        for (final item in notifVm.pending.take(6))
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppDimensions.space4,
                            ),
                            child: Text(
                              '• #${item.id}: ${item.title ?? 'FitPulse Reminder'}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        if (notifVm.pending.length > 6)
                          Text(
                            '...and ${notifVm.pending.length - 6} more',
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildPermissionCard(ThemeData theme, NotificationsViewModel notifVm) {
    final status = notifVm.permissionStatus;
    final isGranted = status == NotificationPermissionStatus.granted;
    final label = switch (status) {
      NotificationPermissionStatus.granted =>
        'Notification permission is granted on this device.',
      NotificationPermissionStatus.notRequested =>
        'Notification permission has not been requested yet.',
      NotificationPermissionStatus.denied =>
        'Notification permission was denied. Open Android Settings > Apps > FitPulse > Notifications to enable reminders.',
      NotificationPermissionStatus.disabledAtSystem =>
        'Notifications are disabled at the Android system level. Enable them in Android Settings.',
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isGranted
                    ? Icons.check_circle_outline
                    : Icons.notifications_paused_outlined,
                color: isGranted
                    ? theme.colorScheme.primary
                    : theme.colorScheme.error,
              ),
              const SizedBox(width: AppDimensions.space8),
              Expanded(
                child: Text(
                  isGranted ? 'Notifications Ready' : 'Permission Required',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.space8),
          Text(label, style: theme.textTheme.bodyMedium),
          if (!isGranted) ...[
            const SizedBox(height: AppDimensions.space12),
            AppButton(
              label: 'Enable Notifications',
              icon: Icons.security,
              onPressed: notifVm.requestPermission,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCategorySection({
    required ThemeData theme,
    required String title,
    required String subtitle,
    required bool enabled,
    required bool masterEnabled,
    ValueChanged<bool>? onToggle,
    bool showTopSwitch = true,
    required List<Widget> children,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppDimensions.space8),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showTopSwitch)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(title, style: theme.textTheme.titleMedium),
                subtitle: Text(subtitle, style: theme.textTheme.bodySmall),
                value: enabled,
                onChanged: masterEnabled ? onToggle : null,
              )
            else ...[
              Text(title, style: theme.textTheme.titleMedium),
              const SizedBox(height: AppDimensions.space4),
              Text(subtitle, style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: AppDimensions.space8),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final String value;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppDimensions.minTouchTarget,
        ),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: enabled
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).disabledColor,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: AppDimensions.space4),
            Icon(
              Icons.schedule,
              size: 18,
              color: enabled
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).disabledColor,
            ),
          ],
        ),
      ),
    );
  }
}

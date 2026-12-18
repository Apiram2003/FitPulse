import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/sync_status_indicator.dart';
import '../../analytics/models/analytics_models.dart';
import '../../auth/viewmodels/auth_session_controller.dart';
import '../../goals/models/fitness_goal.dart';
import '../../goals/viewmodels/goals_viewmodel.dart';
import '../../health/viewmodels/sleep_viewmodel.dart';
import '../../health/viewmodels/water_viewmodel.dart';
import '../../health/viewmodels/weight_viewmodel.dart';
import '../../nutrition/viewmodels/nutrition_viewmodel.dart';
import '../../settings/viewmodels/settings_viewmodel.dart';
import '../../workout/viewmodels/workout_viewmodel.dart';
import '../services/pdf_report_generator.dart';

/// M08.3 Progress Reports & PDF Export screen.
class ProgressReportsScreen extends StatefulWidget {
  const ProgressReportsScreen({super.key});

  @override
  State<ProgressReportsScreen> createState() => _ProgressReportsScreenState();
}

class _ProgressReportsScreenState extends State<ProgressReportsScreen> {
  AnalyticsPeriod _period = AnalyticsPeriod.days7;
  DateTime? _customStart;
  DateTime? _customEnd;
  bool _periodInitialized = false;

  bool _isGenerating = false;
  Uint8List? _generatedBytes;
  String? _generatedFilename;
  String? _statusMessage;
  String? _errorMessage;
  String? _boundUid;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = context.read<AuthSessionController?>();
    final currentUid = session?.user?.uid;
    if (_boundUid != currentUid) {
      _boundUid = currentUid;
      _generatedBytes = null;
      _generatedFilename = null;
      _statusMessage = null;
      _errorMessage = null;
    }
    if (!_periodInitialized) {
      _periodInitialized = true;
      _period = context.read<SettingsViewModel>().defaultAnalyticsPeriodEnum;
    }
  }

  @override
  void dispose() {
    _generatedBytes = null;
    super.dispose();
  }

  AnalyticsDateRange _currentRange() {
    if (_period == AnalyticsPeriod.custom &&
        _customStart != null &&
        _customEnd != null) {
      return AnalyticsDateRange.custom(start: _customStart!, end: _customEnd!);
    }
    return AnalyticsDateRange.fromPeriod(_period);
  }

  Future<void> _selectCustomRange() async {
    final now = DateTime.now();
    final initialStart = _customStart ?? now.subtract(const Duration(days: 6));
    final initialEnd = _customEnd ?? now;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: DateTimeRange(start: initialStart, end: initialEnd),
    );
    if (picked == null || !mounted) return;
    final err = AnalyticsDateRange.validateCustomRange(
      start: picked.start,
      end: picked.end,
      now: now,
    );
    if (err != null) {
      setState(() => _errorMessage = err);
      return;
    }
    setState(() {
      _period = AnalyticsPeriod.custom;
      _customStart = picked.start;
      _customEnd = picked.end;
      _errorMessage = null;
      _generatedBytes = null;
    });
  }

  ProgressReportData _buildReportData(BuildContext context) {
    final workoutVm = context.read<WorkoutViewModel>();
    final nutritionVm = context.read<NutritionViewModel>();
    final weightVm = context.read<WeightViewModel>();
    final waterVm = context.read<WaterViewModel>();
    final sleepVm = context.read<SleepViewModel>();
    final goalsVm = context.read<GoalsViewModel>();
    final session = context.read<AuthSessionController?>();

    final isGuest = workoutVm.isGuest;
    final accountLabel = isGuest
        ? 'Guest'
        : (session?.profile?.fullName ??
              session?.user?.displayName ??
              'FitPulse User');

    final isCachedIncomplete =
        !isGuest &&
        (workoutVm.hasPendingWrites ||
            nutritionVm.hasPendingWrites ||
            weightVm.hasPendingWrites ||
            waterVm.hasPendingWrites ||
            sleepVm.hasPendingWrites ||
            goalsVm.hasPendingWrites ||
            waterVm.records.any((r) => r.syncMetadata?.isFromCache ?? false) ||
            sleepVm.isFromCache ||
            goalsVm.isFromCache);

    return AnalyticsEngine.buildReportData(
      range: _currentRange(),
      accountLabel: accountLabel,
      isGuest: isGuest,
      isCachedIncomplete: isCachedIncomplete,
      sessions: workoutVm.sessions,
      meals: nutritionVm.mealRecords,
      weights: weightVm.records,
      waters: waterVm.records,
      sleeps: sleepVm.records,
      goals: goalsVm.goals,
      history: goalsVm.historyEntries,
      profileHeightCm: session?.profile?.heightCm,
      calorieTarget: goalsVm
          .activeGoalForMetric(GoalMetricType.calories)
          ?.targetValue,
      weightTargetKg:
          goalsVm.activeGoalForMetric(GoalMetricType.weightKg)?.targetValue ??
          weightVm.targetWeightKg,
      waterTargetMl: waterVm.dailyTargetMl,
      sleepTargetMinutes: sleepVm.dailyTargetMinutes,
    );
  }

  Future<Uint8List?> _ensureGenerated(BuildContext context) async {
    if (_generatedBytes != null) return _generatedBytes;
    final settingsVm = context.read<SettingsViewModel>();
    final report = _buildReportData(context);
    setState(() {
      _isGenerating = true;
      _errorMessage = null;
    });
    try {
      final bytes = await PdfReportGenerator.generate(
        report,
        formatIsoDate: settingsVm.formatIsoDate,
        formatDateTime: (dt) {
          final date = settingsVm.formatIsoDate(
            FitPulseDateTime.formatLocalDate(dt.toLocal()),
          );
          final time = settingsVm.formatTime(dt);
          return '$date $time';
        },
      );
      if (!mounted) return null;
      final filename = PdfReportGenerator.buildSafeFilename(report.range);
      setState(() {
        _generatedBytes = bytes;
        _generatedFilename = filename;
        _statusMessage = 'PDF generated successfully ($filename).';
        _isGenerating = false;
      });
      return bytes;
    } catch (e) {
      if (!mounted) return null;
      setState(() {
        _errorMessage = 'Could not generate PDF report: $e';
        _isGenerating = false;
      });
      return null;
    }
  }

  Future<void> _savePdf(BuildContext context) async {
    final bytes = await _ensureGenerated(context);
    if (bytes == null || !mounted) return;
    final filename = _generatedFilename ?? 'fitpulse_progress_report.pdf';
    if (kIsWeb) {
      await Printing.sharePdf(bytes: bytes, filename: filename);
      if (!mounted) return;
      setState(() => _statusMessage = 'Share interface opened for $filename.');
      return;
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$filename');
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      setState(() => _statusMessage = 'PDF saved successfully: ${file.path}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Could not save PDF: $e');
    }
  }

  Future<void> _sharePdf(BuildContext context) async {
    final bytes = await _ensureGenerated(context);
    if (bytes == null || !mounted) return;
    final filename = _generatedFilename ?? 'fitpulse_progress_report.pdf';
    try {
      await Printing.sharePdf(bytes: bytes, filename: filename);
      if (!mounted) return;
      setState(() => _statusMessage = 'Share interface opened.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Could not open share interface: $e');
    }
  }

  Future<void> _printPdf(BuildContext context) async {
    final bytes = await _ensureGenerated(context);
    if (bytes == null || !mounted) return;
    final filename = _generatedFilename ?? 'fitpulse_progress_report.pdf';
    try {
      await Printing.layoutPdf(
        name: filename,
        onLayout: (_) async => bytes,
      );
      if (!mounted) return;
      setState(() => _statusMessage = 'Print interface opened.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Could not open print interface: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settingsVm = context.watch<SettingsViewModel>();
    context.watch<WorkoutViewModel>();
    context.watch<NutritionViewModel>();
    context.watch<WeightViewModel>();
    context.watch<WaterViewModel>();
    context.watch<SleepViewModel>();
    context.watch<GoalsViewModel>();

    final report = _buildReportData(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Progress Reports')),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          if (report.isCachedIncomplete)
            const Padding(
              padding: EdgeInsets.only(bottom: AppDimensions.space12),
              child: SyncStatusIndicator(status: SyncStatus.offline),
            ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Report Period', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppDimensions.space8),
                Wrap(
                  spacing: AppDimensions.space8,
                  runSpacing: AppDimensions.space8,
                  children: [
                    for (final p in const [
                      AnalyticsPeriod.days7,
                      AnalyticsPeriod.days30,
                      AnalyticsPeriod.days90,
                    ])
                      ChoiceChip(
                        label: Text(p.label),
                        selected: _period == p,
                        onSelected: (_) => setState(() {
                          _period = p;
                          _errorMessage = null;
                          _generatedBytes = null;
                        }),
                      ),
                    ChoiceChip(
                      label: const Text('Custom'),
                      selected: _period == AnalyticsPeriod.custom,
                      onSelected: (_) => _selectCustomRange(),
                    ),
                  ],
                ),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  '${settingsVm.formatIsoDate(report.range.startDate)} to ${settingsVm.formatIsoDate(report.range.endDate)} (${report.range.dayCount} days)',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space8),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Privacy & Local Generation', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppDimensions.space4),
                Text(
                  'Reports are generated locally on your device without uploading personal data. Exported PDFs contain your personal fitness information—store and share them carefully.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space8),
          if (_errorMessage != null)
            AppCard(
              child: Text(
                _errorMessage!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          if (_statusMessage != null)
            AppCard(
              child: Text(
                _statusMessage!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Report Preview Summary', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppDimensions.space8),
                _SummaryRow('Account', report.accountLabel),
                _SummaryRow(
                  'Workouts Completed',
                  '${report.workout.completedCount} (${report.workout.totalDurationMinutes} min)',
                ),
                _SummaryRow(
                  'Avg Daily Calories',
                  report.nutrition.averageDailyCalories == null
                      ? 'N/A'
                      : '${report.nutrition.averageDailyCalories!.toStringAsFixed(0)} kcal',
                ),
                _SummaryRow(
                  'Latest Weight / BMI',
                  report.weight.latestWeightKg == null
                      ? 'N/A'
                      : '${report.weight.latestWeightKg!.toStringAsFixed(1)} kg'
                          '${report.weight.latestBmi != null ? ' (BMI ${report.weight.latestBmi!.toStringAsFixed(1)})' : ''}',
                ),
                _SummaryRow(
                  'Avg Daily Water',
                  report.water.averageDailyMl == null
                      ? 'N/A'
                      : '${report.water.averageDailyMl!.toStringAsFixed(0)} ml',
                ),
                _SummaryRow(
                  'Avg Sleep',
                  report.sleep.averageDailyMinutes == null
                      ? 'N/A'
                      : '${(report.sleep.averageDailyMinutes! / 60).toStringAsFixed(1)} hrs',
                ),
                _SummaryRow(
                  'Goal Snapshots',
                  '${report.goals.achievedCount} achieved / ${report.goals.snapshotCount} total',
                ),
                const SizedBox(height: AppDimensions.space12),
                Wrap(
                  spacing: AppDimensions.space8,
                  runSpacing: AppDimensions.space8,
                  children: [
                    AppButton(
                      label: 'Generate PDF',
                      icon: Icons.picture_as_pdf_outlined,
                      loading: _isGenerating,
                      onPressed: () => _ensureGenerated(context),
                    ),
                    AppButton(
                      label: 'Save PDF',
                      icon: Icons.save_alt,
                      variant: AppButtonVariant.outlined,
                      onPressed: _isGenerating ? null : () => _savePdf(context),
                    ),
                    AppButton(
                      label: 'Share PDF',
                      icon: Icons.share_outlined,
                      variant: AppButtonVariant.outlined,
                      onPressed:
                          _isGenerating ? null : () => _sharePdf(context),
                    ),
                    AppButton(
                      label: 'Print PDF',
                      icon: Icons.print_outlined,
                      variant: AppButtonVariant.outlined,
                      onPressed:
                          _isGenerating ? null : () => _printPdf(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_generatedBytes != null) ...[
            const SizedBox(height: AppDimensions.space8),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('PDF Preview', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppDimensions.space8),
                  SizedBox(
                    height: 440,
                    child: PdfPreview(
                      build: (_) async => _generatedBytes!,
                      useActions: false,
                      canChangeOrientation: false,
                      canChangePageFormat: false,
                      allowPrinting: false,
                      allowSharing: false,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

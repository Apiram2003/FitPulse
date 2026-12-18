import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/date_time_utils.dart';
import '../../analytics/models/analytics_models.dart';

/// Generates a local A4 FitPulse Progress Report PDF from [ProgressReportData]
/// using bundled Inter fonts (zero network or runtime font downloads).
abstract final class PdfReportGenerator {
  static const PdfColor _emerald = PdfColor.fromInt(0xFF059669);
  static const PdfColor _emeraldLight = PdfColor.fromInt(0xFFECFDF5);
  static const PdfColor _amber = PdfColor.fromInt(0xFFD97706);
  static const PdfColor _amberLight = PdfColor.fromInt(0xFFFEF3C7);
  static const PdfColor _ink = PdfColor.fromInt(0xFF111827);
  static const PdfColor _muted = PdfColor.fromInt(0xFF4B5563);
  static const PdfColor _border = PdfColor.fromInt(0xFFE5E7EB);
  static const PdfColor _surface = PdfColor.fromInt(0xFFF9FAFB);

  static pw.ThemeData? _cachedTheme;

  static Future<pw.ThemeData> _loadTheme() async {
    if (_cachedTheme != null) return _cachedTheme!;
    final regularData = await rootBundle.load('assets/fonts/Inter-Regular.ttf');
    final mediumData = await rootBundle.load('assets/fonts/Inter-Medium.ttf');
    final boldData = await rootBundle.load('assets/fonts/Inter-Bold.ttf');
    final regular = pw.Font.ttf(regularData);
    final medium = pw.Font.ttf(mediumData);
    final bold = pw.Font.ttf(boldData);
    _cachedTheme = pw.ThemeData.withFont(
      base: regular,
      bold: bold,
      italic: medium,
      boldItalic: bold,
    );
    return _cachedTheme!;
  }

  /// Generates a safe filename containing only the report date range (no email,
  /// UID, or unnecessary personal information).
  static String buildSafeFilename(AnalyticsDateRange range) =>
      'fitpulse_progress_report_${range.startDate}_to_${range.endDate}.pdf';

  static Future<Uint8List> generate(
    ProgressReportData report, {
    String Function(String isoDate)? formatIsoDate,
    String Function(DateTime dt)? formatDateTime,
  }) async {
    final theme = await _loadTheme();
    final fmtDate = formatIsoDate ?? (String d) => d;
    final fmtGenerated =
        formatDateTime ??
        (DateTime dt) {
          final l = dt.toLocal();
          final d = FitPulseDateTime.formatLocalDate(l);
          final hh = l.hour.toString().padLeft(2, '0');
          final mm = l.minute.toString().padLeft(2, '0');
          return '${fmtDate(d)} $hh:$mm';
        };

    final doc = pw.Document(
      title: 'FitPulse Personal Fitness Progress Report',
      author: 'FitPulse',
      theme: theme,
    );

    final periodLabel =
        '${fmtDate(report.range.startDate)} to ${fmtDate(report.range.endDate)} (${report.range.dayCount} days)';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(32, 32, 32, 40),
        header: (context) => _buildHeader(
          periodLabel: periodLabel,
          accountLabel: report.accountLabel,
          generatedAt: fmtGenerated(report.generatedAt),
          isFirstPage: context.pageNumber == 1,
        ),
        footer: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: _border, width: 0.5)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'FitPulse - Informational Progress Summary (Not Medical Advice)',
                style: const pw.TextStyle(fontSize: 8, color: _muted),
              ),
              pw.Text(
                'Page ${context.pageNumber} of ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 8, color: _muted),
              ),
            ],
          ),
        ),
        build: (context) => [
          if (report.isCachedIncomplete) ...[
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _amberLight,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _amber, width: 0.8),
              ),
              child: pw.Text(
                'Offline / Cached Data Notice: This report was generated while offline or with pending local writes. Some server records may not be reflected until synchronisation completes.',
                style: pw.TextStyle(
                  fontSize: 9,
                  color: _ink,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 12),
          ],
          _buildCompletenessBox(report),
          pw.SizedBox(height: 12),
          _sectionTitle('1. Workout Summary'),
          _kvTable([
            ('Completed Workouts', '${report.workout.completedCount}'),
            (
              'Partially Completed Sessions',
              '${report.workout.partiallyCompletedCount}',
            ),
            (
              'Total Eligible Duration',
              '${report.workout.totalDurationMinutes} min',
            ),
            (
              'Average Session Duration',
              report.workout.averageDurationMinutes == null
                  ? 'N/A'
                  : '${report.workout.averageDurationMinutes!.toStringAsFixed(1)} min',
            ),
            (
              'Weekly Frequency',
              '${report.workout.weeklyFrequency.toStringAsFixed(1)} / week',
            ),
            (
              'Exercises Completed',
              '${report.workout.totalExercisesCompleted}',
            ),
            (
              'Strength Volume',
              report.workout.strengthVolumeKg > 0
                  ? '${report.workout.strengthVolumeKg.toStringAsFixed(0)} kg'
                  : 'N/A',
            ),
            (
              'Personal Best (Strength)',
              report.workout.personalBestWeightKg == null
                  ? 'N/A'
                  : '${report.workout.personalBestWeightKg!.toStringAsFixed(1)} kg (${report.workout.personalBestExerciseName ?? ''})',
            ),
          ]),
          pw.SizedBox(height: 12),
          _sectionTitle('2. Nutrition Summary'),
          _kvTable([
            (
              'Logged Days / Meals',
              '${report.nutrition.loggedDayCount} days / ${report.nutrition.mealCount} meals',
            ),
            (
              'Total Calories',
              '${report.nutrition.totalCalories.toStringAsFixed(0)} kcal',
            ),
            (
              'Average Daily Calories (Logged Days)',
              report.nutrition.averageDailyCalories == null
                  ? 'N/A'
                  : '${report.nutrition.averageDailyCalories!.toStringAsFixed(0)} kcal',
            ),
            (
              'Configured Calorie Target',
              report.nutrition.calorieTarget == null
                  ? 'Not configured'
                  : '${report.nutrition.calorieTarget!.toStringAsFixed(0)} kcal/day',
            ),
            (
              'Total Protein / Carbs / Fat',
              '${report.nutrition.totalProteinG.toStringAsFixed(1)} g / '
                  '${report.nutrition.totalCarbsG.toStringAsFixed(1)} g / '
                  '${report.nutrition.totalFatG.toStringAsFixed(1)} g',
            ),
            (
              'Total Fibre (where available)',
              report.nutrition.totalFibreG == null
                  ? 'N/A'
                  : '${report.nutrition.totalFibreG!.toStringAsFixed(1)} g',
            ),
          ]),
          pw.SizedBox(height: 12),
          _sectionTitle('3. Weight & BMI Summary'),
          _kvTable([
            ('Recorded Entries', '${report.weight.recordCount}'),
            (
              'Starting Weight in Period',
              report.weight.startingWeightKg == null
                  ? 'N/A'
                  : '${report.weight.startingWeightKg!.toStringAsFixed(1)} kg',
            ),
            (
              'Latest Weight in Period',
              report.weight.latestWeightKg == null
                  ? 'N/A'
                  : '${report.weight.latestWeightKg!.toStringAsFixed(1)} kg',
            ),
            (
              'Net Weight Change',
              report.weight.weightChangeKg == null
                  ? 'N/A'
                  : '${report.weight.weightChangeKg! >= 0 ? '+' : ''}${report.weight.weightChangeKg!.toStringAsFixed(1)} kg',
            ),
            (
              'Latest BMI & Classification',
              report.weight.latestBmi == null
                  ? 'N/A'
                  : '${report.weight.latestBmi!.toStringAsFixed(1)} (${report.weight.latestBmiCategory ?? 'Unknown'})',
            ),
            (
              'Target Weight',
              report.weight.weightTargetKg == null
                  ? 'Not configured'
                  : '${report.weight.weightTargetKg!.toStringAsFixed(1)} kg',
            ),
          ]),
          pw.SizedBox(height: 12),
          _sectionTitle('4. Water Intake & Sleep Summary'),
          _kvTable([
            ('Hydration Logged Days', '${report.water.loggedDayCount}'),
            ('Total Water Intake', '${report.water.totalMl} ml'),
            (
              'Average Daily Water (Logged Days)',
              report.water.averageDailyMl == null
                  ? 'N/A'
                  : '${report.water.averageDailyMl!.toStringAsFixed(0)} ml',
            ),
            (
              'Current Daily Water Target',
              report.water.currentTargetMl == null
                  ? 'Not configured'
                  : '${report.water.currentTargetMl} ml',
            ),
            ('Sleep Recorded Days', '${report.sleep.recordedDayCount}'),
            (
              'Average Sleep Duration',
              report.sleep.averageDailyMinutes == null
                  ? 'N/A'
                  : '${(report.sleep.averageDailyMinutes! / 60).toStringAsFixed(1)} hrs (${report.sleep.averageDailyMinutes!.round()} min)',
            ),
            (
              'Average Sleep Quality (1-5)',
              report.sleep.averageQuality == null
                  ? 'N/A'
                  : report.sleep.averageQuality!.toStringAsFixed(1),
            ),
          ]),
          pw.SizedBox(height: 12),
          _sectionTitle('5. Fitness Goal Achievement & Comparisons'),
          _kvTable([
            ('Goal Snapshots in Period', '${report.goals.snapshotCount}'),
            ('Achieved', '${report.goals.achievedCount}'),
            ('In Progress', '${report.goals.inProgressCount}'),
            ('Not Achieved', '${report.goals.notAchievedCount}'),
            ('Not Applicable', '${report.goals.notApplicableCount}'),
          ]),
          if (report.goals.dailyProgressByDate.isNotEmpty) ...[
            pw.SizedBox(height: 8),
            _buildDailyGoalHistoryTable(report.goals.dailyProgressByDate, fmtDate),
          ],
          if (report.comparisons.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            _sectionTitle('6. Period Comparisons'),
            _kvTable([
              for (final c in report.comparisons) (c.label, c.summaryText),
            ]),
          ],
          pw.SizedBox(height: 14),
          _sectionTitle('Disclaimers'),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: _surface,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: _border, width: 0.6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                for (final d in report.disclaimers)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(bottom: 4),
                    child: pw.Text(
                      '• $d',
                      style: const pw.TextStyle(fontSize: 8.5, color: _muted),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildHeader({
    required String periodLabel,
    required String accountLabel,
    required String generatedAt,
    required bool isFirstPage,
  }) {
    if (!isFirstPage) {
      return pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 8),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'FitPulse - Personal Fitness Progress Report',
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: _emerald,
              ),
            ),
            pw.Text(
              periodLabel,
              style: const pw.TextStyle(fontSize: 8.5, color: _muted),
            ),
          ],
        ),
      );
    }

    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 14),
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: _emeraldLight,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: _emerald, width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'FITPULSE',
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: _emerald,
                ),
              ),
              pw.Text(
                'Generated: $generatedAt',
                style: const pw.TextStyle(fontSize: 8.5, color: _muted),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Personal Fitness Progress Report',
            style: pw.TextStyle(
              fontSize: 17,
              fontWeight: pw.FontWeight.bold,
              color: _ink,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Prepared for: $accountLabel',
            style: const pw.TextStyle(fontSize: 10, color: _ink),
          ),
          pw.Text(
            'Report Period: $periodLabel',
            style: const pw.TextStyle(fontSize: 9.5, color: _muted),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildCompletenessBox(ProgressReportData report) {
    final totalDays = report.range.dayCount;
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _surface,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _border, width: 0.6),
      ),
      child: pw.Text(
        'Data Completeness: Workout sessions (${report.workout.completedCount}), '
        'Nutrition logged ($totalDays-day window: ${report.nutrition.loggedDayCount} days), '
        'Weight entries (${report.weight.recordCount}), '
        'Hydration logged (${report.water.loggedDayCount} days), '
        'Sleep logged (${report.sleep.recordedDayCount} days). '
        'Unrecorded days are excluded from averages and never treated as zero.',
        style: const pw.TextStyle(fontSize: 8.5, color: _muted),
      ),
    );
  }

  static pw.Widget _sectionTitle(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Text(
        title,
        style: pw.TextStyle(
          fontSize: 12,
          fontWeight: pw.FontWeight.bold,
          color: _emerald,
        ),
      ),
    );
  }

  static pw.Widget _kvTable(List<(String, String)> rows) {
    return pw.Table(
      border: pw.TableBorder.all(color: _border, width: 0.5),
      columnWidths: const {
        0: pw.FlexColumnWidth(2.2),
        1: pw.FlexColumnWidth(2.8),
      },
      children: [
        for (var i = 0; i < rows.length; i++)
          pw.TableRow(
            decoration: pw.BoxDecoration(
              color: i.isEven ? PdfColors.white : _surface,
            ),
            children: [
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 5,
                ),
                child: pw.Text(
                  rows[i].$1,
                  style: const pw.TextStyle(fontSize: 9, color: _muted),
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 5,
                ),
                child: pw.Text(
                  rows[i].$2,
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: _ink,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  static pw.Widget _buildDailyGoalHistoryTable(
    Map<String, double?> byDate,
    String Function(String) fmtDate,
  ) {
    final entries = byDate.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final recent = entries.length > 14
        ? entries.sublist(entries.length - 14)
        : entries;
    return pw.Table(
      border: pw.TableBorder.all(color: _border, width: 0.5),
      columnWidths: const {
        0: pw.FlexColumnWidth(1.5),
        1: pw.FlexColumnWidth(1.5),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _emeraldLight),
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.all(5),
              child: pw.Text(
                'Date',
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _ink,
                ),
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(5),
              child: pw.Text(
                'Daily Goal Progress (Snapshot)',
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _ink,
                ),
              ),
            ),
          ],
        ),
        for (final e in recent)
          pw.TableRow(
            children: [
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 4,
                ),
                child: pw.Text(
                  fmtDate(e.key),
                  style: const pw.TextStyle(fontSize: 8.5, color: _ink),
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 4,
                ),
                child: pw.Text(
                  e.value == null ? 'N/A' : '${e.value!.toStringAsFixed(0)}%',
                  style: const pw.TextStyle(fontSize: 8.5, color: _ink),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/constants/app_dimensions.dart';
import '../models/hydration_calculator.dart';

/// Accessible bar chart for 7-day or 30-day water intake summaries.
class WaterIntakeChart extends StatelessWidget {
  const WaterIntakeChart({
    super.key,
    required this.summary,
    this.targetMl,
  });

  final WaterPeriodSummary summary;
  final int? targetMl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = summary.dailySummaries;
    if (summary.recordedDaysCount == 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppDimensions.space16),
        child: Text(
          'No water intake recorded in this ${summary.days}-day period.',
          style: theme.textTheme.bodyMedium!.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return Semantics(
      label:
          '${summary.days}-day water intake chart with ${summary.recordedDaysCount} recorded day(s), total ${summary.totalMl} ml.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 160,
            child: CustomPaint(
              painter: _WaterChartPainter(
                days: days,
                targetMl: targetMl,
                barColor: theme.colorScheme.primary,
                targetColor: theme.colorScheme.secondary,
                gridColor: theme.colorScheme.outlineVariant,
                labelColor: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: AppDimensions.space8),
          Wrap(
            spacing: AppDimensions.space12,
            runSpacing: AppDimensions.space4,
            children: [
              Text(
                'Total: ${summary.totalMl} ml',
                style: theme.textTheme.bodySmall,
              ),
              Text(
                'Recorded days: ${summary.recordedDaysCount}/${summary.days}',
                style: theme.textTheme.bodySmall,
              ),
              if (summary.averageRecordedDailyMl != null)
                Text(
                  'Avg (recorded days): ${summary.averageRecordedDailyMl!.toStringAsFixed(0)} ml/day',
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WaterChartPainter extends CustomPainter {
  _WaterChartPainter({
    required this.days,
    required this.targetMl,
    required this.barColor,
    required this.targetColor,
    required this.gridColor,
    required this.labelColor,
  });

  final List<DailyWaterSummary> days;
  final int? targetMl;
  final Color barColor;
  final Color targetColor;
  final Color gridColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 42.0;
    const rightPad = 8.0;
    const topPad = 12.0;
    const bottomPad = 12.0;

    final chartW = math.max(1.0, size.width - leftPad - rightPad);
    final chartH = math.max(1.0, size.height - topPad - bottomPad);

    var maxY = 0;
    for (final d in days) {
      if (d.totalMl > maxY) maxY = d.totalMl;
    }
    if (targetMl != null && targetMl! > maxY) maxY = targetMl!;
    if (maxY <= 0) maxY = 1000;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(leftPad, topPad + chartH),
      Offset(size.width - rightPad, topPad + chartH),
      gridPaint,
    );
    canvas.drawLine(
      Offset(leftPad, topPad),
      Offset(size.width - rightPad, topPad),
      gridPaint,
    );

    _drawText(canvas, '$maxY', Offset(0, topPad - 6));
    _drawText(canvas, '0', Offset(0, topPad + chartH - 8));

    if (targetMl != null && targetMl! > 0) {
      final ty = topPad + chartH * (1.0 - (targetMl! / maxY));
      final tPaint = Paint()
        ..color = targetColor
        ..strokeWidth = 1.5;
      canvas.drawLine(
        Offset(leftPad, ty),
        Offset(size.width - rightPad, ty),
        tPaint,
      );
    }

    final slotW = chartW / math.max(1, days.length);
    final barW = math.max(2.0, slotW * 0.62);
    final barPaint = Paint()..color = barColor;

    for (var i = 0; i < days.length; i++) {
      final d = days[i];
      if (d.totalMl <= 0) continue;
      final h = chartH * (d.totalMl / maxY);
      final left = leftPad + i * slotW + (slotW - barW) / 2;
      final top = topPad + chartH - h;
      canvas.drawRect(Rect.fromLTWH(left, top, barW, h), barPaint);
    }
  }

  void _drawText(Canvas canvas, String text, Offset offset) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: 10, color: labelColor),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 40);
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _WaterChartPainter old) =>
      old.days != days || old.targetMl != targetMl || old.barColor != barColor;
}

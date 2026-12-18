import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/constants/app_dimensions.dart';
import '../models/sleep_calculator.dart';

/// Custom-painted bar chart showing recorded sleep duration per day.
/// Unrecorded days (`null`) are left blank rather than interpolated.
class SleepDurationChart extends StatelessWidget {
  const SleepDurationChart({
    super.key,
    required this.dailySeries,
    this.targetMinutes,
    this.height = 170,
  });

  /// Ordered `YYYY-MM-DD -> totalMinutes?` map.
  final Map<String, int?> dailySeries;
  final int? targetMinutes;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final recordedValues = dailySeries.values.whereType<int>().toList();
    final recordedCount = recordedValues.length;
    final avgText = recordedCount == 0
        ? 'no recorded days'
        : '$recordedCount recorded days, average ${SleepCalculator.formatDuration((recordedValues.reduce((a, b) => a + b) / recordedCount).round())}';
    final targetText = targetMinutes == null
        ? 'no target configured'
        : 'target ${SleepCalculator.formatDuration(targetMinutes!)}';

    return Semantics(
      label: 'Sleep duration chart: $avgText, $targetText',
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _SleepChartPainter(
            entries: dailySeries.entries.toList(),
            targetMinutes: targetMinutes,
            barColor: theme.colorScheme.primary,
            goalReachedColor: theme.colorScheme.tertiary,
            targetLineColor: theme.colorScheme.secondary,
            gridColor: theme.colorScheme.outlineVariant,
            labelStyle: theme.textTheme.labelSmall!,
          ),
        ),
      ),
    );
  }
}

class _SleepChartPainter extends CustomPainter {
  const _SleepChartPainter({
    required this.entries,
    required this.targetMinutes,
    required this.barColor,
    required this.goalReachedColor,
    required this.targetLineColor,
    required this.gridColor,
    required this.labelStyle,
  });

  final List<MapEntry<String, int?>> entries;
  final int? targetMinutes;
  final Color barColor;
  final Color goalReachedColor;
  final Color targetLineColor;
  final Color gridColor;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    if (entries.isEmpty) return;

    const leftPad = 34.0;
    const rightPad = 8.0;
    const topPad = 12.0;
    const bottomPad = 24.0;
    final plotW = math.max(1.0, size.width - leftPad - rightPad);
    final plotH = math.max(1.0, size.height - topPad - bottomPad);

    var maxMin = targetMinutes ?? 480;
    for (final e in entries) {
      if (e.value != null && e.value! > maxMin) {
        maxMin = e.value!;
      }
    }
    final maxHours = math.max(8, ((maxMin + 59) ~/ 60));
    final yMaxMin = maxHours * 60;

    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.45)
      ..strokeWidth = 1;

    // Draw horizontal gridlines at 0h, mid, and maxHours.
    for (final frac in [0.0, 0.5, 1.0]) {
      final y = topPad + plotH * (1.0 - frac);
      canvas.drawLine(Offset(leftPad, y), Offset(leftPad + plotW, y), gridPaint);
      final labelHours = (maxHours * frac).round();
      final tp = TextPainter(
        text: TextSpan(text: '${labelHours}h', style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    // Draw target reference line when configured.
    if (targetMinutes != null && targetMinutes! > 0) {
      final targetY = topPad + plotH * (1.0 - (targetMinutes! / yMaxMin));
      final targetPaint = Paint()
        ..color = targetLineColor
        ..strokeWidth = 1.6;
      const dashW = 5.0;
      const gapW = 4.0;
      var x = leftPad;
      while (x < leftPad + plotW) {
        final endX = math.min(x + dashW, leftPad + plotW);
        canvas.drawLine(Offset(x, targetY), Offset(endX, targetY), targetPaint);
        x += dashW + gapW;
      }
    }

    final count = entries.length;
    final slotW = plotW / count;
    final barW = math.max(3.0, math.min(22.0, slotW * 0.58));
    final labelStep = count <= 7 ? 1 : (count <= 14 ? 2 : 5);

    for (var i = 0; i < count; i++) {
      final entry = entries[i];
      final cx = leftPad + slotW * i + slotW / 2;
      final value = entry.value;

      if (value != null && value > 0) {
        final barH = math.max(2.0, plotH * (value / yMaxMin));
        final reached = targetMinutes != null && value >= targetMinutes!;
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            cx - barW / 2,
            topPad + plotH - barH,
            barW,
            barH,
          ),
          const Radius.circular(AppDimensions.space4),
        );
        final paint = Paint()..color = reached ? goalReachedColor : barColor;
        canvas.drawRRect(rect, paint);
      }

      if (i % labelStep == 0 || i == count - 1) {
        final dayLabel = entry.key.length >= 10
            ? entry.key.substring(8, 10)
            : entry.key;
        final tp = TextPainter(
          text: TextSpan(text: dayLabel, style: labelStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(cx - tp.width / 2, topPad + plotH + 6),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SleepChartPainter oldDelegate) {
    return oldDelegate.entries != entries ||
        oldDelegate.targetMinutes != targetMinutes ||
        oldDelegate.barColor != barColor ||
        oldDelegate.goalReachedColor != goalReachedColor;
  }
}

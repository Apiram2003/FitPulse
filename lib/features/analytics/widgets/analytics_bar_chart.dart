import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/constants/app_dimensions.dart';

/// Reusable, accessible bar chart for M08.1 Analytics with labelled Y-axis
/// units, missing-data gaps (`null`), and optional target reference line.
class AnalyticsBarChart extends StatelessWidget {
  const AnalyticsBarChart({
    super.key,
    required this.title,
    required this.unit,
    required this.series,
    this.targetValue,
    this.height = 150,
  });

  final String title;
  final String unit;
  final Map<String, double?> series;
  final double? targetValue;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nonNull = series.values.whereType<double>().toList();
    final summary = nonNull.isEmpty
        ? '$title ($unit): no recorded data'
        : '$title ($unit): ${nonNull.length} recorded days, latest ${nonNull.last.toStringAsFixed(1)} $unit';

    return Semantics(
      label: summary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$title ($unit)',
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: AppDimensions.space4),
          SizedBox(
            height: height,
            width: double.infinity,
            child: CustomPaint(
              painter: _AnalyticsBarPainter(
                entries: series.entries.toList(),
                unit: unit,
                targetValue: targetValue,
                barColor: theme.colorScheme.primary,
                targetColor: theme.colorScheme.secondary,
                gridColor: theme.colorScheme.outlineVariant,
                labelStyle: theme.textTheme.labelSmall!,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalyticsBarPainter extends CustomPainter {
  const _AnalyticsBarPainter({
    required this.entries,
    required this.unit,
    required this.targetValue,
    required this.barColor,
    required this.targetColor,
    required this.gridColor,
    required this.labelStyle,
  });

  final List<MapEntry<String, double?>> entries;
  final String unit;
  final double? targetValue;
  final Color barColor;
  final Color targetColor;
  final Color gridColor;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    if (entries.isEmpty) return;

    const leftPad = 42.0;
    const rightPad = 8.0;
    const topPad = 10.0;
    const bottomPad = 22.0;
    final plotW = math.max(1.0, size.width - leftPad - rightPad);
    final plotH = math.max(1.0, size.height - topPad - bottomPad);

    var yMax = targetValue ?? 1.0;
    for (final e in entries) {
      if (e.value != null && e.value! > yMax) {
        yMax = e.value!;
      }
    }
    if (yMax <= 0) yMax = 1.0;

    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.45)
      ..strokeWidth = 1;

    for (final frac in [0.0, 0.5, 1.0]) {
      final y = topPad + plotH * (1.0 - frac);
      canvas.drawLine(Offset(leftPad, y), Offset(leftPad + plotW, y), gridPaint);
      final val = yMax * frac;
      final label = val >= 100
          ? val.round().toString()
          : val.toStringAsFixed(val == val.roundToDouble() ? 0 : 1);
      final tp = TextPainter(
        text: TextSpan(text: label, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    if (targetValue != null && targetValue! > 0) {
      final ty = topPad + plotH * (1.0 - (targetValue! / yMax).clamp(0.0, 1.0));
      final tPaint = Paint()
        ..color = targetColor
        ..strokeWidth = 1.4;
      var x = leftPad;
      while (x < leftPad + plotW) {
        canvas.drawLine(
          Offset(x, ty),
          Offset(math.min(x + 5, leftPad + plotW), ty),
          tPaint,
        );
        x += 9;
      }
    }

    final count = entries.length;
    final slotW = plotW / count;
    final barW = math.max(2.0, math.min(20.0, slotW * 0.6));
    final step = count <= 7 ? 1 : (count <= 31 ? 5 : 15);

    for (var i = 0; i < count; i++) {
      final e = entries[i];
      final cx = leftPad + slotW * i + slotW / 2;
      if (e.value != null && e.value! > 0) {
        final h = math.max(2.0, plotH * (e.value! / yMax).clamp(0.0, 1.0));
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(cx - barW / 2, topPad + plotH - h, barW, h),
          const Radius.circular(AppDimensions.space4),
        );
        canvas.drawRRect(rect, Paint()..color = barColor);
      }
      if (i % step == 0 || i == count - 1) {
        final day = e.key.length >= 10 ? e.key.substring(5, 10) : e.key;
        final tp = TextPainter(
          text: TextSpan(text: day, style: labelStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(cx - tp.width / 2, topPad + plotH + 4));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AnalyticsBarPainter oldDelegate) =>
      oldDelegate.entries != entries ||
      oldDelegate.targetValue != targetValue ||
      oldDelegate.barColor != barColor;
}

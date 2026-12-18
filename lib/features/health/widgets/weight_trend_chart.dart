import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/constants/app_dimensions.dart';
import '../models/weight_record.dart';

/// Accessible, non-interpolating line & point chart for actual weight records.
class WeightTrendChart extends StatelessWidget {
  const WeightTrendChart({
    super.key,
    required this.recordsAsc,
    this.targetWeightKg,
  });

  final List<WeightRecord> recordsAsc;
  final double? targetWeightKg;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (recordsAsc.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppDimensions.space16),
        child: Text(
          'No weight records in this period to plot.',
          style: theme.textTheme.bodyMedium!.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final weights = recordsAsc.map((r) => r.weightKg).toList();
    final minVal = weights.reduce(math.min);
    final maxVal = weights.reduce(math.max);
    final first = recordsAsc.first;
    final last = recordsAsc.last;

    return Semantics(
      label:
          'Weight progress chart with ${recordsAsc.length} recorded point(s) from ${first.weightKg.toStringAsFixed(1)} kg on ${first.recordDate} to ${last.weightKg.toStringAsFixed(1)} kg on ${last.recordDate}.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 180,
            child: CustomPaint(
              painter: _WeightChartPainter(
                recordsAsc: recordsAsc,
                targetWeightKg: targetWeightKg,
                lineColor: theme.colorScheme.primary,
                pointColor: theme.colorScheme.primary,
                gridColor: theme.colorScheme.outlineVariant,
                labelColor: theme.colorScheme.onSurfaceVariant,
                targetColor: theme.colorScheme.secondary,
              ),
            ),
          ),
          const SizedBox(height: AppDimensions.space8),
          Wrap(
            spacing: AppDimensions.space12,
            runSpacing: AppDimensions.space4,
            children: [
              Text(
                'Min: ${minVal.toStringAsFixed(1)} kg',
                style: theme.textTheme.bodySmall,
              ),
              Text(
                'Max: ${maxVal.toStringAsFixed(1)} kg',
                style: theme.textTheme.bodySmall,
              ),
              Text(
                '${first.recordDate} → ${last.recordDate}',
                style: theme.textTheme.bodySmall!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeightChartPainter extends CustomPainter {
  _WeightChartPainter({
    required this.recordsAsc,
    required this.targetWeightKg,
    required this.lineColor,
    required this.pointColor,
    required this.gridColor,
    required this.labelColor,
    required this.targetColor,
  });

  final List<WeightRecord> recordsAsc;
  final double? targetWeightKg;
  final Color lineColor;
  final Color pointColor;
  final Color gridColor;
  final Color labelColor;
  final Color targetColor;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 42.0;
    const rightPad = 12.0;
    const topPad = 12.0;
    const bottomPad = 16.0;

    final chartW = math.max(1.0, size.width - leftPad - rightPad);
    final chartH = math.max(1.0, size.height - topPad - bottomPad);

    final allVals = <double>[
      for (final r in recordsAsc) r.weightKg,
      ?targetWeightKg,
    ];
    var minY = allVals.reduce(math.min);
    var maxY = allVals.reduce(math.max);
    if ((maxY - minY).abs() < 0.5) {
      minY -= 1.0;
      maxY += 1.0;
    } else {
      final pad = (maxY - minY) * 0.12;
      minY -= pad;
      maxY += pad;
    }

    double yFor(double v) {
      final t = (v - minY) / (maxY - minY);
      return topPad + chartH * (1.0 - t);
    }

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(leftPad, topPad),
      Offset(size.width - rightPad, topPad),
      gridPaint,
    );
    canvas.drawLine(
      Offset(leftPad, topPad + chartH),
      Offset(size.width - rightPad, topPad + chartH),
      gridPaint,
    );

    _drawText(canvas, maxY.toStringAsFixed(1), Offset(0, topPad - 6));
    _drawText(canvas, minY.toStringAsFixed(1), Offset(0, topPad + chartH - 8));

    if (targetWeightKg != null) {
      final ty = yFor(targetWeightKg!);
      final targetPaint = Paint()
        ..color = targetColor
        ..strokeWidth = 1.5;
      canvas.drawLine(
        Offset(leftPad, ty),
        Offset(size.width - rightPad, ty),
        targetPaint,
      );
    }

    final startMs = recordsAsc.first.recordedAt.millisecondsSinceEpoch;
    final endMs = recordsAsc.last.recordedAt.millisecondsSinceEpoch;
    final spanMs = endMs - startMs;

    final points = <Offset>[];
    for (var i = 0; i < recordsAsc.length; i++) {
      final r = recordsAsc[i];
      final xFrac = spanMs > 0
          ? (r.recordedAt.millisecondsSinceEpoch - startMs) / spanMs
          : (recordsAsc.length == 1 ? 0.5 : i / (recordsAsc.length - 1));
      points.add(Offset(leftPad + chartW * xFrac, yFor(r.weightKg)));
    }

    if (points.length >= 2) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx, points[i].dy);
      }
      final linePaint = Paint()
        ..color = lineColor
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke;
      canvas.drawPath(path, linePaint);
    }

    final dotPaint = Paint()..color = pointColor;
    for (final p in points) {
      canvas.drawCircle(p, 4.5, dotPaint);
    }
  }

  void _drawText(Canvas canvas, String text, Offset offset) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: 11, color: labelColor),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 38);
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _WeightChartPainter old) =>
      old.recordsAsc != recordsAsc ||
      old.targetWeightKg != targetWeightKg ||
      old.lineColor != lineColor;
}

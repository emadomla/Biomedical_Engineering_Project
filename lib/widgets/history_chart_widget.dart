import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/vital_reading.dart';

enum HistoryChartMetric { bpm, spo2 }

class VitalsHistoryChart extends StatelessWidget {
  const VitalsHistoryChart({
    super.key,
    required this.readings,
    required this.metric,
    required this.normalMin,
    required this.normalMax,
    required this.emptyLabel,
  });

  final List<VitalReading> readings;
  final HistoryChartMetric metric;
  final double normalMin;
  final double normalMax;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    // Expect chronological order for left-to-right plotting
    final points = readings.reversed.where((r) {
      return metric == HistoryChartMetric.bpm ? r.bpm != null : r.spo2 != null;
    }).toList();

    final color = metric == HistoryChartMetric.bpm
        ? const Color(0xFFFF5252)
        : const Color(0xFF26C6DA);

    return Container(
      height: 195,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 14, 14, 10),
      decoration: BoxDecoration(
        color: const Color(0xFF111B2B),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF23344E)),
      ),
      child: points.length < 2
          ? Center(
              child: Text(
                emptyLabel,
                style: const TextStyle(color: Color(0xFF7D93B2), fontSize: 13),
              ),
            )
          : CustomPaint(
              painter: _HistoryChartPainter(
                points: points,
                metric: metric,
                lineColor: color,
                normalMin: normalMin,
                normalMax: normalMax,
              ),
            ),
    );
  }
}

class _HistoryChartPainter extends CustomPainter {
  _HistoryChartPainter({
    required this.points,
    required this.metric,
    required this.lineColor,
    required this.normalMin,
    required this.normalMax,
  });

  final List<VitalReading> points;
  final HistoryChartMetric metric;
  final Color lineColor;
  final double normalMin;
  final double normalMax;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 34.0;
    const bottomPad = 18.0;
    final chartRect = Rect.fromLTWH(
      leftPad,
      6,
      size.width - leftPad - 4,
      size.height - bottomPad - 6,
    );

    final double minY = metric == HistoryChartMetric.bpm ? 40 : 80;
    final double maxY = metric == HistoryChartMetric.bpm ? 160 : 100;

    double toY(double v) {
      final norm = ((v - minY) / (maxY - minY)).clamp(0.0, 1.0);
      return chartRect.bottom - norm * chartRect.height;
    }

    // Normal target band
    final bandTop = toY(normalMax);
    final bandBottom = toY(normalMin);
    canvas.drawRect(
      Rect.fromLTRB(chartRect.left, bandTop, chartRect.right, bandBottom),
      Paint()..color = const Color(0xFF00E676).withOpacity(0.08),
    );

    // Horizontal grid & Y labels
    final gridPaint = Paint()
      ..color = const Color(0xFF1F3047)
      ..strokeWidth = 1;
    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    const steps = 4;
    for (int i = 0; i <= steps; i++) {
      final val = minY + (maxY - minY) * (i / steps);
      final y = toY(val);
      canvas.drawLine(
        Offset(chartRect.left, y),
        Offset(chartRect.right, y),
        gridPaint,
      );
      textPainter.text = TextSpan(
        text: val.round().toString(),
        style: const TextStyle(color: Color(0xFF7D93B2), fontSize: 10),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(2, y - textPainter.height / 2));
    }

    final linePath = Path();
    final fillPath = Path();
    final offsets = <Offset>[];

    for (int i = 0; i < points.length; i++) {
      final r = points[i];
      final val = metric == HistoryChartMetric.bpm
          ? r.bpm!.toDouble()
          : r.spo2!;
      final x = chartRect.left +
          (i / math.max(1, points.length - 1)) * chartRect.width;
      final y = toY(val);
      offsets.add(Offset(x, y));

      if (i == 0) {
        linePath.moveTo(x, y);
        fillPath.moveTo(x, chartRect.bottom);
        fillPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath.lineTo(offsets.last.dx, chartRect.bottom);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withOpacity(0.32),
          lineColor.withOpacity(0.02),
        ],
      ).createShader(chartRect);
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, strokePaint);

    // Draw dots (highlight alerts)
    for (int i = 0; i < points.length; i++) {
      final sev = points[i].alertSeverity;
      final dotColor = sev == AlertSeverity.critical
          ? const Color(0xFFFF5252)
          : sev == AlertSeverity.warning
              ? const Color(0xFFFFB74D)
              : lineColor;
      if (points.length <= 40 || sev != AlertSeverity.normal) {
        canvas.drawCircle(offsets[i], 3.2, Paint()..color = dotColor);
      }
    }

    // Start & end time labels
    String fmtTime(DateTime dt) =>
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

    textPainter.text = TextSpan(
      text: fmtTime(points.first.timestamp),
      style: const TextStyle(color: Color(0xFF7D93B2), fontSize: 10),
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(chartRect.left, chartRect.bottom + 4));

    textPainter.text = TextSpan(
      text: fmtTime(points.last.timestamp),
      style: const TextStyle(color: Color(0xFF7D93B2), fontSize: 10),
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(chartRect.right - textPainter.width, chartRect.bottom + 4),
    );
  }

  @override
  bool shouldRepaint(covariant _HistoryChartPainter oldDelegate) => true;
}

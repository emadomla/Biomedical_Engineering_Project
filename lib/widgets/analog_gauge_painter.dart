import 'dart:math' as math;
import 'package:flutter/material.dart';

class GaugeZone {
  const GaugeZone({
    required this.start,
    required this.end,
    required this.color,
  });

  final double start;
  final double end;
  final Color color;
}

class AnalogVitalGauge extends StatelessWidget {
  const AnalogVitalGauge({
    super.key,
    required this.title,
    required this.unit,
    required this.value,
    required this.min,
    required this.max,
    required this.zones,
    required this.accentColor,
    this.decimals = 0,
    this.subtitle,
  });

  final String title;
  final String unit;
  final double? value;
  final double min;
  final double max;
  final List<GaugeZone> zones;
  final Color accentColor;
  final int decimals;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final displayText =
        value != null ? value!.toStringAsFixed(decimals) : '--';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF111B2B),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: accentColor.withOpacity(0.28),
          width: 1.2,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFFB7C7DF),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: TextStyle(
                color: accentColor.withOpacity(0.85),
                fontSize: 10.5,
              ),
            ),
          ],
          const SizedBox(height: 8),
          SizedBox(
            height: 150,
            width: 150,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(
                begin: min,
                end: (value ?? min).clamp(min, max),
              ),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              builder: (context, animatedValue, _) {
                return CustomPaint(
                  painter: _AnalogGaugePainter(
                    value: value == null ? null : animatedValue,
                    min: min,
                    max: max,
                    zones: zones,
                    accentColor: accentColor,
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 46),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            displayText,
                            style: TextStyle(
                              color: value == null
                                  ? const Color(0xFF6B7D99)
                                  : Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          Text(
                            unit,
                            style: const TextStyle(
                              color: Color(0xFF8FA4C4),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalogGaugePainter extends CustomPainter {
  _AnalogGaugePainter({
    required this.value,
    required this.min,
    required this.max,
    required this.zones,
    required this.accentColor,
  });

  final double? value;
  final double min;
  final double max;
  final List<GaugeZone> zones;
  final Color accentColor;

  static const double _startAngle = 135 * math.pi / 180;
  static const double _sweepAngle = 270 * math.pi / 180;

  double _valueToAngle(double v) {
    final ratio = ((v - min) / (max - min)).clamp(0.0, 1.0);
    return _startAngle + ratio * _sweepAngle;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 12;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Base track
    final trackPaint = Paint()
      ..color = const Color(0xFF1D2C44)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, _startAngle, _sweepAngle, false, trackPaint);

    // Zone arcs
    for (final zone in zones) {
      final a1 = _valueToAngle(zone.start);
      final a2 = _valueToAngle(zone.end);
      final sweep = a2 - a1;
      if (sweep <= 0) continue;

      final zonePaint = Paint()
        ..color = zone.color.withOpacity(0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, a1, sweep, false, zonePaint);
    }

    // Tick marks
    const tickCount = 24;
    for (int i = 0; i <= tickCount; i++) {
      final isMajor = i % 4 == 0;
      final angle = _startAngle + (i / tickCount) * _sweepAngle;
      final outerR = radius - 8;
      final innerR = outerR - (isMajor ? 9 : 5);
      final p1 = Offset(
        center.dx + outerR * math.cos(angle),
        center.dy + outerR * math.sin(angle),
      );
      final p2 = Offset(
        center.dx + innerR * math.cos(angle),
        center.dy + innerR * math.sin(angle),
      );
      final tickPaint = Paint()
        ..color = isMajor
            ? const Color(0xFF9EB4D4)
            : const Color(0xFF475B7A)
        ..strokeWidth = isMajor ? 1.8 : 1.0;
      canvas.drawLine(p1, p2, tickPaint);
    }

    // Needle
    if (value != null) {
      final needleAngle = _valueToAngle(value!);
      final needleTip = Offset(
        center.dx + (radius - 16) * math.cos(needleAngle),
        center.dy + (radius - 16) * math.sin(needleAngle),
      );
      final needleTail = Offset(
        center.dx - 12 * math.cos(needleAngle),
        center.dy - 12 * math.sin(needleAngle),
      );

      final glowPaint = Paint()
        ..color = accentColor.withOpacity(0.35)
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(needleTail, needleTip, glowPaint);

      final needlePaint = Paint()
        ..color = Colors.white
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(needleTail, needleTip, needlePaint);

      canvas.drawCircle(center, 6.5, Paint()..color = accentColor);
      canvas.drawCircle(center, 3.0, Paint()..color = Colors.white);
    } else {
      canvas.drawCircle(
        center,
        5.0,
        Paint()..color = const Color(0xFF3E506E),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AnalogGaugePainter oldDelegate) {
    return oldDelegate.value != value || oldDelegate.accentColor != accentColor;
  }
}

import 'package:flutter/material.dart';

class EcgWaveformWidget extends StatelessWidget {
  const EcgWaveformWidget({
    super.key,
    required this.samples,
    required this.leadsOff,
    required this.leadsOffLabel,
    required this.noDataLabel,
  });

  final List<int> samples;
  final bool leadsOff;
  final String leadsOffLabel;
  final String noDataLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 170,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF08121A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: leadsOff
              ? const Color(0xFFEF5350).withOpacity(0.55)
              : const Color(0xFF00E676).withOpacity(0.35),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _EcgScopePainter(
                  samples: samples,
                  leadsOff: leadsOff,
                ),
              ),
            ),
            if (leadsOff)
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xCC2B1218),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEF5350)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: Color(0xFFFF8A80),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        leadsOffLabel,
                        style: const TextStyle(
                          color: Color(0xFFFFCDD2),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (samples.isEmpty)
              Center(
                child: Text(
                  noDataLabel,
                  style: const TextStyle(
                    color: Color(0xFF6B859E),
                    fontSize: 12.5,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _EcgScopePainter extends CustomPainter {
  _EcgScopePainter({
    required this.samples,
    required this.leadsOff,
  });

  final List<int> samples;
  final bool leadsOff;

  @override
  void paint(Canvas canvas, Size size) {
    // Medical oscilloscope grid
    final minorGrid = Paint()
      ..color = const Color(0xFF0E2533)
      ..strokeWidth = 0.7;
    final majorGrid = Paint()
      ..color = const Color(0xFF15384B)
      ..strokeWidth = 1.1;

    const minorStep = 14.0;
    for (double x = 0; x < size.width; x += minorStep) {
      final isMajor = ((x / minorStep).round() % 5) == 0;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        isMajor ? majorGrid : minorGrid,
      );
    }
    for (double y = 0; y < size.height; y += minorStep) {
      final isMajor = ((y / minorStep).round() % 5) == 0;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        isMajor ? majorGrid : minorGrid,
      );
    }

    if (leadsOff || samples.length < 2) return;

    // Normalize 12-bit ADC (0..4095) dynamically around observed min/max
    // with minimum span so flat lines don't blow up noise.
    int minVal = samples.first;
    int maxVal = samples.first;
    for (final v in samples) {
      if (v < minVal) minVal = v;
      if (v > maxVal) maxVal = v;
    }
    final span = (maxVal - minVal).clamp(350, 4095);
    final mid = (minVal + maxVal) / 2.0;

    final path = Path();
    for (int i = 0; i < samples.length; i++) {
      final x = (i / (samples.length - 1)) * size.width;
      final normalized = ((samples[i] - mid) / span).clamp(-0.55, 0.55);
      final y = size.height * 0.5 - normalized * (size.height * 0.78);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final glowPaint = Paint()
      ..color = const Color(0xFF00E676).withOpacity(0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, glowPaint);

    final tracePaint = Paint()
      ..color = const Color(0xFF00E676)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, tracePaint);
  }

  @override
  bool shouldRepaint(covariant _EcgScopePainter oldDelegate) {
    return true;
  }
}

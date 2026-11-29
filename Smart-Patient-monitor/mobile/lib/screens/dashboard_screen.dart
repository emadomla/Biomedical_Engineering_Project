import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../services/vitals_service.dart';

class DashboardScreen extends StatelessWidget {
  final VitalsService vitalsService;

  const DashboardScreen({
    super.key,
    required this.vitalsService,
  });

  static const Color _bgColor = Color(0xFF0D1117);
  static const Color _cardColor = Color(0xFF161B22);
  static const Color _borderColor = Color(0xFF30363D);
  static const Color _ecgTraceColor = Color(0xFF00E5A3);
  static const Color _heartColor = Color(0xFFFF5A79);
  static const Color _spo2Color = Color(0xFF38BDF8);

  Color _statusColor(DeviceStatus status) {
    switch (status) {
      case DeviceStatus.online:
        return const Color(0xFF2EA043);
      case DeviceStatus.standby:
        return const Color(0xFFD29922);
      case DeviceStatus.disconnected:
        return const Color(0xFFF85149);
    }
  }

  Future<void> _showSettingsDialog(BuildContext context) async {
    final ipController = TextEditingController(text: vitalsService.serverIp);
    final keyController = TextEditingController(text: vitalsService.apiKey);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: _borderColor),
          ),
          title: const Text(
            'Backend Connection Settings',
            style: TextStyle(color: Colors.white, fontSize: 18),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ipController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Server IP',
                  hintText: '192.168.1.100',
                  labelStyle: TextStyle(color: Colors.white70),
                  hintStyle: TextStyle(color: Colors.white38),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: _borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: _ecgTraceColor),
                  ),
                ),
                keyboardType: TextInputType.url,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: keyController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'X-API-Key',
                  labelStyle: TextStyle(color: Colors.white70),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: _borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: _ecgTraceColor),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.white60),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _ecgTraceColor,
                foregroundColor: _bgColor,
              ),
              onPressed: () {
                vitalsService.updateConfig(
                  serverIp: ipController.text,
                  apiKey: keyController.text,
                );
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    ipController.dispose();
    keyController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: vitalsService,
      builder: (context, _) {
        final status = vitalsService.status;
        final statusColor = _statusColor(status);
        final hrValue = vitalsService.heartRateBpm;
        final spo2Value = vitalsService.spo2Percent;

        final hrDisplay = hrValue == 0 ? '--' : '$hrValue';
        final spo2Display = (spo2Value == null || spo2Value == 0)
            ? '--'
            : spo2Value.toStringAsFixed(1);

        return Scaffold(
          backgroundColor: _bgColor,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(context, statusColor),
                  if (vitalsService.lastError != null &&
                      status == DeviceStatus.disconnected) ...[
                    const SizedBox(height: 10),
                    _buildErrorBanner(vitalsService.lastError!),
                  ],
                  const SizedBox(height: 16),
                  Expanded(
                    flex: 5,
                    child: _buildEcgCard(),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    flex: 3,
                    child: Row(
                      children: [
                        Expanded(
                          child: _VitalSignCard(
                            title: 'Heart Rate',
                            unit: 'BPM',
                            value: hrDisplay,
                            accentColor: _heartColor,
                            icon: Icons.favorite_rounded,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _VitalSignCard(
                            title: 'SpO2',
                            unit: '%',
                            value: spo2Display,
                            accentColor: _spo2Color,
                            icon: Icons.water_drop_rounded,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, Color statusColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.monitor_heart_rounded,
            color: _ecgTraceColor,
            size: 26,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vitalsService.deviceId,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${vitalsService.serverIp}:${vitalsService.port}',
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: statusColor.withValues(alpha: 0.65)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  vitalsService.statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            onPressed: () => _showSettingsDialog(context),
            tooltip: 'Connection Settings',
            icon: const Icon(Icons.settings_rounded, color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF85149).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFF85149).withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.wifi_off_rounded, color: Color(0xFFF85149), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Color(0xFFFFA198), fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEcgCard() {
    final samples = vitalsService.ecgSamples;
    final spots = <FlSpot>[
      for (int i = 0; i < samples.length; i++) FlSpot(i.toDouble(), samples[i]),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'LIVE ECG WAVEFORM',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                ),
              ),
              Text(
                '${samples.length} / ${VitalsService.maxEcgSamples} pts',
                style: const TextStyle(
                  color: Colors.white38,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          if (vitalsService.leadsOff) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFDA3633),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Electrodes Disconnected (Lead-Off)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Expanded(
            child: spots.isEmpty
                ? const Center(
                    child: Text(
                      'Waiting for ECG signal...',
                      style: TextStyle(color: Colors.white38, fontSize: 14),
                    ),
                  )
                : LineChart(
                    LineChartData(
                      minX: 0,
                      maxX: (VitalsService.maxEcgSamples - 1).toDouble(),
                      minY: 0,
                      maxY: 4095,
                      clipData: const FlClipData.all(),
                      lineTouchData: const LineTouchData(enabled: false),
                      titlesData: const FlTitlesData(show: false),
                      borderData: FlBorderData(
                        show: true,
                        border: Border.all(
                          color: _borderColor.withValues(alpha: 0.7),
                        ),
                      ),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: true,
                        horizontalInterval: 1024,
                        verticalInterval: 50,
                        getDrawingHorizontalLine: (_) => FlLine(
                          color: Colors.white.withValues(alpha: 0.06),
                          strokeWidth: 1,
                        ),
                        getDrawingVerticalLine: (_) => FlLine(
                          color: Colors.white.withValues(alpha: 0.06),
                          strokeWidth: 1,
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: spots,
                          isCurved: true,
                          curveSmoothness: 0.2,
                          color: _ecgTraceColor,
                          barWidth: 2.2,
                          isStrokeCapRound: true,
                          dotData: const FlDotData(show: false),
                          belowBarData: BarAreaData(
                            show: true,
                            color: _ecgTraceColor.withValues(alpha: 0.08),
                          ),
                        ),
                      ],
                    ),
                    duration: Duration.zero,
                  ),
          ),
        ],
      ),
    );
  }
}

class _VitalSignCard extends StatelessWidget {
  final String title;
  final String unit;
  final String value;
  final Color accentColor;
  final IconData icon;

  const _VitalSignCard({
    required this.title,
    required this.unit,
    required this.value,
    required this.accentColor,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DashboardScreen._cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DashboardScreen._borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: value == '--' ? Colors.white38 : Colors.white,
                  fontSize: 40,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                unit,
                style: TextStyle(
                  color: accentColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

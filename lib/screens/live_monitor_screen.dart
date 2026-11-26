import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../models/vital_reading.dart';
import '../models/vital_thresholds.dart';
import '../services/vital_monitor_controller.dart';
import '../widgets/analog_gauge_painter.dart';
import '../widgets/ecg_waveform_widget.dart';
import 'thresholds_dialog.dart';

enum MonitorDisplayMode { both, digital, analog }

class LiveMonitorScreen extends StatefulWidget {
  const LiveMonitorScreen({super.key, required this.controller});

  final VitalMonitorController controller;

  @override
  State<LiveMonitorScreen> createState() => _LiveMonitorScreenState();
}

class _LiveMonitorScreenState extends State<LiveMonitorScreen> {
  MonitorDisplayMode _displayMode = MonitorDisplayMode.both;

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final s = AppStrings(ctrl.isArabic);
    final reading = ctrl.latestReading;
    final alerts = ctrl.activeAlerts;
    final t = ctrl.thresholds;

    final int? bpm = reading?.bpm;
    final double? spo2 = reading?.spo2;
    final bool fingerPresent = reading?.fingerPresent ?? false;
    final bool ecgLeadsOff = reading?.ecgLeadsOff ?? true;

    return RefreshIndicator(
      onRefresh: ctrl.refreshNetworkIps,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _buildLinkStatusBanner(ctrl, s),
          if (alerts.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildAlertsBanner(alerts, s),
          ],
          const SizedBox(height: 12),
          _buildSensorPillsRow(s, fingerPresent, ecgLeadsOff),
          const SizedBox(height: 14),
          _buildDisplayModeSwitcher(s),
          const SizedBox(height: 14),
          if (_displayMode == MonitorDisplayMode.digital ||
              _displayMode == MonitorDisplayMode.both) ...[
            _buildDigitalCards(s, reading, bpm, spo2, t),
            const SizedBox(height: 14),
          ],
          if (_displayMode == MonitorDisplayMode.analog ||
              _displayMode == MonitorDisplayMode.both) ...[
            _buildAnalogDials(s, bpm, spo2, reading?.isSpo2Estimated ?? false, t),
            const SizedBox(height: 14),
          ],
          _buildEcgSection(s, ctrl.ecgWaveform, ecgLeadsOff),
          const SizedBox(height: 14),
          _buildQuickActionsRow(context, ctrl, s),
        ],
      ),
    );
  }

  Widget _buildLinkStatusBanner(VitalMonitorController ctrl, AppStrings s) {
    Color badgeColor;
    String statusText;
    IconData icon;

    switch (ctrl.linkState) {
      case EspLinkState.streaming:
        badgeColor = const Color(0xFF00E676);
        icon = ctrl.sourceMode == ConnectionSourceMode.simulator
            ? Icons.science_rounded
            : Icons.wifi_tethering_rounded;
        statusText = ctrl.sourceMode == ConnectionSourceMode.simulator
            ? s.t('وضع المحاكاة التجريبية (Live)', 'Live Simulator Active')
            : s.t(
                'متصل ويستقبل البيانات (${ctrl.packetsReceived})',
                'ESP32 Streaming (${ctrl.packetsReceived} pkts)',
              );
        break;
      case EspLinkState.waitingForEsp:
        badgeColor = const Color(0xFF29B6F6);
        icon = Icons.wifi_find_rounded;
        statusText = s.t(
          'في انتظار اتصال ESP32 على ${ctrl.primaryServerUrl}',
          'Listening on ${ctrl.primaryServerUrl}',
        );
        break;
      case EspLinkState.idleOrSleeping:
        badgeColor = const Color(0xFFFFB74D);
        icon = Icons.bedtime_outlined;
        statusText = s.t(
          'الـ ESP32 في وضع التوقف أو السكون (Sleep)',
          'ESP32 Wi-Fi Idle / Deep Sleep',
        );
        break;
      case EspLinkState.error:
        badgeColor = const Color(0xFFFF5252);
        icon = Icons.error_outline_rounded;
        statusText = ctrl.errorMessage ?? s.t('خطأ في الاتصال', 'Link Error');
        break;
      case EspLinkState.stopped:
        badgeColor = const Color(0xFF78909C);
        icon = Icons.wifi_off_rounded;
        statusText = s.t('الاستقبال متوقف', 'Receiver Stopped');
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: badgeColor.withOpacity(0.11),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: badgeColor.withOpacity(0.45)),
      ),
      child: Row(
        children: [
          Icon(icon, color: badgeColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              statusText,
              style: TextStyle(
                color: badgeColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlertsBanner(List<VitalAlert> alerts, AppStrings s) {
    final isCritical =
        alerts.any((a) => a.severity == AlertSeverity.critical);
    final bg =
        isCritical ? const Color(0xFF3A1118) : const Color(0xFF38270D);
    final border =
        isCritical ? const Color(0xFFFF5252) : const Color(0xFFFFB74D);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isCritical
                    ? Icons.emergency_rounded
                    : Icons.warning_amber_rounded,
                color: border,
                size: 22,
              ),
              const SizedBox(width: 8),
              Text(
                s.t('تنبيه طبي فوري', 'Medical Alert'),
                style: TextStyle(
                  color: border,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final alert in alerts)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '• ${s.isAr ? alert.titleAr : alert.titleEn}: ${s.isAr ? alert.detailAr : alert.detailEn}',
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSensorPillsRow(
    AppStrings s,
    bool fingerPresent,
    bool ecgLeadsOff,
  ) {
    return Row(
      children: [
        Expanded(
          child: _StatusChip(
            icon: Icons.fingerprint_rounded,
            label: fingerPresent ? s.fingerDetected : s.fingerMissing,
            active: fingerPresent,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatusChip(
            icon: Icons.monitor_heart_outlined,
            label: ecgLeadsOff ? s.ecgLeadsOff : s.ecgConnected,
            active: !ecgLeadsOff,
          ),
        ),
      ],
    );
  }

  Widget _buildDisplayModeSwitcher(AppStrings s) {
    return SegmentedButton<MonitorDisplayMode>(
      selected: <MonitorDisplayMode>{_displayMode},
      onSelectionChanged: (set) {
        setState(() => _displayMode = set.first);
      },
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF00BFA5).withOpacity(0.22);
          }
          return const Color(0xFF111B2B);
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF64FFDA);
          }
          return const Color(0xFF9FB3CE);
        }),
      ),
      segments: [
        ButtonSegment(
          value: MonitorDisplayMode.both,
          icon: const Icon(Icons.dashboard_rounded, size: 17),
          label: Text(s.modeBoth, style: const TextStyle(fontSize: 12)),
        ),
        ButtonSegment(
          value: MonitorDisplayMode.digital,
          icon: const Icon(Icons.pin_outlined, size: 17),
          label: Text(s.modeDigital, style: const TextStyle(fontSize: 12)),
        ),
        ButtonSegment(
          value: MonitorDisplayMode.analog,
          icon: const Icon(Icons.speed_rounded, size: 17),
          label: Text(s.modeAnalog, style: const TextStyle(fontSize: 12)),
        ),
      ],
    );
  }

  Widget _buildDigitalCards(
    AppStrings s,
    VitalReading? reading,
    int? bpm,
    double? spo2,
    VitalThresholds t,
  ) {
    final bool bpmOut = bpm != null && (bpm < t.bpmMin || bpm > t.bpmMax);
    final bool spo2Out = spo2 != null && spo2 < t.spo2Min;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _DigitalVitalCard(
                title: s.heartRate,
                value: bpm != null ? '$bpm' : '--',
                unit: 'BPM',
                subtitle: '${s.t("الطبيعي", "Normal")}: ${t.bpmMin}–${t.bpmMax}',
                icon: Icons.favorite_rounded,
                accentColor:
                    bpmOut ? const Color(0xFFFF5252) : const Color(0xFFFF6B81),
                isAlert: bpmOut,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _DigitalVitalCard(
                title: s.spo2,
                value: spo2 != null ? spo2.toStringAsFixed(1) : '--',
                unit: '%',
                subtitle: spo2 == null
                    ? '${s.t("الطبيعي", "Normal")}: ≥${t.spo2Min}%'
                    : (reading?.isSpo2Estimated ?? false)
                        ? s.estimatedBadge
                        : s.directBadge,
                icon: Icons.water_drop_rounded,
                accentColor: spo2Out
                    ? const Color(0xFFFFB74D)
                    : const Color(0xFF26C6DA),
                isAlert: spo2Out,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: const Color(0xFF0E1726),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF1F3047)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'MAX30102 IR: ${reading?.ir ?? 0}',
                style: const TextStyle(
                  color: Color(0xFF8FA4C4),
                  fontSize: 12,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                'RED: ${reading?.red ?? 0}',
                style: const TextStyle(
                  color: Color(0xFF8FA4C4),
                  fontSize: 12,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAnalogDials(
    AppStrings s,
    int? bpm,
    double? spo2,
    bool isSpo2Estimated,
    VitalThresholds t,
  ) {
    return Row(
      children: [
        Expanded(
          child: AnalogVitalGauge(
            title: s.heartRate,
            unit: 'BPM',
            value: bpm?.toDouble(),
            min: 30,
            max: 180,
            accentColor: const Color(0xFFFF5252),
            zones: [
              GaugeZone(
                start: 30,
                end: t.bpmCriticalMin.toDouble(),
                color: const Color(0xFFFF5252),
              ),
              GaugeZone(
                start: t.bpmCriticalMin.toDouble(),
                end: t.bpmMin.toDouble(),
                color: const Color(0xFFFFB74D),
              ),
              GaugeZone(
                start: t.bpmMin.toDouble(),
                end: t.bpmMax.toDouble(),
                color: const Color(0xFF00E676),
              ),
              GaugeZone(
                start: t.bpmMax.toDouble(),
                end: t.bpmCriticalMax.toDouble(),
                color: const Color(0xFFFFB74D),
              ),
              GaugeZone(
                start: t.bpmCriticalMax.toDouble(),
                end: 180,
                color: const Color(0xFFFF5252),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: AnalogVitalGauge(
            title: s.spo2,
            unit: '% SpO2',
            subtitle: isSpo2Estimated ? s.estimatedBadge : null,
            value: spo2,
            min: 75,
            max: 100,
            decimals: 1,
            accentColor: const Color(0xFF26C6DA),
            zones: [
              GaugeZone(
                start: 75,
                end: t.spo2CriticalMin.toDouble(),
                color: const Color(0xFFFF5252),
              ),
              GaugeZone(
                start: t.spo2CriticalMin.toDouble(),
                end: t.spo2Min.toDouble(),
                color: const Color(0xFFFFB74D),
              ),
              GaugeZone(
                start: t.spo2Min.toDouble(),
                end: 100,
                color: const Color(0xFF00E676),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEcgSection(
    AppStrings s,
    List<int> samples,
    bool ecgLeadsOff,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              s.ecgTitle,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '100 Hz • 12-bit ADC',
              style: TextStyle(
                color: const Color(0xFF00E676).withOpacity(0.8),
                fontSize: 11.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        EcgWaveformWidget(
          samples: samples,
          leadsOff: ecgLeadsOff,
          leadsOffLabel: s.ecgLeadsOff,
          noDataLabel: s.t(
            'في انتظار إشارة تخطيط القلب من GPIO34...',
            'Waiting for ECG signal on GPIO34...',
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionsRow(
    BuildContext context,
    VitalMonitorController ctrl,
    AppStrings s,
  ) {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: ctrl.latestReading == null
                ? null
                : () async {
                    final ok = await ctrl.saveSnapshotNow();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ok
                              ? s.snapshotSaved
                              : s.t('لا توجد قراءة حالياً', 'No reading yet'),
                        ),
                      ),
                    );
                  },
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF00838F),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.bookmark_add_outlined, size: 19),
            label: Text(s.saveNow),
          ),
        ),
        const SizedBox(width: 10),
        OutlinedButton.icon(
          onPressed: () {
            showDialog<void>(
              context: context,
              builder: (_) => ThresholdsDialog(controller: ctrl),
            );
          },
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF9FB3CE),
            side: const BorderSide(color: Color(0xFF2B415F)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.tune_rounded, size: 19),
          label: Text(s.t('حدود التنبيه', 'Thresholds')),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.icon,
    required this.label,
    required this.active,
  });

  final IconData icon;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color =
        active ? const Color(0xFF00E676) : const Color(0xFF8FA4C4);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: active
            ? const Color(0xFF0A241E)
            : const Color(0xFF111B2B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active
              ? const Color(0xFF00E676).withOpacity(0.45)
              : const Color(0xFF22334D),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 17),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DigitalVitalCard extends StatelessWidget {
  const _DigitalVitalCard({
    required this.title,
    required this.value,
    required this.unit,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.isAlert,
  });

  final String title;
  final String value;
  final String unit;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final bool isAlert;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: isAlert ? accentColor.withOpacity(0.12) : const Color(0xFF111B2B),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isAlert ? accentColor : accentColor.withOpacity(0.32),
          width: isAlert ? 1.6 : 1.1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 19),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFB7C7DF),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.bold,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                unit,
                style: TextStyle(
                  color: accentColor,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(
              color: accentColor.withOpacity(0.9),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

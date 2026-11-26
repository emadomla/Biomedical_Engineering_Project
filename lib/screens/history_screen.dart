import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../models/vital_reading.dart';
import '../services/database_service.dart';
import '../services/vital_monitor_controller.dart';
import '../widgets/history_chart_widget.dart';

enum HistoryRangeFilter { oneHour, day, all }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.controller,
    required this.refreshToken,
  });

  final VitalMonitorController controller;
  final int refreshToken;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final DatabaseService _db = DatabaseService.instance;
  HistoryRangeFilter _range = HistoryRangeFilter.all;
  HistoryChartMetric _chartMetric = HistoryChartMetric.bpm;
  List<VitalReading> _readings = <VitalReading>[];
  UserVitalStats _stats = const UserVitalStats(totalCount: 0, alertCount: 0);
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant HistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _loadData();
    }
  }

  Duration? get _sinceDuration {
    switch (_range) {
      case HistoryRangeFilter.oneHour:
        return const Duration(hours: 1);
      case HistoryRangeFilter.day:
        return const Duration(hours: 24);
      case HistoryRangeFilter.all:
        return null;
    }
  }

  Future<void> _loadData() async {
    final user = widget.controller.currentUser;
    if (user == null) return;
    setState(() => _loading = true);
    final list = await _db.getReadingsForUser(
      user.username,
      limit: 200,
      since: _sinceDuration,
    );
    final stats = await _db.getStatsForUser(user.username);
    if (!mounted) return;
    setState(() {
      _readings = list;
      _stats = stats;
      _loading = false;
    });
  }

  Future<void> _confirmClearAll(AppStrings s) async {
    final user = widget.controller.currentUser;
    if (user == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF132033),
        title: Text(
          s.t('مسح سجل القراءات؟', 'Clear History?'),
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          s.t(
            'سيتم حذف جميع القراءات المحفوظة للحساب (${user.username}).',
            'This will delete all saved readings for ${user.username}.',
          ),
          style: const TextStyle(color: Color(0xFFB7C7DF)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.t('إلغاء', 'Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFF5252),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.t('مسح الكل', 'Delete All')),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _db.clearHistoryForUser(user.username);
      await _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final s = AppStrings(ctrl.isArabic);
    final username = ctrl.currentUser?.username ?? '';
    final t = ctrl.thresholds;

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.t('سجل المستخدم: $username', 'History: $username'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      s.t(
                        'يتم الحفظ تلقائياً كل ${t.autoSaveSeconds} ثوانٍ أثناء القياس',
                        'Auto-saves every ${t.autoSaveSeconds}s while streaming',
                      ),
                      style: const TextStyle(
                        color: Color(0xFF8FA4C4),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _loadData,
                icon: const Icon(Icons.refresh_rounded),
                tooltip: s.t('تحديث', 'Refresh'),
              ),
              if (_readings.isNotEmpty)
                IconButton(
                  onPressed: () => _confirmClearAll(s),
                  icon: const Icon(
                    Icons.delete_sweep_outlined,
                    color: Color(0xFFFF8A80),
                  ),
                  tooltip: s.t('مسح السجل', 'Clear'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _buildStatsRow(s),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SegmentedButton<HistoryChartMetric>(
                  selected: <HistoryChartMetric>{_chartMetric},
                  onSelectionChanged: (set) {
                    setState(() => _chartMetric = set.first);
                  },
                  segments: [
                    ButtonSegment(
                      value: HistoryChartMetric.bpm,
                      label: Text(s.t('رسم النبض BPM', 'BPM Chart')),
                    ),
                    ButtonSegment(
                      value: HistoryChartMetric.spo2,
                      label: Text(s.t('رسم الأكسجين SpO2', 'SpO2 Chart')),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          VitalsHistoryChart(
            readings: _readings,
            metric: _chartMetric,
            normalMin: _chartMetric == HistoryChartMetric.bpm
                ? t.bpmMin.toDouble()
                : t.spo2Min.toDouble(),
            normalMax: _chartMetric == HistoryChartMetric.bpm
                ? t.bpmMax.toDouble()
                : 100,
            emptyLabel: s.t(
              'يلزم قراءتان على الأقل لعرض الرسم البياني',
              'Need at least 2 saved readings for chart',
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(s.t('آخر ساعة', '1 Hour')),
                selected: _range == HistoryRangeFilter.oneHour,
                onSelected: (_) {
                  setState(() => _range = HistoryRangeFilter.oneHour);
                  _loadData();
                },
              ),
              ChoiceChip(
                label: Text(s.t('24 ساعة', '24 Hours')),
                selected: _range == HistoryRangeFilter.day,
                onSelected: (_) {
                  setState(() => _range = HistoryRangeFilter.day);
                  _loadData();
                },
              ),
              ChoiceChip(
                label: Text(s.t('الكل', 'All')),
                selected: _range == HistoryRangeFilter.all,
                onSelected: (_) {
                  setState(() => _range = HistoryRangeFilter.all);
                  _loadData();
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_readings.isEmpty)
            Container(
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(
                color: const Color(0xFF111B2B),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFF21324B)),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.history_toggle_off_rounded,
                    size: 40,
                    color: Color(0xFF6B7D99),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    s.t(
                      'لا توجد قراءات محفوظة بعد. يمكنك تجربة المحاكي أو ربط الـ ESP32.',
                      'No saved readings yet. Connect ESP32 or start the Simulator.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF8FA4C4)),
                  ),
                ],
              ),
            )
          else
            for (final item in _readings) _buildReadingTile(item, s),
        ],
      ),
    );
  }

  Widget _buildStatsRow(AppStrings s) {
    return Row(
      children: [
        Expanded(
          child: _MiniStatCard(
            label: s.t('متوسط النبض', 'Avg BPM'),
            value: _stats.avgBpm != null
                ? _stats.avgBpm!.toStringAsFixed(0)
                : '--',
            color: const Color(0xFFFF6B81),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _MiniStatCard(
            label: s.t('متوسط الأكسجين', 'Avg SpO2'),
            value: _stats.avgSpo2 != null
                ? '${_stats.avgSpo2!.toStringAsFixed(1)}%'
                : '--',
            color: const Color(0xFF26C6DA),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _MiniStatCard(
            label: s.t('التنبيهات', 'Alerts'),
            value: '${_stats.alertCount}',
            color: _stats.alertCount > 0
                ? const Color(0xFFFFB74D)
                : const Color(0xFF00E676),
          ),
        ),
      ],
    );
  }

  Widget _buildReadingTile(VitalReading item, AppStrings s) {
    final dt = item.timestamp;
    final dateStr =
        '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}:${dt.second.toString().padLeft(2, '0')}';

    Color statusColor;
    switch (item.alertSeverity) {
      case AlertSeverity.critical:
        statusColor = const Color(0xFFFF5252);
        break;
      case AlertSeverity.warning:
        statusColor = const Color(0xFFFFB74D);
        break;
      case AlertSeverity.normal:
        statusColor = const Color(0xFF00E676);
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF111B2B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: item.alertSeverity == AlertSeverity.normal
              ? const Color(0xFF22334D)
              : statusColor.withOpacity(0.65),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 44,
            decoration: BoxDecoration(
              color: statusColor,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'HR: ${item.bpm ?? '--'} BPM',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      'SpO2: ${item.spo2 != null ? '${item.spo2!.toStringAsFixed(1)}%' : '--'}',
                      style: const TextStyle(
                        color: Color(0xFF4DD0E1),
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  dateStr,
                  style: const TextStyle(
                    color: Color(0xFF7D93B2),
                    fontSize: 11.5,
                  ),
                ),
                if (item.alertSummary != null && item.alertSummary!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      item.alertSummary!,
                      style: TextStyle(color: statusColor, fontSize: 11.5),
                    ),
                  ),
              ],
            ),
          ),
          if (item.id != null)
            IconButton(
              onPressed: () async {
                await _db.deleteReading(item.id!);
                await _loadData();
              },
              icon: const Icon(
                Icons.delete_outline,
                color: Color(0xFF6B7D99),
                size: 20,
              ),
            ),
        ],
      ),
    );
  }
}

class _MiniStatCard extends StatelessWidget {
  const _MiniStatCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF111B2B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.32)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.bold,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF90A4C0),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../models/vital_thresholds.dart';
import '../services/vital_monitor_controller.dart';

class ThresholdsDialog extends StatefulWidget {
  const ThresholdsDialog({super.key, required this.controller});

  final VitalMonitorController controller;

  @override
  State<ThresholdsDialog> createState() => _ThresholdsDialogState();
}

class _ThresholdsDialogState extends State<ThresholdsDialog> {
  late VitalThresholds _draft;

  @override
  void initState() {
    super.initState();
    _draft = widget.controller.thresholds;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.controller.isArabic);
    return AlertDialog(
      backgroundColor: const Color(0xFF121D2F),
      title: Text(
        s.t('إعدادات التنبيهات والحفظ', 'Alert & Save Thresholds'),
        style: const TextStyle(color: Colors.white, fontSize: 17),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SliderTile(
              label: s.t(
                'أقل نبض طبيعي: ${_draft.bpmMin} BPM',
                'Min Normal HR: ${_draft.bpmMin} BPM',
              ),
              value: _draft.bpmMin.toDouble(),
              min: 40,
              max: 80,
              onChanged: (v) => setState(
                () => _draft = _draft.copyWith(bpmMin: v.round()),
              ),
            ),
            _SliderTile(
              label: s.t(
                'أعلى نبض طبيعي: ${_draft.bpmMax} BPM',
                'Max Normal HR: ${_draft.bpmMax} BPM',
              ),
              value: _draft.bpmMax.toDouble(),
              min: 85,
              max: 140,
              onChanged: (v) => setState(
                () => _draft = _draft.copyWith(bpmMax: v.round()),
              ),
            ),
            _SliderTile(
              label: s.t(
                'حد تنبيه الأكسجين: ${_draft.spo2Min}%',
                'Min Normal SpO2: ${_draft.spo2Min}%',
              ),
              value: _draft.spo2Min.toDouble(),
              min: 88,
              max: 98,
              onChanged: (v) => setState(
                () => _draft = _draft.copyWith(spo2Min: v.round()),
              ),
            ),
            _SliderTile(
              label: s.t(
                'الحد الحرج للأكسجين: ${_draft.spo2CriticalMin}%',
                'Critical SpO2: ${_draft.spo2CriticalMin}%',
              ),
              value: _draft.spo2CriticalMin.toDouble(),
              min: 80,
              max: 94,
              onChanged: (v) => setState(
                () => _draft = _draft.copyWith(spo2CriticalMin: v.round()),
              ),
            ),
            _SliderTile(
              label: s.t(
                'الحفظ التلقائي كل: ${_draft.autoSaveSeconds} ث',
                'Auto-save interval: ${_draft.autoSaveSeconds}s',
              ),
              value: _draft.autoSaveSeconds.toDouble(),
              min: 2,
              max: 30,
              onChanged: (v) => setState(
                () => _draft = _draft.copyWith(autoSaveSeconds: v.round()),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _draft.vibrationEnabled,
              activeColor: const Color(0xFF00BFA5),
              title: Text(
                s.t('اهتزاز عند الخطر', 'Haptic alert on abnormal'),
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
              ),
              onChanged: (v) => setState(
                () => _draft = _draft.copyWith(vibrationEnabled: v),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.t('إلغاء', 'Cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF00BFA5),
            foregroundColor: const Color(0xFF04221F),
          ),
          onPressed: () async {
            await widget.controller.updateThresholds(_draft);
            if (context.mounted) Navigator.pop(context);
          },
          child: Text(s.t('حفظ', 'Save')),
        ),
      ],
    );
  }
}

class _SliderTile extends StatelessWidget {
  const _SliderTile({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xFFD0DCEB), fontSize: 12.5),
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: (max - min).round(),
          activeColor: const Color(0xFF00BFA5),
          onChanged: onChanged,
        ),
      ],
    );
  }
}

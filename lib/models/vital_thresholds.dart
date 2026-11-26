import 'vital_reading.dart';

enum AlertType {
  criticalLowBpm,
  lowBpm,
  highBpm,
  criticalHighBpm,
  criticalLowSpo2,
  lowSpo2,
  ecgLeadsOff,
  noFinger,
}

class VitalAlert {
  const VitalAlert({
    required this.type,
    required this.severity,
    required this.titleAr,
    required this.titleEn,
    required this.detailAr,
    required this.detailEn,
  });

  final AlertType type;
  final AlertSeverity severity;
  final String titleAr;
  final String titleEn;
  final String detailAr;
  final String detailEn;
}

class VitalThresholds {
  const VitalThresholds({
    this.bpmMin = 60,
    this.bpmMax = 100,
    this.bpmCriticalMin = 45,
    this.bpmCriticalMax = 130,
    this.spo2Min = 95,
    this.spo2CriticalMin = 90,
    this.autoSaveSeconds = 5,
    this.vibrationEnabled = true,
  });

  final int bpmMin;
  final int bpmMax;
  final int bpmCriticalMin;
  final int bpmCriticalMax;
  final int spo2Min;
  final int spo2CriticalMin;
  final int autoSaveSeconds;
  final bool vibrationEnabled;

  VitalThresholds copyWith({
    int? bpmMin,
    int? bpmMax,
    int? bpmCriticalMin,
    int? bpmCriticalMax,
    int? spo2Min,
    int? spo2CriticalMin,
    int? autoSaveSeconds,
    bool? vibrationEnabled,
  }) {
    return VitalThresholds(
      bpmMin: bpmMin ?? this.bpmMin,
      bpmMax: bpmMax ?? this.bpmMax,
      bpmCriticalMin: bpmCriticalMin ?? this.bpmCriticalMin,
      bpmCriticalMax: bpmCriticalMax ?? this.bpmCriticalMax,
      spo2Min: spo2Min ?? this.spo2Min,
      spo2CriticalMin: spo2CriticalMin ?? this.spo2CriticalMin,
      autoSaveSeconds: autoSaveSeconds ?? this.autoSaveSeconds,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'bpmMin': bpmMin,
        'bpmMax': bpmMax,
        'bpmCriticalMin': bpmCriticalMin,
        'bpmCriticalMax': bpmCriticalMax,
        'spo2Min': spo2Min,
        'spo2CriticalMin': spo2CriticalMin,
        'autoSaveSeconds': autoSaveSeconds,
        'vibrationEnabled': vibrationEnabled,
      };

  factory VitalThresholds.fromJson(Map<String, dynamic> json) {
    return VitalThresholds(
      bpmMin: (json['bpmMin'] as int?) ?? 60,
      bpmMax: (json['bpmMax'] as int?) ?? 100,
      bpmCriticalMin: (json['bpmCriticalMin'] as int?) ?? 45,
      bpmCriticalMax: (json['bpmCriticalMax'] as int?) ?? 130,
      spo2Min: (json['spo2Min'] as int?) ?? 95,
      spo2CriticalMin: (json['spo2CriticalMin'] as int?) ?? 90,
      autoSaveSeconds: (json['autoSaveSeconds'] as int?) ?? 5,
      vibrationEnabled: (json['vibrationEnabled'] as bool?) ?? true,
    );
  }

  List<VitalAlert> evaluate(VitalReading reading) {
    final alerts = <VitalAlert>[];

    final bpm = reading.bpm;
    if (bpm != null && reading.fingerPresent) {
      if (bpm < bpmCriticalMin) {
        alerts.add(
          VitalAlert(
            type: AlertType.criticalLowBpm,
            severity: AlertSeverity.critical,
            titleAr: 'انخفاض حاد في النبض!',
            titleEn: 'Critical Low Heart Rate!',
            detailAr: 'النبض $bpm BPM أقل من الحد الحرج ($bpmCriticalMin)',
            detailEn: 'HR $bpm BPM is below critical limit ($bpmCriticalMin)',
          ),
        );
      } else if (bpm < bpmMin) {
        alerts.add(
          VitalAlert(
            type: AlertType.lowBpm,
            severity: AlertSeverity.warning,
            titleAr: 'نبض القلب منخفض',
            titleEn: 'Low Heart Rate',
            detailAr: 'النبض $bpm BPM أقل من الطبيعي ($bpmMin–$bpmMax)',
            detailEn: 'HR $bpm BPM is below normal ($bpmMin–$bpmMax)',
          ),
        );
      } else if (bpm > bpmCriticalMax) {
        alerts.add(
          VitalAlert(
            type: AlertType.criticalHighBpm,
            severity: AlertSeverity.critical,
            titleAr: 'ارتفاع حاد في النبض!',
            titleEn: 'Critical High Heart Rate!',
            detailAr: 'النبض $bpm BPM أعلى من الحد الحرج ($bpmCriticalMax)',
            detailEn: 'HR $bpm BPM exceeds critical limit ($bpmCriticalMax)',
          ),
        );
      } else if (bpm > bpmMax) {
        alerts.add(
          VitalAlert(
            type: AlertType.highBpm,
            severity: AlertSeverity.warning,
            titleAr: 'نبض القلب مرتفع',
            titleEn: 'High Heart Rate',
            detailAr: 'النبض $bpm BPM أعلى من الطبيعي ($bpmMin–$bpmMax)',
            detailEn: 'HR $bpm BPM exceeds normal ($bpmMin–$bpmMax)',
          ),
        );
      }
    }

    final spo2 = reading.spo2;
    if (spo2 != null && reading.fingerPresent) {
      if (spo2 < spo2CriticalMin) {
        alerts.add(
          VitalAlert(
            type: AlertType.criticalLowSpo2,
            severity: AlertSeverity.critical,
            titleAr: 'نقص حاد في الأكسجين!',
            titleEn: 'Critical Low SpO2!',
            detailAr:
                'نسبة الأكسجين ${spo2.toStringAsFixed(1)}% أقل من $spo2CriticalMin%',
            detailEn:
                'SpO2 ${spo2.toStringAsFixed(1)}% is below $spo2CriticalMin%',
          ),
        );
      } else if (spo2 < spo2Min) {
        alerts.add(
          VitalAlert(
            type: AlertType.lowSpo2,
            severity: AlertSeverity.warning,
            titleAr: 'انخفاض نسبة الأكسجين',
            titleEn: 'Low Blood Oxygen (SpO2)',
            detailAr:
                'نسبة الأكسجين ${spo2.toStringAsFixed(1)}% أقل من الطبيعي ($spo2Min%)',
            detailEn:
                'SpO2 ${spo2.toStringAsFixed(1)}% is below normal ($spo2Min%)',
          ),
        );
      }
    }

    return alerts;
  }

  AlertSeverity highestSeverity(List<VitalAlert> alerts) {
    if (alerts.any((a) => a.severity == AlertSeverity.critical)) {
      return AlertSeverity.critical;
    }
    if (alerts.any((a) => a.severity == AlertSeverity.warning)) {
      return AlertSeverity.warning;
    }
    return AlertSeverity.normal;
  }
}

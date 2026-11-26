enum AlertSeverity { normal, warning, critical }

/// Represents one vital-signs packet from the ESP32 or a saved history entry.
class VitalReading {
  const VitalReading({
    this.id,
    required this.username,
    required this.timestamp,
    this.bpm,
    this.spo2,
    this.isSpo2Estimated = false,
    required this.ir,
    required this.red,
    required this.ecgSamples,
    required this.fingerPresent,
    required this.ecgLeadsOff,
    this.alertSeverity = AlertSeverity.normal,
    this.alertSummary,
  });

  static const int espFingerThreshold = 25000;

  final int? id;
  final String username;
  final DateTime timestamp;
  final int? bpm;
  final double? spo2;
  final bool isSpo2Estimated;
  final int ir;
  final int red;
  final List<int> ecgSamples;
  final bool fingerPresent;
  final bool ecgLeadsOff;
  final AlertSeverity alertSeverity;
  final String? alertSummary;

  bool get hasAnySignal => fingerPresent || !ecgLeadsOff;

  /// Parses the exact JSON payload posted by the ESP32 firmware:
  /// {"bpm": 76, "spo2": null, "ir": 54321, "red": 48120, "ecg": [..25 ints..]}
  factory VitalReading.fromEspJson(
    Map<String, dynamic> json, {
    required String username,
    double? estimatedSpo2,
  }) {
    final rawBpm = json['bpm'];
    final int? parsedBpm = rawBpm is num ? rawBpm.round() : null;

    final rawSpo2 = json['spo2'];
    final bool hasDirectSpo2 = rawSpo2 is num;
    final double? parsedSpo2 =
        hasDirectSpo2 ? rawSpo2.toDouble() : estimatedSpo2;

    final int parsedIr = (json['ir'] is num) ? (json['ir'] as num).toInt() : 0;
    final int parsedRed =
        (json['red'] is num) ? (json['red'] as num).toInt() : 0;

    final List<int> parsedEcg = <int>[];
    final rawEcg = json['ecg'];
    if (rawEcg is List) {
      for (final item in rawEcg) {
        if (item is num) {
          parsedEcg.add(item.toInt());
        }
      }
    }

    final bool leadsOff =
        parsedEcg.isEmpty || parsedEcg.every((sample) => sample < 0);
    final bool hasFinger = parsedIr > espFingerThreshold;

    return VitalReading(
      username: username,
      timestamp: DateTime.now(),
      bpm: hasFinger ? parsedBpm : null,
      spo2: hasFinger ? parsedSpo2 : null,
      isSpo2Estimated: !hasDirectSpo2 && parsedSpo2 != null,
      ir: parsedIr,
      red: parsedRed,
      ecgSamples: parsedEcg,
      fingerPresent: hasFinger,
      ecgLeadsOff: leadsOff,
    );
  }

  VitalReading copyWith({
    int? id,
    String? username,
    DateTime? timestamp,
    int? bpm,
    double? spo2,
    bool? isSpo2Estimated,
    int? ir,
    int? red,
    List<int>? ecgSamples,
    bool? fingerPresent,
    bool? ecgLeadsOff,
    AlertSeverity? alertSeverity,
    String? alertSummary,
  }) {
    return VitalReading(
      id: id ?? this.id,
      username: username ?? this.username,
      timestamp: timestamp ?? this.timestamp,
      bpm: bpm ?? this.bpm,
      spo2: spo2 ?? this.spo2,
      isSpo2Estimated: isSpo2Estimated ?? this.isSpo2Estimated,
      ir: ir ?? this.ir,
      red: red ?? this.red,
      ecgSamples: ecgSamples ?? this.ecgSamples,
      fingerPresent: fingerPresent ?? this.fingerPresent,
      ecgLeadsOff: ecgLeadsOff ?? this.ecgLeadsOff,
      alertSeverity: alertSeverity ?? this.alertSeverity,
      alertSummary: alertSummary ?? this.alertSummary,
    );
  }

  Map<String, dynamic> toDbMap() {
    final validEcg = ecgSamples.where((v) => v >= 0).toList();
    final int? ecgAvg = validEcg.isEmpty
        ? null
        : (validEcg.reduce((a, b) => a + b) / validEcg.length).round();

    return <String, dynamic>{
      'username': username,
      'timestamp_ms': timestamp.millisecondsSinceEpoch,
      'bpm': bpm,
      'spo2': spo2,
      'is_spo2_estimated': isSpo2Estimated ? 1 : 0,
      'ir': ir,
      'red': red,
      'ecg_avg': ecgAvg,
      'finger_present': fingerPresent ? 1 : 0,
      'ecg_leads_off': ecgLeadsOff ? 1 : 0,
      'alert_severity': alertSeverity.index,
      'alert_summary': alertSummary,
    };
  }

  factory VitalReading.fromDbMap(Map<String, dynamic> map) {
    final int severityIndex = (map['alert_severity'] as int?) ?? 0;
    final safeSeverity = severityIndex >= 0 &&
            severityIndex < AlertSeverity.values.length
        ? AlertSeverity.values[severityIndex]
        : AlertSeverity.normal;

    final int? ecgAvg = map['ecg_avg'] as int?;

    return VitalReading(
      id: map['id'] as int?,
      username: map['username'] as String? ?? 'Guest',
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        (map['timestamp_ms'] as int?) ?? 0,
      ),
      bpm: map['bpm'] as int?,
      spo2: (map['spo2'] as num?)?.toDouble(),
      isSpo2Estimated: ((map['is_spo2_estimated'] as int?) ?? 0) == 1,
      ir: (map['ir'] as int?) ?? 0,
      red: (map['red'] as int?) ?? 0,
      ecgSamples: ecgAvg != null ? <int>[ecgAvg] : const <int>[],
      fingerPresent: ((map['finger_present'] as int?) ?? 0) == 1,
      ecgLeadsOff: ((map['ecg_leads_off'] as int?) ?? 1) == 1,
      alertSeverity: safeSeverity,
      alertSummary: map['alert_summary'] as String?,
    );
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:vital_pulse_app/models/vital_reading.dart';
import 'package:vital_pulse_app/models/vital_thresholds.dart';

void main() {
  test('Parses ESP32 JSON payload with valid finger and ECG leads off', () {
    final payload = <String, dynamic>{
      'bpm': 78,
      'spo2': null,
      'ir': 45000,
      'red': 41000,
      'ecg': List<int>.filled(25, -1),
    };

    final reading = VitalReading.fromEspJson(
      payload,
      username: 'Ahmed',
      estimatedSpo2: 97.4,
    );

    expect(reading.username, 'Ahmed');
    expect(reading.bpm, 78);
    expect(reading.spo2, 97.4);
    expect(reading.isSpo2Estimated, isTrue);
    expect(reading.fingerPresent, isTrue);
    expect(reading.ecgLeadsOff, isTrue);
  });

  test('Evaluates critical alerts when BPM and SpO2 cross thresholds', () {
    const thresholds = VitalThresholds();
    final reading = VitalReading(
      username: 'Sara',
      timestamp: DateTime.now(),
      bpm: 138,
      spo2: 88.0,
      ir: 50000,
      red: 46000,
      ecgSamples: const <int>[2048, 2200],
      fingerPresent: true,
      ecgLeadsOff: false,
    );

    final alerts = thresholds.evaluate(reading);
    expect(alerts.length, 2);
    expect(thresholds.highestSeverity(alerts), AlertSeverity.critical);
  });
}

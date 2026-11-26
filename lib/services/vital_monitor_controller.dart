import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../models/user_profile.dart';
import '../models/vital_reading.dart';
import '../models/vital_thresholds.dart';
import 'auth_service.dart';
import 'database_service.dart';
import 'esp_receiver_service.dart';

enum ConnectionSourceMode {
  localWifiServer,
  externalUrlPolling,
  simulator,
}

enum EspLinkState {
  stopped,
  waitingForEsp,
  streaming,
  idleOrSleeping,
  error,
}

class VitalMonitorController extends ChangeNotifier {
  VitalMonitorController();

  final EspReceiverService _receiver = EspReceiverService();
  final DatabaseService _db = DatabaseService.instance;
  final AuthService _auth = AuthService.instance;

  UserProfile? _currentUser;
  VitalThresholds _thresholds = const VitalThresholds();
  String _localeCode = 'ar';
  int _serverPort = 8080;
  String _externalUrl = 'http://192.168.4.1/api/vitals';
  ConnectionSourceMode _sourceMode = ConnectionSourceMode.localWifiServer;
  EspLinkState _linkState = EspLinkState.stopped;
  String? _errorMessage;

  List<String> _localIps = <String>[];
  VitalReading? _latestReading;
  List<VitalAlert> _activeAlerts = <VitalAlert>[];
  final List<int> _ecgWaveform = <int>[];
  final List<double> _redWindow = <double>[];
  final List<double> _irWindow = <double>[];
  final List<VitalReading> _sessionAlertsLog = <VitalReading>[];

  Timer? _idleTimer;
  Timer? _pollTimer;
  Timer? _simTimer;
  DateTime? _lastPacketAt;
  DateTime? _lastAutoSaveAt;
  DateTime? _lastVibrationAt;
  int _packetsReceived = 0;
  int _simTick = 0;
  bool _simAbnormalMode = false;

  static const int maxEcgWaveformPoints = 250; // ~2.5s at 100Hz (25/250ms)
  static const int spo2WindowSize = 20;

  UserProfile? get currentUser => _currentUser;
  VitalThresholds get thresholds => _thresholds;
  String get localeCode => _localeCode;
  bool get isArabic => _localeCode == 'ar';
  int get serverPort => _serverPort;
  String get externalUrl => _externalUrl;
  ConnectionSourceMode get sourceMode => _sourceMode;
  EspLinkState get linkState => _linkState;
  String? get errorMessage => _errorMessage;
  List<String> get localIps => List<String>.unmodifiable(_localIps);
  VitalReading? get latestReading => _latestReading;
  List<VitalAlert> get activeAlerts => List<VitalAlert>.unmodifiable(_activeAlerts);
  List<int> get ecgWaveform => List<int>.unmodifiable(_ecgWaveform);
  List<VitalReading> get sessionAlertsLog =>
      List<VitalReading>.unmodifiable(_sessionAlertsLog);
  DateTime? get lastPacketAt => _lastPacketAt;
  int get packetsReceived => _packetsReceived;
  bool get simAbnormalMode => _simAbnormalMode;

  String get primaryServerUrl {
    final ip = _localIps.isNotEmpty ? _localIps.first : 'PHONE_WIFI_IP';
    return 'http://$ip:$_serverPort/api/vitals';
  }

  Future<void> initialize() async {
    _currentUser = await _auth.getCurrentUser();
    _thresholds = await _auth.loadThresholds();
    _localeCode = await _auth.loadLocaleCode();
    _serverPort = await _auth.loadServerPort();
    _externalUrl = await _auth.loadExternalUrl();
    await refreshNetworkIps();
    if (_currentUser != null) {
      await startReceiver();
    }
    notifyListeners();
  }

  Future<void> refreshNetworkIps() async {
    _localIps = await _receiver.getLocalIpv4Addresses();
    notifyListeners();
  }

  Future<void> login(String username, {int? age}) async {
    _currentUser = await _auth.login(username, age: age);
    _sessionAlertsLog.clear();
    await startReceiver();
    notifyListeners();
  }

  Future<void> logout() async {
    await stopAllSources();
    await _auth.logout();
    _currentUser = null;
    _latestReading = null;
    _activeAlerts = <VitalAlert>[];
    _ecgWaveform.clear();
    _redWindow.clear();
    _irWindow.clear();
    _packetsReceived = 0;
    notifyListeners();
  }

  Future<void> toggleLocale() async {
    _localeCode = _localeCode == 'ar' ? 'en' : 'ar';
    await _auth.saveLocaleCode(_localeCode);
    notifyListeners();
  }

  Future<void> updateThresholds(VitalThresholds next) async {
    _thresholds = next;
    await _auth.saveThresholds(next);
    if (_latestReading != null) {
      _evaluateAndNotify(_latestReading!);
    }
    notifyListeners();
  }

  Future<void> setServerPort(int port) async {
    _serverPort = port;
    await _auth.saveServerPort(port);
    if (_sourceMode == ConnectionSourceMode.localWifiServer) {
      await startReceiver();
    }
    notifyListeners();
  }

  Future<void> setExternalUrl(String url) async {
    _externalUrl = url.trim();
    await _auth.saveExternalUrl(_externalUrl);
    if (_sourceMode == ConnectionSourceMode.externalUrlPolling) {
      await startPolling();
    }
    notifyListeners();
  }

  Future<void> setSourceMode(ConnectionSourceMode mode) async {
    if (_sourceMode == mode && _linkState != EspLinkState.stopped) return;
    _sourceMode = mode;
    _errorMessage = null;
    switch (mode) {
      case ConnectionSourceMode.localWifiServer:
        await startReceiver();
        break;
      case ConnectionSourceMode.externalUrlPolling:
        await startPolling();
        break;
      case ConnectionSourceMode.simulator:
        await startSimulator();
        break;
    }
    notifyListeners();
  }

  void setSimulatorAbnormal(bool abnormal) {
    _simAbnormalMode = abnormal;
    notifyListeners();
  }

  Future<void> stopAllSources() async {
    _pollTimer?.cancel();
    _pollTimer = null;
    _simTimer?.cancel();
    _simTimer = null;
    _idleTimer?.cancel();
    _idleTimer = null;
    await _receiver.stop();
    _linkState = EspLinkState.stopped;
    notifyListeners();
  }

  Future<void> startReceiver() async {
    await stopAllSources();
    _sourceMode = ConnectionSourceMode.localWifiServer;
    _errorMessage = null;
    await refreshNetworkIps();

    try {
      await _receiver.start(
        port: _serverPort,
        onPayload: _handleIncomingEspPayload,
        onError: (err) {
          _errorMessage = err;
          notifyListeners();
        },
      );
      _linkState = EspLinkState.waitingForEsp;
      _startIdleWatchdog();
    } catch (e) {
      _linkState = EspLinkState.error;
      _errorMessage = e.toString();
    }
    notifyListeners();
  }

  Future<void> startPolling() async {
    await stopAllSources();
    _sourceMode = ConnectionSourceMode.externalUrlPolling;
    _errorMessage = null;
    _linkState = EspLinkState.waitingForEsp;

    _pollTimer = Timer.periodic(const Duration(milliseconds: 500), (_) async {
      try {
        final uri = Uri.tryParse(_externalUrl);
        if (uri == null || !uri.hasScheme) return;
        final response =
            await http.get(uri).timeout(const Duration(milliseconds: 900));
        if (response.statusCode == 200 && response.body.trim().isNotEmpty) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            _handleIncomingEspPayload(decoded);
          }
        }
      } catch (e) {
        _errorMessage = e.toString();
        notifyListeners();
      }
    });
    _startIdleWatchdog();
    notifyListeners();
  }

  Future<void> startSimulator() async {
    await stopAllSources();
    _sourceMode = ConnectionSourceMode.simulator;
    _errorMessage = null;
    _linkState = EspLinkState.streaming;

    _simTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      _simTick++;
      final t = _simTick * 0.25;
      final bool abnormal = _simAbnormalMode;

      final int simBpm = abnormal
          ? (128 + (6 * math.sin(t * 0.8)).round())
          : (74 + (4 * math.sin(t * 0.5)).round());

      final double simSpo2 = abnormal
          ? (88.5 + 1.2 * math.sin(t * 0.4))
          : (97.5 + 0.8 * math.sin(t * 0.3));

      // Generate 25 ECG samples at 100Hz (10ms interval) matching ESP32 12-bit ADC
      final ecgBatch = List<int>.generate(25, (i) {
        final phase = ((_simTick * 25 + i) % 85) / 85.0;
        double wave = 2048;
        if (phase > 0.12 && phase < 0.20) {
          // P wave
          wave += 160 * math.sin((phase - 0.12) / 0.08 * math.pi);
        } else if (phase >= 0.28 && phase < 0.31) {
          // Q dip
          wave -= 220;
        } else if (phase >= 0.31 && phase < 0.35) {
          // R spike
          wave += 1450 * math.sin((phase - 0.31) / 0.04 * math.pi);
        } else if (phase >= 0.35 && phase < 0.39) {
          // S dip
          wave -= 340;
        } else if (phase >= 0.50 && phase < 0.65) {
          // T wave
          wave += 280 * math.sin((phase - 0.50) / 0.15 * math.pi);
        }
        wave += (math.Random().nextDouble() - 0.5) * 28;
        return wave.round().clamp(0, 4095);
      });

      final int irSim = 52000 + (900 * math.sin(t * 3.0)).round();
      final int redSim = abnormal
          ? 44000 + (1600 * math.sin(t * 3.0)).round()
          : 48000 + (600 * math.sin(t * 3.0)).round();

      _handleIncomingEspPayload(<String, dynamic>{
        'bpm': simBpm,
        'spo2': double.parse(simSpo2.toStringAsFixed(1)),
        'ir': irSim,
        'red': redSim,
        'ecg': ecgBatch,
      });
    });
    notifyListeners();
  }

  void _startIdleWatchdog() {
    _idleTimer?.cancel();
    _idleTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (_lastPacketAt == null) return;
      final elapsed = DateTime.now().difference(_lastPacketAt!);
      // ESP32 firmware defines WIFI_OFF_DELAY_MS = 5000 when no sensor signal.
      if (elapsed.inSeconds >= 6 && _linkState == EspLinkState.streaming) {
        _linkState = EspLinkState.idleOrSleeping;
        notifyListeners();
      }
    });
  }

  void _handleIncomingEspPayload(Map<String, dynamic> payload) {
    final user = _currentUser;
    if (user == null) return;

    final int ir = (payload['ir'] is num) ? (payload['ir'] as num).toInt() : 0;
    final int red =
        (payload['red'] is num) ? (payload['red'] as num).toInt() : 0;

    // Estimate SpO2 from Red/IR stream when ESP32 sends "spo2": null.
    double? estimatedSpo2;
    if (payload['spo2'] == null &&
        ir > VitalReading.espFingerThreshold &&
        red > 0) {
      estimatedSpo2 = _estimateSpo2FromRedIr(red.toDouble(), ir.toDouble());
    } else if (ir <= VitalReading.espFingerThreshold) {
      _redWindow.clear();
      _irWindow.clear();
    }

    final parsed = VitalReading.fromEspJson(
      payload,
      username: user.username,
      estimatedSpo2: estimatedSpo2,
    );

    final alerts = _thresholds.evaluate(parsed);
    final severity = _thresholds.highestSeverity(alerts);
    final summary = alerts.isEmpty
        ? null
        : alerts.map((a) => isArabic ? a.titleAr : a.titleEn).join(' • ');

    final reading = parsed.copyWith(
      alertSeverity: severity,
      alertSummary: summary,
    );

    _latestReading = reading;
    _activeAlerts = alerts;
    _lastPacketAt = DateTime.now();
    _packetsReceived++;
    _linkState = EspLinkState.streaming;
    _errorMessage = null;

    if (!reading.ecgLeadsOff) {
      _ecgWaveform.addAll(reading.ecgSamples.where((v) => v >= 0));
      if (_ecgWaveform.length > maxEcgWaveformPoints) {
        _ecgWaveform.removeRange(
          0,
          _ecgWaveform.length - maxEcgWaveformPoints,
        );
      }
    }

    if (severity != AlertSeverity.normal) {
      _triggerAlertFeedback();
      if (_sessionAlertsLog.isEmpty ||
          DateTime.now()
                  .difference(_sessionAlertsLog.first.timestamp)
                  .inSeconds >=
              4) {
        _sessionAlertsLog.insert(0, reading);
        if (_sessionAlertsLog.length > 30) {
          _sessionAlertsLog.removeLast();
        }
      }
    }

    _maybeAutoSave(reading);
    notifyListeners();
  }

  /// Ratio-of-ratios (Beer-Lambert) SpO2 estimation from Red & IR samples.
  /// Note: ESP32 posts every ~250ms; accurate clinical SpO2 requires high-rate
  /// PPG sampling inside ESP32 firmware or a steady finger placement window.
  double? _estimateSpo2FromRedIr(double red, double ir) {
    _redWindow.add(red);
    _irWindow.add(ir);
    if (_redWindow.length > spo2WindowSize) {
      _redWindow.removeAt(0);
      _irWindow.removeAt(0);
    }
    if (_redWindow.length < 8) return null;

    final double redDc =
        _redWindow.reduce((a, b) => a + b) / _redWindow.length;
    final double irDc = _irWindow.reduce((a, b) => a + b) / _irWindow.length;
    if (redDc <= 0 || irDc <= 0) return null;

    final double redAc =
        _redWindow.reduce(math.max) - _redWindow.reduce(math.min);
    final double irAc =
        _irWindow.reduce(math.max) - _irWindow.reduce(math.min);
    if (irAc <= 1.0) return null;

    final double ratio = (redAc / redDc) / (irAc / irDc);
    final double spo2 = (110.0 - 25.0 * ratio).clamp(75.0, 100.0);
    return double.parse(spo2.toStringAsFixed(1));
  }

  void _evaluateAndNotify(VitalReading reading) {
    _activeAlerts = _thresholds.evaluate(reading);
    final sev = _thresholds.highestSeverity(_activeAlerts);
    _latestReading = reading.copyWith(alertSeverity: sev);
  }

  void _triggerAlertFeedback() {
    if (!_thresholds.vibrationEnabled) return;
    final now = DateTime.now();
    if (_lastVibrationAt == null ||
        now.difference(_lastVibrationAt!).inSeconds >= 3) {
      _lastVibrationAt = now;
      HapticFeedback.heavyImpact();
    }
  }

  void _maybeAutoSave(VitalReading reading) {
    if (!reading.hasAnySignal) return;
    final now = DateTime.now();
    if (_lastAutoSaveAt == null ||
        now.difference(_lastAutoSaveAt!).inSeconds >=
            _thresholds.autoSaveSeconds) {
      _lastAutoSaveAt = now;
      unawaited(_db.insertReading(reading));
    }
  }

  Future<bool> saveSnapshotNow() async {
    final reading = _latestReading;
    if (reading == null) return false;
    await _db.insertReading(reading);
    _lastAutoSaveAt = DateTime.now();
    return true;
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _simTimer?.cancel();
    _idleTimer?.cancel();
    unawaited(_receiver.stop());
    super.dispose();
  }
}

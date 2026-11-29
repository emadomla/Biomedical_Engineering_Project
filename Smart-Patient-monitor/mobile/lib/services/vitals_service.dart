import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Allows self-signed HTTPS certificates (e.g., local FastAPI `cert.pem`) in dev mode.
class DevHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback =
          (X509Certificate cert, String host, int port) => true;
  }
}

/// Connection / power state of the ESP32 patient monitor.
enum DeviceStatus {
  online,
  standby,
  disconnected,
}

/// Networking, polling, and telemetry state manager for the Smart Patient Monitor.
class VitalsService extends ChangeNotifier {
  static const int maxEcgSamples = 250;
  static const Duration pollInterval = Duration(milliseconds: 300);
  static const Duration staleThreshold = Duration(seconds: 4);

  String _serverIp = '192.168.1.100';
  int _port = 8000;
  String _apiKey = 'bme_secret_esp32_key_2026';

  String _deviceId = 'esp32-01';
  int _heartRateBpm = 0;
  double? _spo2Percent;
  int _ir = 0;
  int _red = 0;
  bool _leadsOff = false;
  DeviceStatus _status = DeviceStatus.disconnected;
  String? _lastError;

  final List<double> _ecgBuffer = [];
  String? _lastServerTimestamp;
  DateTime? _lastFreshPacketAt;

  Timer? _pollTimer;
  bool _isFetching = false;
  bool _isDisposed = false;

  String get serverIp => _serverIp;
  int get port => _port;
  String get apiKey => _apiKey;

  String get deviceId => _deviceId;
  int get heartRateBpm => _heartRateBpm;
  double? get spo2Percent => _spo2Percent;
  int get ir => _ir;
  int get red => _red;
  bool get leadsOff => _leadsOff;
  DeviceStatus get status => _status;
  String? get lastError => _lastError;
  List<double> get ecgSamples => List<double>.unmodifiable(_ecgBuffer);

  String get statusLabel {
    switch (_status) {
      case DeviceStatus.online:
        return 'Online';
      case DeviceStatus.standby:
        return 'Deep Sleep / Standby';
      case DeviceStatus.disconnected:
        return 'Disconnected';
    }
  }

  /// Installs the dev [HttpOverrides] for self-signed HTTPS and starts polling.
  static void installDevHttpOverrides() {
    HttpOverrides.global = DevHttpOverrides();
  }

  void startPolling() {
    _pollTimer?.cancel();
    _fetchLatest();
    _pollTimer = Timer.periodic(pollInterval, (_) => _fetchLatest());
  }

  void stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void updateConfig({
    required String serverIp,
    required String apiKey,
    int? port,
  }) {
    final trimmedIp = serverIp.trim();
    final trimmedKey = apiKey.trim();
    if (trimmedIp.isNotEmpty) {
      _serverIp = trimmedIp;
    }
    if (trimmedKey.isNotEmpty) {
      _apiKey = trimmedKey;
    }
    if (port != null && port > 0) {
      _port = port;
    }
    _lastError = null;
    _safeNotify();
    _fetchLatest();
  }

  Future<void> _fetchLatest() async {
    if (_isFetching || _isDisposed) return;
    _isFetching = true;

    try {
      final uri = Uri.parse('https://$_serverIp:$_port/api/v1/measurements/latest');
      final response = await http
          .get(
            uri,
            headers: {
              'X-API-Key': _apiKey,
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 2));

      if (_isDisposed) return;

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          _handlePayload(decoded);
        }
        _lastError = null;
      } else if (response.statusCode == 401) {
        _status = DeviceStatus.disconnected;
        _lastError = 'Unauthorized (401): Check X-API-Key';
      } else {
        _status = DeviceStatus.disconnected;
        _lastError = 'Server error (${response.statusCode})';
      }
    } catch (e) {
      if (_isDisposed) return;
      _status = DeviceStatus.disconnected;
      _lastError = 'Connection failed';
    } finally {
      _isFetching = false;
      _safeNotify();
    }
  }

  void _handlePayload(Map<String, dynamic> data) {
    if (data['status'] == 'no_data') {
      _status = DeviceStatus.standby;
      return;
    }

    final serverTimestamp = data['server_timestamp'] as String?;
    final isFreshPacket =
        serverTimestamp != null && serverTimestamp != _lastServerTimestamp;

    if (isFreshPacket) {
      _lastServerTimestamp = serverTimestamp;
      _lastFreshPacketAt = DateTime.now();

      final rawEcg = data['ecg'];
      if (rawEcg is List) {
        bool foundLeadOff = false;
        final validSamples = <double>[];

        for (final item in rawEcg) {
          if (item is num) {
            final value = item.toInt();
            if (value == -1) {
              foundLeadOff = true;
            } else {
              validSamples.add(value.toDouble());
            }
          }
        }

        _leadsOff = foundLeadOff;
        if (validSamples.isNotEmpty) {
          _ecgBuffer.addAll(validSamples);
          if (_ecgBuffer.length > maxEcgSamples) {
            _ecgBuffer.removeRange(0, _ecgBuffer.length - maxEcgSamples);
          }
        }
      }
    }

    _deviceId = (data['device_id'] as String?) ?? _deviceId;
    _heartRateBpm = (data['heart_rate_bpm'] as num?)?.toInt() ?? 0;

    final rawSpo2 = data['spo2_percent'];
    _spo2Percent = rawSpo2 is num ? rawSpo2.toDouble() : null;

    _ir = (data['ir'] as num?)?.toInt() ?? 0;
    _red = (data['red'] as num?)?.toInt() ?? 0;

    final isStale = _lastFreshPacketAt == null ||
        DateTime.now().difference(_lastFreshPacketAt!) > staleThreshold;

    if (_heartRateBpm == 0 || isStale) {
      _status = DeviceStatus.standby;
    } else {
      _status = DeviceStatus.online;
    }
  }

  void _safeNotify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    stopPolling();
    super.dispose();
  }
}

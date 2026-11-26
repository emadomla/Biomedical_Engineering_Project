import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_profile.dart';
import '../models/vital_thresholds.dart';

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  static const String _keyCurrentUser = 'vp_current_user';
  static const String _keyProfiles = 'vp_user_profiles';
  static const String _keyThresholds = 'vp_thresholds';
  static const String _keyLocale = 'vp_locale';
  static const String _keyServerPort = 'vp_server_port';
  static const String _keyExternalUrl = 'vp_external_url';

  Future<UserProfile?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final username = prefs.getString(_keyCurrentUser);
    if (username == null || username.trim().isEmpty) return null;

    final profiles = await getSavedProfiles();
    for (final p in profiles) {
      if (p.username.toLowerCase() == username.toLowerCase()) {
        return p;
      }
    }
    return UserProfile(username: username, lastLoginAt: DateTime.now());
  }

  Future<List<UserProfile>> getSavedProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyProfiles);
    if (raw == null || raw.isEmpty) return <UserProfile>[];

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final list = decoded
          .whereType<Map<String, dynamic>>()
          .map(UserProfile.fromJson)
          .toList();
      list.sort((a, b) => b.lastLoginAt.compareTo(a.lastLoginAt));
      return list;
    } catch (_) {
      return <UserProfile>[];
    }
  }

  Future<UserProfile> login(String username, {int? age}) async {
    final cleanName = username.trim();
    final profile = UserProfile(
      username: cleanName,
      age: age,
      lastLoginAt: DateTime.now(),
    );

    final prefs = await SharedPreferences.getInstance();
    final profiles = await getSavedProfiles();
    profiles.removeWhere(
      (p) => p.username.toLowerCase() == cleanName.toLowerCase(),
    );
    profiles.insert(0, profile);

    await prefs.setString(_keyCurrentUser, cleanName);
    await prefs.setString(
      _keyProfiles,
      jsonEncode(profiles.map((e) => e.toJson()).toList()),
    );
    return profile;
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyCurrentUser);
  }

  Future<VitalThresholds> loadThresholds() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyThresholds);
    if (raw == null || raw.isEmpty) return const VitalThresholds();
    try {
      return VitalThresholds.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return const VitalThresholds();
    }
  }

  Future<void> saveThresholds(VitalThresholds thresholds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyThresholds, jsonEncode(thresholds.toJson()));
  }

  Future<String> loadLocaleCode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyLocale) ?? 'ar';
  }

  Future<void> saveLocaleCode(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLocale, code);
  }

  Future<int> loadServerPort() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_keyServerPort) ?? 8080;
  }

  Future<void> saveServerPort(int port) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyServerPort, port);
  }

  Future<String> loadExternalUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyExternalUrl) ?? 'http://192.168.4.1/api/vitals';
  }

  Future<void> saveExternalUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyExternalUrl, url);
  }
}

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Holds the logged-in session (regno + api_token + user info).
/// Kept in memory for fast access and persisted so it survives app restarts.
class Session {
  static const _storage = FlutterSecureStorage();
  static const _kToken = 'api_token';
  static const _kUser = 'user';

  static String? token;
  static Map<String, dynamic> user = {};

  static String? get regNo => user['registration_no']?.toString();

  static bool get isLoggedIn =>
      (token?.isNotEmpty ?? false) && (regNo?.isNotEmpty ?? false);

  /// Call after a successful login.
  static Future<void> save({
    required String apiToken,
    required Map<String, dynamic> userData,
  }) async {
    token = apiToken;
    user = Map<String, dynamic>.from(userData)..remove('api_token');

    await _storage.write(key: _kToken, value: apiToken);
    await _storage.write(key: _kUser, value: jsonEncode(user));
  }

  /// Call once at app start (before runApp) to restore a saved session.
  static Future<void> load() async {
    try {
      token = await _storage.read(key: _kToken);
      final raw = await _storage.read(key: _kUser);
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) user = decoded;
      }
    } catch (_) {
      await clear();
    }
  }

  /// Call on logout (or when the server rejects the token).
  static Future<void> clear() async {
    token = null;
    user = {};
    try {
      await _storage.delete(key: _kToken);
      await _storage.delete(key: _kUser);
    } catch (_) {}
  }
}

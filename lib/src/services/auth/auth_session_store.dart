import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_models.dart';
import 'secure_storage_service.dart';

class AuthSessionStore {
  AuthSessionStore._();

  static const String sessionKey = 'kirux_session';
  static const String userKey = 'kirux_user';
  static const String accountsKey = 'kirux_saved_accounts_v1';

  static Future<SharedPreferences> get _prefs =>
      SharedPreferences.getInstance();

  static Future<Map<String, dynamic>?> readSession() async {
    final prefs = await _prefs;
    final raw = prefs.getString(sessionKey);
    Map<String, dynamic> session = {};
    if (raw != null) {
      try {
        session = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      } catch (_) {}
    }
    // Migrate old preferences before removing the plaintext copies.
    if (session['access_token'] != null || session['refresh_token'] != null) {
      try {
        await writeSession(session);
      } catch (_) {
        // Do not crash startup or keep legacy plaintext tokens if the device
        // cannot migrate them into protected storage.
        await prefs.remove(sessionKey);
        return null;
      }
    }
    final access = await SecureStorageService.getAccessToken();
    final refresh = await SecureStorageService.getRefreshToken();
    if (access == null || access.isEmpty) return null;
    return {
      ...session,
      'access_token': access,
      if (refresh != null) 'refresh_token': refresh
    };
  }

  static Future<Map<String, dynamic>?> readUser() async {
    final raw = (await _prefs).getString(userKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  static Future<void> writeSession(Map<String, dynamic> session) async {
    final access = session['access_token']?.toString();
    final refresh = session['refresh_token']?.toString();
    await SecureStorageService.setAccessToken(access);
    await SecureStorageService.setRefreshToken(refresh);
    if (access != null &&
        access.isNotEmpty &&
        await SecureStorageService.getAccessToken() != access) {
      throw StateError('Secure access token could not be verified');
    }
    if (refresh != null &&
        refresh.isNotEmpty &&
        await SecureStorageService.getRefreshToken() != refresh) {
      throw StateError('Secure refresh token could not be verified');
    }
    final metadata = Map<String, dynamic>.from(session)
      ..remove('access_token')
      ..remove('refresh_token');
    final saved = await (await _prefs).setString(
      sessionKey,
      jsonEncode(metadata),
    );
    if (!saved) throw StateError('Session metadata could not be persisted');
  }

  static Future<void> writeUser(Map<String, dynamic> user) async {
    final saved = await (await _prefs).setString(userKey, jsonEncode(user));
    if (!saved) throw StateError('Session user could not be persisted');
  }

  static Future<void> writePair(
      Map<String, dynamic> session, Map<String, dynamic> user) async {
    final prefs = await _prefs;
    await writeSession(session);
    await prefs.setString(userKey, jsonEncode(user));
  }

  static Future<void> clearAll() async {
    final prefs = await _prefs;
    await prefs.remove(sessionKey);
    await prefs.remove(userKey);
    for (final key in prefs.getKeys()) {
      if (key.startsWith('kirux_cached_msgs_') ||
          key.startsWith('kirux_cached_dms_')) {
        await prefs.remove(key);
      }
    }
    await SecureStorageService.deleteProtectedValuesWithPrefix(
        'kirux_cached_msgs_');
    await SecureStorageService.deleteProtectedValuesWithPrefix(
        'kirux_cached_dms_');
    await SecureStorageService.clearAuth();
  }

  static Future<String?> readLinkedEmail(String userId) async {
    final prefs = await _prefs;
    return prefs.getString('kirux_linked_email_$userId');
  }

  static Future<void> writeLinkedEmail(String userId, String email) async {
    final prefs = await _prefs;
    await prefs.setString('kirux_linked_email_$userId', email);
    await prefs.setString('kirux_user_email', email);
  }

  static Future<void> writeDismissedEmail(String userId, String email) async {
    final prefs = await _prefs;
    await prefs.setString('kirux_linked_email_$userId', email);
    await prefs.setString('kirux_user_email', email);
    await prefs.setBool('kirux_email_dismissed_$userId', true);
  }

  static Future<List<SavedAccount>> readAccounts() async {
    final prefs = await _prefs;
    final legacy = prefs.getString(accountsKey);
    if (legacy != null) {
      try {
        final raw = jsonDecode(legacy);
        if (raw is List) {
          final decoded = raw
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          await SecureStorageService.setSavedAccountsSecure(decoded);
        }
      } catch (_) {
        // Una entrada antigua dañada no debe impedir el arranque de la app.
      }
      await prefs.remove(accountsKey);
    }
    final raw = await SecureStorageService.getSavedAccountsSecure();
    final accounts = raw.map(SavedAccount.fromJson).toList();
    accounts.sort((a, b) => b.lastActive.compareTo(a.lastActive));
    return accounts;
  }

  static Future<void> writeAccounts(List<SavedAccount> accounts) async {
    await SecureStorageService.setSavedAccountsSecure(
        accounts.map((a) => a.toJson()).toList());
    await (await _prefs).remove(accountsKey);
  }
}

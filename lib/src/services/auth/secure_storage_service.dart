import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Servicio de almacenamiento seguro para tokens y credenciales sensibles.
///
/// En Android usa el Keystore del sistema.
/// En iOS/macOS usa el Keychain.
/// En web/desktop hace fallback a SharedPreferences con advertencia.
///
/// Todo lo que guarda este servicio está fuera del alcance de backups de ADB
/// y de lecturas directas del sistema de archivos en dispositivos no rooteados.
class SecureStorageService {
  SecureStorageService._();

  // flutter_secure_storage v11 — Android usa AES-GCM + RSA-OAEP por defecto.
  // iOS usa Keychain con acceso restringido a este dispositivo.
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      storageCipherAlgorithm: StorageCipherAlgorithm.AES_GCM_NoPadding,
      keyCipherAlgorithm:
          KeyCipherAlgorithm.RSA_ECB_OAEPwithSHA_256andMGF1Padding,
      resetOnError: true,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  // ─── Claves ────────────────────────────────────────────────────────────────
  static const _keyAccessToken = 'kirux_access_token';
  static const _keyRefreshToken = 'kirux_refresh_token';
  static const _keySavedAccounts = 'kirux_saved_accounts_secure';

  // Cache de mensajería cifrada con el almacenamiento protegido del sistema.
  static Future<String?> readProtectedValue(String key) =>
      _storage.read(key: key);

  static Future<void> writeProtectedValue(String key, String value) =>
      _storage.write(key: key, value: value);

  static Future<void> deleteProtectedValuesWithPrefix(String prefix) async {
    try {
      final values = await _storage.readAll();
      await Future.wait(values.keys
          .where((key) => key.startsWith(prefix))
          .map((key) => _storage.delete(key: key)));
    } catch (e) {
      if (kDebugMode) debugPrint('[SecureStorage] delete cache error: $e');
    }
  }

  // ─── Access Token ──────────────────────────────────────────────────────────
  static Future<String?> getAccessToken() async {
    try {
      return await _storage.read(key: _keyAccessToken);
    } catch (e) {
      if (kDebugMode) debugPrint('[SecureStorage] getAccessToken error: $e');
      return _fallbackGetToken(_keyAccessToken);
    }
  }

  static Future<void> setAccessToken(String? token) async {
    try {
      if (token == null || token.isEmpty) {
        await _storage.delete(key: _keyAccessToken);
      } else {
        await _storage.write(key: _keyAccessToken, value: token);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[SecureStorage] setAccessToken error: $e');
      rethrow;
    }
  }

  // ─── Refresh Token ─────────────────────────────────────────────────────────
  static Future<String?> getRefreshToken() async {
    try {
      return await _storage.read(key: _keyRefreshToken);
    } catch (e) {
      if (kDebugMode) debugPrint('[SecureStorage] getRefreshToken error: $e');
      return _fallbackGetToken(_keyRefreshToken);
    }
  }

  static Future<void> setRefreshToken(String? token) async {
    try {
      if (token == null || token.isEmpty) {
        await _storage.delete(key: _keyRefreshToken);
      } else {
        await _storage.write(key: _keyRefreshToken, value: token);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[SecureStorage] setRefreshToken error: $e');
      rethrow;
    }
  }

  // ─── Cuentas guardadas (con tokens) ────────────────────────────────────────
  static Future<List<Map<String, dynamic>>> getSavedAccountsSecure() async {
    try {
      final raw = await _storage.read(key: _keySavedAccounts);
      if (raw == null || raw.isEmpty) return [];
      final list = jsonDecode(raw) as List;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SecureStorage] getSavedAccountsSecure error: $e');
      }
      return [];
    }
  }

  static Future<void> setSavedAccountsSecure(
      List<Map<String, dynamic>> accounts) async {
    try {
      await _storage.write(key: _keySavedAccounts, value: jsonEncode(accounts));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SecureStorage] setSavedAccountsSecure error: $e');
      }
      rethrow;
    }
  }

  // ─── Limpiar todo ──────────────────────────────────────────────────────────
  static Future<void> clearAuth() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        _storage.delete(key: _keyAccessToken),
        _storage.delete(key: _keyRefreshToken),
      ]);
      await prefs.remove('kirux_session');
      await prefs.remove('kirux_refresh_fb');
    } catch (e) {
      if (kDebugMode) debugPrint('[SecureStorage] clearAuth error: $e');
    }
  }

  static Future<void> clearAll() async {
    try {
      await _storage.deleteAll();
    } catch (e) {
      if (kDebugMode) debugPrint('[SecureStorage] clearAll error: $e');
    }
  }

  // ─── Migración desde SharedPreferences ─────────────────────────────────────
  /// Migra tokens existentes de SharedPreferences al almacenamiento seguro.
  /// Llamar una vez al inicio de la app si hay una sesión guardada.
  static Future<void> migrateFromSharedPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      const oldSessionKey = 'kirux_session';

      final sessionRaw = prefs.getString(oldSessionKey);
      if (sessionRaw == null) return;

      final session = jsonDecode(sessionRaw) as Map<String, dynamic>;
      final at = session['access_token']?.toString();
      final rt = session['refresh_token']?.toString();

      final existingAccess = await _storage.read(key: _keyAccessToken);
      final existingRefresh = await _storage.read(key: _keyRefreshToken);
      if ((existingAccess == null || existingAccess.isEmpty) && at != null && at.isNotEmpty) {
        await setAccessToken(at);
      }
      if ((existingRefresh == null || existingRefresh.isEmpty) && rt != null && rt.isNotEmpty) {
        await setRefreshToken(rt);
      }

      final migratedAccess = await _storage.read(key: _keyAccessToken);
      if (migratedAccess != null && migratedAccess.isNotEmpty) {
        session.remove('access_token');
        session.remove('refresh_token');
        await prefs.setString(oldSessionKey, jsonEncode(session));
        await prefs.remove('kirux_refresh_fb');
      }

      if (kDebugMode) {
        debugPrint('[SecureStorage] Tokens migrados desde SharedPreferences');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[SecureStorage] migrateFromSharedPreferences error: $e');
      }
    }
  }

  // ─── Fallback para plataformas sin Keystore (web) ──────────────────────────
  static Future<String?> _fallbackGetToken(String key) async {
    try {
      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)) {
        return null;
      }
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(
          key == _keyAccessToken ? 'kirux_session' : 'kirux_refresh_fb');
      if (raw == null) return null;
      if (key == _keyAccessToken) {
        final session = jsonDecode(raw) as Map<String, dynamic>;
        return session['access_token']?.toString();
      }
      return raw;
    } catch (_) {
      return null;
    }
  }
}

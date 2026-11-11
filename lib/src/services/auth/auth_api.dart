import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../config/app_config.dart';
import 'auth_models.dart';
import 'secure_storage_service.dart';

class AuthApi {
  AuthApi._();

  static String get _base => AppConfig.backendUrl;

  static String get _deviceName {
    if (kIsWeb) return 'Web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'Android';
      case TargetPlatform.iOS:
        return 'iPhone/iPad';
      case TargetPlatform.windows:
        return 'Windows';
      case TargetPlatform.macOS:
        return 'macOS';
      case TargetPlatform.linux:
        return 'Linux';
      case TargetPlatform.fuchsia:
        return 'Fuchsia';
    }
  }

  static Map<String, String> get _json => {
        'Content-Type': 'application/json',
        'X-Kirux-Device': _deviceName,
      };

  static Future<List<Map<String, dynamic>>> getSessions() async {
    final token = await SecureStorageService.getAccessToken();
    if (token == null || token.isEmpty)
      throw const AuthException('Inicia sesión para ver tus dispositivos.');
    final response = await http.get(Uri.parse('$_base/api/auth/sessions'),
        headers: {
          ..._json,
          'Authorization': 'Bearer $token'
        }).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200)
      throw AuthException(_safeMap(response.body)['error']?.toString() ??
          'No se pudieron cargar las sesiones');
    final rows = _safeMap(response.body)['sessions'] as List? ?? const [];
    return rows
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  static Future<void> revokeSession(String id) =>
      _sessionAction('DELETE', '/sessions/${Uri.encodeComponent(id)}');
  static Future<void> revokeOtherSessions() =>
      _sessionAction('DELETE', '/sessions/others');

  static Future<void> _sessionAction(String method, String path) async {
    final token = await SecureStorageService.getAccessToken();
    if (token == null || token.isEmpty)
      throw const AuthException(
          'Inicia sesión para gestionar tus dispositivos.');
    final uri = Uri.parse('$_base/api/auth$path');
    final response = method == 'POST'
        ? await http.post(uri, headers: {
            ..._json,
            'Authorization': 'Bearer $token'
          }).timeout(const Duration(seconds: 20))
        : await http.delete(uri, headers: {
            ..._json,
            'Authorization': 'Bearer $token'
          }).timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300)
      throw AuthException(_safeMap(response.body)['error']?.toString() ??
          'No se pudo completar la acción');
  }

  static Future<void> logoutRemote() async {
    final token = await SecureStorageService.getAccessToken();
    if (token == null || token.isEmpty) return;
    await http.post(Uri.parse('$_base/api/auth/logout'), headers: {
      ..._json,
      'Authorization': 'Bearer $token'
    }).timeout(const Duration(seconds: 10));
  }

  static Future<Map<String, dynamic>?> login(
      String email, String password) async {
    final resp = await http
        .post(
          Uri.parse('$_base/api/auth/login'),
          headers: _json,
          body: jsonEncode(
              {'identifier': email.trim().toLowerCase(), 'password': password}),
        )
        .timeout(const Duration(seconds: 20));

    if (resp.statusCode == 200) {
      return Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
    }

    if (resp.statusCode == 429) {
      throw const AuthException('Demasiados intentos. Espera unos minutos.');
    }

    if (resp.statusCode == 403 || resp.statusCode == 401) {
      final body = _safeMap(resp.body);
      final err = body['error']?.toString().toLowerCase() ?? '';
      if (body['code'] == 'NEEDS_PASSWORD_SETUP' ||
          err.contains('contraseña no establecida')) {
        throw NeedsPasswordSetupException(
          userId: body['userId']?.toString() ?? '',
          email: body['email']?.toString() ?? email,
          username: body['username']?.toString() ?? '',
        );
      }
      final message = body['error']?.toString();
      if (message != null && message.isNotEmpty) throw AuthException(message);
      throw const AuthException('Email/usuario o contraseña incorrectos');
    }

    final body = _safeMap(resp.body);
    final message = body['error']?.toString();
    if (message != null && message.isNotEmpty) throw AuthException(message);
    throw const AuthException('Error en el servidor al iniciar sesión');
  }

  static Future<Map<String, dynamic>?> completeSecondFactor(
      String challenge, String code) async {
    final response = await http
        .post(Uri.parse('$_base/api/auth/2fa/login/verify'),
            headers: _json,
            body: jsonEncode({'challengeToken': challenge, 'code': code}))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) return null;
    final data = _safeMap(response.body);
    return data['session'] is Map ? data : null;
  }

  static Map<String, dynamic> _safeMap(String body) {
    try {
      return Map<String, dynamic>.from(jsonDecode(body) as Map);
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static Future<int> profileStatus(String userId, String token) async {
    try {
      final resp = await http.get(
        Uri.parse('$_base/api/auth/session'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 15));
      return resp.statusCode;
    } catch (_) {
      return 0;
    }
  }

  static Future<Map<String, dynamic>?> fetchProfile(
      String userId, String token) async {
    try {
      final resp = await http.get(
        Uri.parse('$_base/api/profiles/$userId?viewerId=$userId'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200) return null;
      return Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
    } catch (e) {
      if (kDebugMode) debugPrint('[AuthApi] fetchProfile error: $e');
      return null;
    }
  }

  static Future<AuthSessionPayload?> setPassword({
    required String newPassword,
    String? userId,
    String? email,
  }) async {
    try {
      final token = await SecureStorageService.getAccessToken();
      final resp = await http
          .post(
            Uri.parse('$_base/api/auth/set-password'),
            headers: {
              ..._json,
              if (token != null) 'Authorization': 'Bearer $token'
            },
            body: jsonEncode({
              if (userId != null) 'userId': userId,
              if (email != null) 'email': email,
              'newPassword': newPassword,
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (resp.statusCode != 200) return null;
      final data = _safeMap(resp.body);
      final session = data['session'] as Map<String, dynamic>?;
      if (session == null) return null;
      return AuthSessionPayload(
        session: session,
        user: data['user'] as Map<String, dynamic>?,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('[AuthApi] setPassword error: $e');
      return null;
    }
  }

  static Future<RegisterResult> register({
    required String fullName,
    required String email,
    required String password,
    String? username,
    String? birthDate,
    String? phone,
  }) async {
    final clean = fullName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final baseUsername = clean.isNotEmpty
        ? clean.substring(0, clean.length.clamp(0, 15))
        : 'user';
    final chosen = (username != null && username.trim().isNotEmpty)
        ? username.trim().toLowerCase().replaceAll('@', '')
        : '${baseUsername}_${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

    try {
      final resp = await http
          .post(
            Uri.parse('$_base/api/auth/signup'),
            headers: _json,
            body: jsonEncode({
              'email': email.trim().toLowerCase(),
              'password': password,
              'fullName': fullName.trim(),
              'username': chosen,
              if (birthDate != null) 'birthDate': birthDate,
              if (phone != null && phone.trim().isNotEmpty)
                'phone': phone.trim(),
            }),
          )
          .timeout(const Duration(seconds: 25));
      return _parseRegister(resp);
    } catch (e) {
      if (kDebugMode) debugPrint('[AuthApi] register error: $e');
      return const RegisterResult(error: 'No se pudo conectar con el servidor');
    }
  }

  static RegisterResult _parseRegister(http.Response resp) {
    if (resp.statusCode == 200) {
      final data = _safeMap(resp.body);
      final session = data['session'] as Map<String, dynamic>?;
      if (session != null) {
        return RegisterResult(
            session: session, user: data['user'] as Map<String, dynamic>?);
      }
      return const RegisterResult(error: 'Error al crear la cuenta');
    }

    final body = _safeMap(resp.body);
    final message = body['error']?.toString() ?? 'Error al registrarse';
    final lower = message.toLowerCase();
    if (lower.contains('already registered') ||
        lower.contains('ya está registrado')) {
      return const RegisterResult(error: 'Este email ya está registrado');
    }
    return RegisterResult(error: message);
  }

  static Future<Map<String, dynamic>?> switchAccountSession(
      String userId, String refreshToken) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$_base/api/auth/refresh'),
            headers: {
              ..._json,
              'Authorization': 'Bearer $refreshToken',
            },
            body: jsonEncode({'refreshToken': refreshToken}),
          )
          .timeout(const Duration(seconds: 20));
      if (resp.statusCode != 200) return null;
      final data = Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
      final session = (data['session'] as Map<String, dynamic>?) ?? data;
      if ((session['access_token']?.toString() ?? '').isEmpty) return null;
      return session;
    } catch (e) {
      if (kDebugMode) debugPrint('[AuthApi] switchAccount error: $e');
      return null;
    }
  }

  /// Restablece la contraseña usando el PIN de 2FA o un código de respaldo.
  /// Endpoint público (sin sesión): POST /api/auth/reset-password-2fa
  /// Devuelve un mapa con `success`/`message` o lanza [AuthException] con el error.
  static Future<Map<String, dynamic>> resetPasswordWith2FA(
    String identifier,
    String pinOrCode,
    String newPassword,
  ) async {
    final resp = await http
        .post(
          Uri.parse('$_base/api/auth/reset-password-2fa'),
          headers: _json,
          body: jsonEncode({
            'identifier': identifier.trim(),
            'pinOrCode': pinOrCode.toString().trim(),
            'newPassword': newPassword,
          }),
        )
        .timeout(const Duration(seconds: 20));

    if (resp.statusCode == 200) {
      final data = _safeMap(resp.body);
      return {
        'success': data['success'] == true,
        'message': data['message']?.toString() ??
            'Contraseña actualizada exitosamente',
      };
    }

    final body = _safeMap(resp.body);
    final message = body['error']?.toString();
    if (message != null && message.isNotEmpty) throw AuthException(message);
    throw const AuthException('No se pudo restablecer la contraseña');
  }
}

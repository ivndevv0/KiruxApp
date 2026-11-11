import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../config/app_config.dart';
import 'auth_models.dart';
import 'auth_session_store.dart';
import 'secure_storage_service.dart';

class TokenRefresher {
  TokenRefresher._();

  static Future<SessionOutcome>? _inFlight;

  static Future<SessionOutcome> refresh() {
    final pending = _inFlight;
    if (pending != null) return pending;
    final future = _doRefresh();
    _inFlight = future;
    return future.whenComplete(() => _inFlight = null);
  }

  static Future<String?> _resolveRefreshToken(String? userId) async {
    final session = await AuthSessionStore.readSession();
    final fromSession = session?['refresh_token']?.toString();
    if (fromSession != null && fromSession.isNotEmpty) return fromSession;

    final secure = await SecureStorageService.getRefreshToken();
    if (secure != null && secure.isNotEmpty) return secure;

    if (userId != null) {
      final accounts = await AuthSessionStore.readAccounts();
      for (final a in accounts) {
        if (a.userId == userId && (a.refreshToken?.isNotEmpty ?? false)) {
          return a.refreshToken;
        }
      }
    }
    return null;
  }

  static Future<SessionOutcome> _doRefresh() async {
    String? userId;
    try {
      userId = (await AuthSessionStore.readUser())?['id']?.toString();
    } catch (_) {}

    final refreshToken = await _resolveRefreshToken(userId);
    if (refreshToken == null || refreshToken.isEmpty) {
      return SessionOutcome.rejected;
    }

    try {
      final resp = await http
          .post(
            Uri.parse('${AppConfig.backendUrl}/api/auth/refresh'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $refreshToken',
            },
            body: jsonEncode({'refreshToken': refreshToken}),
          )
          .timeout(const Duration(seconds: 15));

      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final session = (data['session'] as Map<String, dynamic>?) ?? data;
        final access = session['access_token']?.toString() ??
            session['accessToken']?.toString();
        final refresh = session['refresh_token']?.toString() ??
            session['refreshToken']?.toString() ??
            refreshToken;
        if (access == null || access.isEmpty) return SessionOutcome.rejected;

        await SecureStorageService.setAccessToken(access);
        await SecureStorageService.setRefreshToken(refresh);

        final existing =
            await AuthSessionStore.readSession() ?? <String, dynamic>{};
        existing['access_token'] = access;
        existing['refresh_token'] = refresh;
        if (userId != null) existing['user_id'] = userId;
        await AuthSessionStore.writeSession(existing);
        return SessionOutcome.authenticated;
      }

      if (resp.statusCode == 401 || resp.statusCode == 403) {
        return SessionOutcome.rejected;
      }
      return SessionOutcome.offline;
    } on TimeoutException {
      return SessionOutcome.offline;
    } catch (_) {
      return SessionOutcome.offline;
    }
  }
}

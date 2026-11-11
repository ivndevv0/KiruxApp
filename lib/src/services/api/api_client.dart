import 'dart:async';
import 'package:http/http.dart' as http;
import '../../config/app_config.dart';
import '../../utils/url_helper.dart';
import '../auth/auth_service.dart';

class ApiClient {
  static String get baseUrl => AppConfig.backendUrl;

  static Future<Map<String, String>> authHeaders({bool json = true}) async {
    final token = await AuthService.getToken();
    return {
      if (json) 'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static Future<http.Response> authenticatedRequest(
      Future<http.Response> Function(Map<String, String>) send,
      {bool json = true,
      String? expectedUserId}) async {
    final owner = await currentUserId;
    if (expectedUserId != null && expectedUserId != owner) {
      throw StateError('La cuenta ha cambiado');
    }
    final headers = await authHeaders(json: json);
    if (owner != await currentUserId) throw StateError("La cuenta ha cambiado");
    var response = await send(headers);
    if (response.statusCode == 401) {
      await AuthService.handleUnauthorized();
      if (owner != await currentUserId) {
        throw StateError("La cuenta ha cambiado");
      }
      final refreshed = await authHeaders(json: json);
      if (refreshed['Authorization'] != null &&
          refreshed['Authorization'] != headers['Authorization']) {
        response = await send(refreshed);
      }
    }
    return response;
  }

  static Future<String?> get currentUserId => AuthService.getCurrentUserId();

  static void checkUnauthorized(http.Response resp) {
    if (resp.statusCode != 401) return;
    unawaited(AuthService.getToken().then((token) {
      if (token != null) AuthService.handleUnauthorized();
    }));
  }

  static Future<T> retry<T>(Future<T> Function() fn,
      {int maxRetries = 2}) async {
    for (int i = 0; i <= maxRetries; i++) {
      try {
        return await fn();
      } catch (e) {
        if (i == maxRetries) rethrow;
        final errStr = e.toString().toLowerCase();
        if (errStr.contains('socket') ||
            errStr.contains('network') ||
            errStr.contains('timeout') ||
            errStr.contains('clientexception')) {
          await Future.delayed(Duration(milliseconds: 500 * (i + 1)));
        } else {
          rethrow;
        }
      }
    }
    throw Exception('Unreachable');
  }

  static String fixMediaUrl(String? url) => UrlHelper.fixMediaUrl(url);
}

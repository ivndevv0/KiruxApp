import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../models/notifications/notification_model.dart';
import 'api_client.dart';

/// API de Notificaciones: obtener, marcar como leídas y eliminar.
class NotificationsApi {
  static String get _base => ApiClient.baseUrl;
  static Future<Map<String, String>> _authHeaders({bool json = true}) =>
      ApiClient.authHeaders(json: json);
  static void _checkUnauthorized(http.Response resp) =>
      ApiClient.checkUnauthorized(resp);
  static Future<T> _retry<T>(Future<T> Function() fn, {int maxRetries = 2}) =>
      ApiClient.retry(fn, maxRetries: maxRetries);

  static String _fixAvatar(String? url) => ApiClient.fixMediaUrl(url);

  static Future<List<NotificationModel>> getNotifications(String userId,
          {int limit = 40, int offset = 0}) =>
      _retry(() => _getNotificationsImpl(userId, limit: limit, offset: offset));

  static Future<List<NotificationModel>> _getNotificationsImpl(
      String userId, {int limit = 40, int offset = 0}) async {
    final uri = Uri.parse('$_base/api/notifications').replace(
      queryParameters: {
        if (userId.isNotEmpty) 'userId': userId,
        'limit': '${limit.clamp(1, 100)}',
        'offset': '${offset.clamp(0, 10000)}',
      },
    );
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http.get(uri, headers: headers)
          .timeout(const Duration(seconds: 10)),
      json: false,
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200) {
      throw Exception('No se pudieron cargar las notificaciones (${resp.statusCode})');
    }
    final data = jsonDecode(resp.body) as List? ?? [];
    return data.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        if (m['actor'] is Map) {
          final actorMap = Map<String, dynamic>.from(m['actor'] as Map);
          actorMap['avatar_url'] =
              _fixAvatar(actorMap['avatar_url']?.toString());
          m['actor'] = actorMap;
        }
        return NotificationModel.fromJson(m);
      }).toList();
  }

  static Future<int> getUnreadNotificationCount() async {
    try {
      final headers = await _authHeaders(json: false);
      final resp = await http
          .get(
            Uri.parse('$_base/api/notifications/unread-count'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 6));
      _checkUnauthorized(resp);
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        return int.tryParse(data['count']?.toString() ?? '0') ?? 0;
      }
    } catch (e) {
      debugPrint('[NotificationsApi] getUnreadNotificationCount error: $e');
    }
    return 0;
  }

  static Future<void> markNotificationAsRead(String notificationId) async {
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http.post(
            Uri.parse('$_base/api/notifications/$notificationId/read'),
            headers: headers,
          ).timeout(const Duration(seconds: 6)),
      json: false,
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200) {
      throw Exception('No se pudo marcar la notificación como leída (${resp.statusCode})');
    }
  }

  static Future<void> markAllNotificationsAsRead(String userId) async {
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http.post(
            Uri.parse('$_base/api/notifications/read-all'),
            headers: headers,
          ).timeout(const Duration(seconds: 10)),
      json: false,
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200) {
      throw Exception('No se pudieron marcar como leídas (${resp.statusCode})');
    }
  }

  static Future<void> deleteNotification(String notificationId) async {
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http.delete(
            Uri.parse('$_base/api/notifications/$notificationId'),
            headers: headers,
          ).timeout(const Duration(seconds: 10)),
      json: false,
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200 && resp.statusCode != 204) {
      throw Exception('No se pudo eliminar la notificación (${resp.statusCode})');
    }
  }
}

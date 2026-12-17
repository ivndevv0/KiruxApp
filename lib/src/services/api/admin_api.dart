import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/user/user_model.dart';
import 'api_client.dart';

class AdminApi {
  static String get _base => ApiClient.baseUrl;
  static Future<Map<String, String>> _authHeaders({bool json = true}) =>
      ApiClient.authHeaders(json: json);

  static String _fixAvatar(String? url) => ApiClient.fixMediaUrl(url);
  static void _checkUnauthorized(http.Response resp) =>
      ApiClient.checkUnauthorized(resp);
  static Future<void> invalidateProfileCache(
      String userId) async {}

  static Future<Map<String, dynamic>> getAdminStats() async {
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http
          .get(Uri.parse('$_base/api/admin/stats'), headers: headers)
          .timeout(const Duration(seconds: 10)),
      json: false,
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200) {
      throw Exception(
          'No se pudieron cargar las estadísticas (${resp.statusCode})');
    }
    return Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
  }

  static Future<Map<String, dynamic>> getAdminUsersPage({
    String query = '',
    String status = '',
    String role = '',
    int page = 1,
    int limit = 25,
  }) async {
    final params = <String, String>{
      if (query.trim().isNotEmpty) 'q': query.trim(),
      if (status.isNotEmpty && status != 'all') 'status': status,
      if (role.isNotEmpty && role != 'all') 'role': role,
      'page': page.toString(),
      'limit': limit.toString(),
    };
    final uri =
        Uri.parse('$_base/api/admin/users').replace(queryParameters: params);
    final resp = await ApiClient.authenticatedRequest(
      (headers) =>
          http.get(uri, headers: headers).timeout(const Duration(seconds: 10)),
      json: false,
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200) {
      throw Exception(
          'No se pudieron cargar los usuarios (${resp.statusCode})');
    }
    final decoded = jsonDecode(resp.body);
    final payload =
        decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    final List data =
        decoded is List ? decoded : (payload['users'] as List? ?? []);
    final users = data.map((j) {
      final m = Map<String, dynamic>.from(j as Map);
      m['avatar_url'] = _fixAvatar(m['avatar_url'] as String?);
      m['counts'] = {
        'posts': m['posts_count'] ?? 0,
        'followers': m['followers_count'] ?? 0,
        'following': m['following_count'] ?? 0,
      };
      return UserModel.fromJson(m);
    }).toList();
    return {
      'users': users,
      'total':
          int.tryParse('${payload['total'] ?? users.length}') ?? users.length,
      'page': int.tryParse('${payload['page'] ?? page}') ?? page,
      'limit': int.tryParse('${payload['limit'] ?? limit}') ?? limit,
      'totalPages': int.tryParse(
              '${payload['totalPages'] ?? ((users.length / limit).ceil())}') ??
          1,
    };
  }

  static Future<List<UserModel>> getAdminUsers({String query = ''}) async {
    final result = await getAdminUsersPage(query: query, limit: 100);
    return List<UserModel>.from(result['users'] as List);
  }

  static Future<List<Map<String, dynamic>>> getAdminPosts() async {
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http
          .get(Uri.parse('$_base/api/admin/posts'), headers: headers)
          .timeout(const Duration(seconds: 10)),
      json: false,
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200) {
      throw Exception(
          'No se pudieron cargar las publicaciones (${resp.statusCode})');
    }
    final decoded = jsonDecode(resp.body);
    final List raw = decoded is List
        ? decoded
        : ((decoded as Map<String, dynamic>)['posts'] as List? ?? []);
    return List<Map<String, dynamic>>.from(raw);
  }

  static Future<List<Map<String, dynamic>>> getAdminAnonymousPosts() async {
    try {
      final headers = await _authHeaders(json: false);
      final resp = await http
          .get(Uri.parse('$_base/api/admin/anonymous-posts'), headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);
        final List raw = decoded is List
            ? decoded
            : ((decoded as Map<String, dynamic>)['posts'] as List? ?? []);
        return List<Map<String, dynamic>>.from(raw);
      }

      final allAdminPosts = await getAdminPosts();
      return allAdminPosts.where((p) {
        final c = p['content']?.toString() ?? '';
        final isAnon = p['is_anonymous'] == true ||
            p['isAnonymous'] == true ||
            c.contains('[ANONYMOUS]');
        return isAnon;
      }).toList();
    } catch (e) {
      debugPrint('getAdminAnonymousPosts error: $e');
      return [];
    }
  }

  static Future<Map<String, int>> getPostLikeCounts(
          List<String> postIds) async =>
      {};
  static Future<Map<String, int>> getPostCommentCounts(
          List<String> postIds) async =>
      {};

  static Future<Map<String, dynamic>> getAuditLogsPage({
    String? action,
    String query = '',
    String? from,
    String? to,
    int page = 1,
    int limit = 60,
  }) async {
    final params = <String, String>{
      'limit': limit.toString(),
      'page': page.toString(),
      if (action != null && action.isNotEmpty && action != 'all')
        'action': action,
      if (query.trim().isNotEmpty) 'q': query.trim(),
      if (from != null && from.isNotEmpty) 'from': from,
      if (to != null && to.isNotEmpty) 'to': to,
    };
    final uri = Uri.parse('$_base/api/admin/audit-logs')
        .replace(queryParameters: params);
    final resp = await ApiClient.authenticatedRequest(
      (headers) =>
          http.get(uri, headers: headers).timeout(const Duration(seconds: 8)),
      json: false,
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200) {
      throw Exception(
          'No se pudieron cargar los registros (${resp.statusCode})');
    }
    final data = jsonDecode(resp.body);
    if (data is Map && data['logs'] is List) {
      final payload = Map<String, dynamic>.from(data);
      return {
        'logs': List<Map<String, dynamic>>.from((payload['logs'] as List)
            .map((item) => Map<String, dynamic>.from(item as Map))),
        'total': int.tryParse(
                '${payload['total'] ?? (payload['logs'] as List).length}') ??
            (payload['logs'] as List).length,
        'page': int.tryParse('${payload['page'] ?? page}') ?? page,
        'limit': int.tryParse('${payload['limit'] ?? limit}') ?? limit,
        'totalPages': int.tryParse('${payload['totalPages'] ?? 1}') ?? 1,
      };
    }
    throw const FormatException('El servidor devolvió registros inválidos.');
  }

  static Future<List<Map<String, dynamic>>> getAuditLogs(
          {String? action, int limit = 60}) async =>
      List<Map<String, dynamic>>.from(
          (await getAuditLogsPage(action: action, limit: limit))['logs']
              as List);

  static Future<void> logAuditEvent(
      {required String action,
      String? targetId,
      String? targetName,
      String? details}) async {
    try {
      final headers = await _authHeaders();
      await http
          .post(
            Uri.parse('$_base/api/admin/audit-logs'),
            headers: headers,
            body: jsonEncode({
              'action': action,
              'targetId': targetId,
              'targetName': targetName,
              'details': details,
            }),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  static Future<void> adminBanUser(String userId,
      {int hours = 24,
      String reason = 'Violación de normas',
      String? targetUsername}) async {
    final headers = await _authHeaders();
    await http
        .patch(
          Uri.parse('$_base/api/admin/users/$userId'),
          headers: headers,
          body: jsonEncode({'action': 'ban', 'hours': hours, 'reason': reason}),
        )
        .timeout(const Duration(seconds: 10));
    logAuditEvent(
        action: 'ban',
        targetId: userId,
        targetName: targetUsername,
        details: 'Baneo por $hours h: $reason');
  }

  static Future<void> adminUnbanUser(String userId,
      {String? targetUsername}) async {
    final headers = await _authHeaders();
    await http
        .patch(
          Uri.parse('$_base/api/admin/users/$userId'),
          headers: headers,
          body: jsonEncode({'action': 'unban'}),
        )
        .timeout(const Duration(seconds: 10));
    logAuditEvent(
        action: 'unban',
        targetId: userId,
        targetName: targetUsername,
        details: 'Desbaneado');
  }

  static Future<void> adminVerifyUser(String userId,
      {required bool value, String? targetUsername}) async {
    final headers = await _authHeaders();
    await http
        .patch(
          Uri.parse('$_base/api/admin/users/$userId'),
          headers: headers,
          body: jsonEncode(
              {'action': value ? 'verify' : 'unverify', 'value': value}),
        )
        .timeout(const Duration(seconds: 10));
    logAuditEvent(
        action: value ? 'verify' : 'unverify',
        targetId: userId,
        targetName: targetUsername,
        details: value ? 'Verificado' : 'Verificación retirada');
  }

  static Future<void> adminSetRole(String userId, {required bool isMod}) async {
    final headers = await _authHeaders();
    await http
        .patch(
          Uri.parse('$_base/api/admin/users/$userId'),
          headers: headers,
          body: jsonEncode({'action': 'set_role', 'isMod': isMod}),
        )
        .timeout(const Duration(seconds: 10));
  }

  static Future<void> adminSetStaffRole(String userId, StaffRole newRole,
      {String? targetUsername}) async {
    const slugMap = {
      StaffRole.owner: 'owner',
      StaffRole.dev: 'dev',
      StaffRole.admin: 'admin',
      StaffRole.mod: 'mod',
      StaffRole.betatester: 'betatester',
      StaffRole.none: 'user',
    };
    final roleSlug = slugMap[newRole] ?? 'user';
    final headers = await _authHeaders();
    final res = await http
        .patch(
          Uri.parse('$_base/api/admin/users/$userId'),
          headers: headers,
          body: jsonEncode({'action': 'set_staff_role', 'role': roleSlug}),
        )
        .timeout(const Duration(seconds: 10));
    if (res.statusCode >= 400) {
      String msg = 'Error ${res.statusCode}';
      try {
        final j = jsonDecode(res.body);
        if (j is Map && j['error'] != null) msg = j['error'].toString();
      } catch (_) {}
      throw Exception(msg);
    }
    await invalidateProfileCache(userId);
    if (targetUsername != null && targetUsername.isNotEmpty) {
      await invalidateProfileCache(targetUsername);
    }
    logAuditEvent(
        action: 'set_role',
        targetId: userId,
        targetName: targetUsername,
        details: 'Rol cambiado a $roleSlug');
  }

  static Future<void> adminToggleBetatester(String userId,
      {String? targetUsername}) async {
    final headers = await _authHeaders();
    final res = await http
        .patch(
          Uri.parse('$_base/api/admin/users/$userId'),
          headers: headers,
          body: jsonEncode({'action': 'toggle_betatester'}),
        )
        .timeout(const Duration(seconds: 10));
    if (res.statusCode >= 400) {
      String msg = 'Error ${res.statusCode}';
      try {
        final j = jsonDecode(res.body);
        if (j is Map && j['error'] != null) msg = j['error'].toString();
      } catch (_) {}
      throw Exception(msg);
    }
    await invalidateProfileCache(userId);
    if (targetUsername != null && targetUsername.isNotEmpty) {
      await invalidateProfileCache(targetUsername);
    }
    logAuditEvent(
        action: 'toggle_betatester',
        targetId: userId,
        targetName: targetUsername,
        details: 'Alternado rol betatester');
  }

  static Future<void> adminToggleSponsor(String userId,
      {String? targetUsername}) async {
    final headers = await _authHeaders();
    final res = await http
        .patch(
          Uri.parse('$_base/api/admin/users/$userId'),
          headers: headers,
          body: jsonEncode({'action': 'toggle_sponsor'}),
        )
        .timeout(const Duration(seconds: 10));

    if (res.statusCode >= 400) {
      String msg = 'Error ${res.statusCode}';
      try {
        final j = jsonDecode(res.body);
        if (j is Map && j['error'] != null) msg = j['error'].toString();
      } catch (_) {}
      throw Exception(msg);
    }
    await invalidateProfileCache(userId);
    if (targetUsername != null && targetUsername.isNotEmpty) {
      await invalidateProfileCache(targetUsername);
    }
    logAuditEvent(
      action: 'toggle_sponsor',
      targetId: userId,
      targetName: targetUsername,
      details: 'Alternado rol decorativo Patrocinador',
    );
  }

  static Future<void> adminSetRoleDetailed(String userId,
      {bool? isMod,
      bool? isAdmin,
      bool? isDev,
      bool? isCeo,
      bool? isVerified,
      String? role}) async {
    final headers = await _authHeaders();
    await http
        .patch(
          Uri.parse('$_base/api/admin/users/$userId'),
          headers: headers,
          body: jsonEncode({
            'action': 'set_role_detailed',
            if (isMod != null) 'isMod': isMod,
            if (isAdmin != null) 'isAdmin': isAdmin,
            if (isDev != null) 'isDev': isDev,
            if (isCeo != null) 'isCeo': isCeo,
            if (isVerified != null) 'isVerified': isVerified,
            if (role != null) 'role': role,
          }),
        )
        .timeout(const Duration(seconds: 10));
  }

  static Future<void> adminDeletePost(String postId,
      {String? postContent, String? authorUsername}) async {
    final headers = await _authHeaders(json: false);
    await http
        .delete(Uri.parse('$_base/api/posts/$postId'), headers: headers)
        .timeout(const Duration(seconds: 10));
  }

  static Future<Map<String, dynamic>> getAdminReportsPage({
    String status = 'pending',
    String type = '',
    String query = '',
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final headers = await _authHeaders(json: false);
      final params = <String, String>{
        'status': status,
        'page': page.toString(),
        'limit': limit.toString(),
        if (type.isNotEmpty && type != 'all') 'type': type,
        if (query.trim().isNotEmpty) 'q': query.trim(),
      };
      final uri = Uri.parse('$_base/api/admin/reports')
          .replace(queryParameters: params);
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) {
        throw Exception(
            'No se pudieron cargar los reportes (${resp.statusCode})');
      }
      final decoded = jsonDecode(resp.body);
      final payload =
          decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
      final List raw =
          decoded is List ? decoded : (payload['reports'] as List? ?? []);
      final list = List<Map<String, dynamic>>.from(
          raw.map((e) => Map<String, dynamic>.from(e as Map)));
      for (final row in list) {
        if (row['posts'] == null && row['post'] != null) {
          row['posts'] = row['post'];
        } else if (row['post'] == null && row['posts'] != null) {
          row['post'] = row['posts'];
        }
        if (row['profiles'] == null && row['reporter_profile'] != null) {
          row['profiles'] = row['reporter_profile'];
        }
        if (row['reporter'] == null && row['reporter_profile'] != null) {
          row['reporter'] = row['reporter_profile'];
        }
        if (row['reported_user'] == null &&
            row['reported_user_profile'] != null) {
          row['reported_user'] = row['reported_user_profile'];
        }
        if (row['resolver'] == null && row['resolver_profile'] != null) {
          row['resolver'] = row['resolver_profile'];
        }
      }
      return {
        'reports': list,
        'total':
            int.tryParse('${payload['total'] ?? list.length}') ?? list.length,
        'page': int.tryParse('${payload['page'] ?? page}') ?? page,
        'limit': int.tryParse('${payload['limit'] ?? limit}') ?? limit,
        'totalPages': int.tryParse('${payload['totalPages'] ?? 1}') ?? 1,
      };
    } catch (e) {
      debugPrint('getAdminReports error: $e');
      rethrow;
    }
  }

  static Future<List<Map<String, dynamic>>> getAdminReports(
          {String status = 'pending'}) async =>
      List<Map<String, dynamic>>.from(
          (await getAdminReportsPage(status: status))['reports'] as List);

  static Future<void> resolveReport(String reportId,
      [String status = 'resolved']) async {
    final headers = await _authHeaders();
    final body = jsonEncode({'status': status});
    try {
      final resp = await http
          .post(
            Uri.parse('$_base/api/admin/reports/$reportId/resolve'),
            headers: headers,
            body: jsonEncode({
              'action': status == 'dismissed' ? 'dismiss' : 'resolve',
              'status': status
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200 && resp.statusCode != 201) {
        await http
            .patch(
              Uri.parse('$_base/api/reports/$reportId'),
              headers: headers,
              body: body,
            )
            .timeout(const Duration(seconds: 10));
      }
    } catch (_) {
      try {
        await http
            .patch(
              Uri.parse('$_base/api/reports/$reportId'),
              headers: headers,
              body: body,
            )
            .timeout(const Duration(seconds: 10));
      } catch (e) {
        debugPrint('resolveReport error: $e');
      }
    }
  }

  static Future<void> adminResolveReportWithAction({
    required String reportId,
    required String action,
    String? status,
    String? reason,
    String? notifyMessage,
  }) async {
    final headers = await _authHeaders();
    final finalStatus =
        status ?? (action == 'dismiss' ? 'dismissed' : 'resolved');
    try {
      final resp = await http
          .post(
            Uri.parse('$_base/api/admin/reports/$reportId/resolve'),
            headers: headers,
            body: jsonEncode({
              'action': action,
              'status': finalStatus,
              if (reason != null) 'reason': reason,
              if (notifyMessage != null) 'notifyMessage': notifyMessage,
            }),
          )
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode != 200 && resp.statusCode != 201) {
        await http
            .patch(
              Uri.parse('$_base/api/reports/$reportId'),
              headers: headers,
              body: jsonEncode({'status': finalStatus}),
            )
            .timeout(const Duration(seconds: 8));
      }
    } catch (e) {
      debugPrint('adminResolveReportWithAction error: $e');
      try {
        await http
            .patch(
              Uri.parse('$_base/api/reports/$reportId'),
              headers: headers,
              body: jsonEncode({'status': finalStatus}),
            )
            .timeout(const Duration(seconds: 8));
      } catch (_) {}
    }
  }

  static Future<void> adminDeleteUser(String userId,
      {String? targetUsername}) async {
    final headers = await _authHeaders();
    await http
        .patch(
          Uri.parse('$_base/api/admin/users/$userId'),
          headers: headers,
          body: jsonEncode({'action': 'delete'}),
        )
        .timeout(const Duration(seconds: 10));
  }

  static Future<Map<String, dynamic>> broadcastMaintenanceNotification(
      String message,
      {bool sendEmail = false}) async {
    try {
      final headers = await _authHeaders();
      await http
          .post(
            Uri.parse('$_base/api/admin/settings'),
            headers: headers,
            body: jsonEncode({
              'maintenance': {'enabled': true, 'message': message}
            }),
          )
          .timeout(const Duration(seconds: 10));

      await http
          .post(
            Uri.parse('$_base/api/admin/notifications/broadcast'),
            headers: headers,
            body: jsonEncode({
              'type': 'maintenance',
              'title': '🔧 Kirux en Mantenimiento',
              'message': message,
            }),
          )
          .timeout(const Duration(seconds: 10))
          .catchError((_) => http.Response('', 500));

      if (sendEmail) {
        return await broadcastEmailAnnouncement(
          type: 'maintenance',
          title: 'Mantenimiento en Kirux',
          message: message,
        );
      }
      return {'success': true};
    } catch (e) {
      debugPrint('[ApiService] broadcastMaintenanceNotification error: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> broadcastEmailAnnouncement({
    required String type,
    String? title,
    String? subject,
    required String message,
    String? version,
    List<String>? changelog,
    String? apkUrl,
  }) async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .post(
            Uri.parse('$_base/api/admin/broadcast-email'),
            headers: headers,
            body: jsonEncode({
              'type': type,
              if (title != null) 'title': title,
              if (subject != null) 'subject': subject,
              'message': message,
              if (version != null) 'version': version,
              if (changelog != null) 'changelog': changelog,
              if (apkUrl != null) 'apkUrl': apkUrl,
            }),
          )
          .timeout(const Duration(seconds: 25));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return jsonDecode(resp.body) as Map<String, dynamic>;
      }
      return {'success': false, 'error': 'Error HTTP ${resp.statusCode}'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<void> adminPublishUpdate(String content,
      {String? version, int? build}) async {
    final headers = await _authHeaders();
    await http
        .post(
          Uri.parse('$_base/api/admin/updates'),
          headers: headers,
          body: jsonEncode({
            'content': content,
            if (version != null) 'version': version,
            if (build != null) 'build': build
          }),
        )
        .timeout(const Duration(seconds: 10));
  }

  static Future<void> adminBroadcastAnnouncement(
      {required String title, required String message}) async {
    await adminPublishUpdate('[$title] $message');
  }

  static Future<void> adminBroadcastSystemNotification(
      {required String type,
      required String title,
      required String message}) async {
    try {
      final headers = await _authHeaders();
      await http
          .post(
            Uri.parse('$_base/api/admin/notifications/broadcast'),
            headers: headers,
            body:
                jsonEncode({'type': type, 'title': title, 'message': message}),
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {}
    await adminPublishUpdate('[$type] $message');
  }

  static Future<List<Map<String, dynamic>>> getActiveAds() async {
    try {
      final resp = await http
          .get(Uri.parse('$_base/api/ads/active'))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body);
      List raw;
      if (data is List) {
        raw = data;
      } else if (data is Map<String, dynamic>) {
        raw = (data['ads'] as List?) ?? [];
      } else {
        raw = [];
      }
      return List<Map<String, dynamic>>.from(
          raw.map((e) => Map<String, dynamic>.from(e as Map)));
    } catch (e) {
      debugPrint('getActiveAds error: $e');
      return [];
    }
  }

  static Future<Map<String, dynamic>?> getAdsterraConfig() async {
    try {
      final resp = await http
          .get(Uri.parse('$_base/api/ads/feed?limit=1'))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is Map<String, dynamic> && data['adsterra'] is Map) {
          return Map<String, dynamic>.from(data['adsterra'] as Map);
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<void> registerAdImpression(String adId) async {
    if (adId.isEmpty) return;
    try {
      await http
          .post(Uri.parse('$_base/api/ads/campaigns/$adId/impression'))
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  static Future<void> registerAdClick(String adId) async {
    if (adId.isEmpty) return;
    try {
      await http
          .post(Uri.parse('$_base/api/ads/campaigns/$adId/click'))
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  static Future<List<Map<String, dynamic>>> getAdminAds() async {
    try {
      final headers = await _authHeaders(json: false);
      final resp = await http
          .get(Uri.parse('$_base/api/admin/ads'), headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body);
      List raw;
      if (data is List) {
        raw = data;
      } else if (data is Map<String, dynamic>) {
        raw = (data['ads'] as List?) ?? [];
      } else {
        raw = [];
      }
      return List<Map<String, dynamic>>.from(
          raw.map((e) => Map<String, dynamic>.from(e as Map)));
    } catch (e) {
      debugPrint('getAdminAds error: $e');
      return [];
    }
  }

  static Future<void> createAdminAd({
    required String title,
    required String content,
    String? imageUrl,
    String? targetUrl,
    String type = 'banner',
    int? daysDuration,
    bool sendNotification = true,
  }) async {
    try {
      final headers = await _authHeaders();
      final expiresAt = daysDuration != null
          ? DateTime.now()
              .add(Duration(days: daysDuration))
              .toUtc()
              .toIso8601String()
          : null;
      await http
          .post(
            Uri.parse('$_base/api/ads'),
            headers: headers,
            body: jsonEncode({
              'title': title,
              'content': content,
              'type': type,
              'sendNotification': sendNotification,
              if (imageUrl != null) 'imageUrl': imageUrl,
              if (targetUrl != null) 'targetUrl': targetUrl,
              if (expiresAt != null) 'expiresAt': expiresAt,
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('createAdminAd error: $e');
    }
  }

  static Future<void> toggleAdminAd(String adId, bool isActive) async {
    final headers = await _authHeaders();
    final resp = await http
        .patch(
          Uri.parse('$_base/api/ads/$adId'),
          headers: headers,
          body: jsonEncode({'is_active': isActive}),
        )
        .timeout(const Duration(seconds: 10));
    _checkUnauthorized(resp);
    if (resp.statusCode != 200 && resp.statusCode != 204) {
      String msg = 'Error al actualizar estado del anuncio';
      try {
        final data = jsonDecode(resp.body);
        if (data is Map && data['error'] != null) {
          msg = data['error'].toString();
        }
      } catch (_) {}
      throw Exception(msg);
    }
  }

  static Future<void> deleteAdminAd(String adId) async {
    final headers = await _authHeaders(json: false);
    final resp = await http
        .delete(Uri.parse('$_base/api/ads/$adId'), headers: headers)
        .timeout(const Duration(seconds: 10));
    _checkUnauthorized(resp);
    if (resp.statusCode != 200 && resp.statusCode != 204) {
      String msg = 'Error al eliminar anuncio';
      try {
        final data = jsonDecode(resp.body);
        if (data is Map && data['error'] != null) {
          msg = data['error'].toString();
        }
      } catch (_) {}
      throw Exception(msg);
    }
  }

  static const String _prefAdminSettings = 'kirux_admin_cached_settings';
  static const String _prefAppUpdateConfig = 'kirux_app_update_config';

  static Future<Map<String, dynamic>> getAdminSettings() async {
    try {
      final headers = await _authHeaders(json: false);
      final resp = await http
          .get(Uri.parse('$_base/api/admin/settings'), headers: headers)
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final data = Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
        if (data.isNotEmpty) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_prefAdminSettings, jsonEncode(data));
          return data;
        }
      }
    } catch (_) {}

    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(_prefAdminSettings);
      if (cached != null) {
        return Map<String, dynamic>.from(jsonDecode(cached) as Map);
      }
    } catch (_) {}

    return {};
  }

  static Future<Map<String, dynamic>> getMaintenanceStatus() async {
    try {
      final resp = await http
          .get(Uri.parse('$_base/api/public/maintenance?t=${DateTime.now().millisecondsSinceEpoch}'), headers: {'Cache-Control': 'no-cache'})
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final m = (data['maintenance'] is Map)
            ? Map<String, dynamic>.from(data['maintenance'] as Map)
            : data;
        if (m.containsKey('enabled')) {
          return {
            'enabled': (data['enabled'] ?? m['enabled']) == true,
            'message': (data['message'] ?? m['message'])?.toString() ?? '',
          };
        }
      }
    } catch (_) {}

    try {
      final resp = await http
          .get(Uri.parse('$_base/api/public/modules'))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        if (data.containsKey('maintenance')) {
          final m = data['maintenance'];
          if (m is Map) return Map<String, dynamic>.from(m);
        }
      }
    } catch (_) {}

    throw Exception('No se pudo comprobar el estado de mantenimiento.');
  }

  static Future<void> saveAdminSettings(Map<String, dynamic> settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefAdminSettings, jsonEncode(settings));
    } catch (_) {}

    final headers = await _authHeaders();
    final resp = await http
        .post(
          Uri.parse('$_base/api/admin/settings'),
          headers: headers,
          body: jsonEncode(settings),
        )
        .timeout(const Duration(seconds: 10));

    if (resp.statusCode != 200) {
      throw Exception(
          'Error al guardar en el servidor (${resp.statusCode}): ${resp.body}');
    }

    logAuditEvent(
        action: 'config_update',
        details: 'Configuración administrativa actualizada');
  }

  static Future<Map<String, dynamic>> getEnabledModules() async {
    try {
      final resp = await http
          .get(Uri.parse('$_base/api/public/modules'))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        return Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
      }
    } catch (_) {}

    return {};
  }

  static Future<Map<String, dynamic>> getAppUpdateConfig({bool? isBeta}) async {
    bool checkBeta = isBeta ?? false;
    if (isBeta == null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final rawUser = prefs.getString('kirux_user');
        if (rawUser != null) {
          final u = jsonDecode(rawUser);
          final role = (u?['role'] ?? '').toString().toLowerCase().trim();
          checkBeta = u?['is_betatester'] == true ||
              role == 'betatester' ||
              role == 'tester' ||
              u?['is_ceo'] == true ||
              u?['is_dev'] == true ||
              u?['is_admin'] == true ||
              role == 'owner' ||
              role == 'ceo' ||
              role == 'dev' ||
              role == 'admin';
        }
      } catch (_) {}
    }

    final String fileEndpoint = checkBeta ? 'beta.json' : 'latest.json';
    final String apiEndpoint =
        checkBeta ? 'api/updates/beta' : 'api/updates/latest';

    try {
      final resp = await http
          .get(Uri.parse('$_base/$apiEndpoint'))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is Map<String, dynamic> && data.isNotEmpty) {
          final payload = data.containsKey('latest') &&
                  data['latest'] is Map<String, dynamic>
              ? data['latest'] as Map<String, dynamic>
              : data;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_prefAppUpdateConfig, jsonEncode(payload));
          return payload;
        }
      }
    } catch (_) {}

    try {
      final resp = await http
          .get(Uri.parse('$_base/$fileEndpoint'))
          .timeout(const Duration(seconds: 4));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data is Map<String, dynamic> && data.isNotEmpty) {
          final payload = data.containsKey('latest') &&
                  data['latest'] is Map<String, dynamic>
              ? data['latest'] as Map<String, dynamic>
              : data;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_prefAppUpdateConfig, jsonEncode(payload));
          return payload;
        }
      }
    } catch (_) {}

    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(_prefAppUpdateConfig);
      if (cached != null) {
        return Map<String, dynamic>.from(jsonDecode(cached) as Map);
      }
    } catch (_) {}

    return {
      'force_update_alert': false,
      'version': '0.3.14',
      'version_code': 134,
      'title': 'Kirux v0.3.14 (Build 134)',
      'changelog': ['Nuevas mejoras de rendimiento y estabilidad.'],
      'mandatory': false,
      'apk_url': 'https://updates.kirux.eu/kirux/releases/Kirux-Android.apk',
      'discord_url': 'https://discord.gg/K8FQrFj7mK',
    };
  }

  static Future<void> saveAppUpdateConfig(Map<String, dynamic> config) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefAppUpdateConfig, jsonEncode(config));
    } catch (_) {}

    try {
      final headers = await _authHeaders();
      await http
          .post(
            Uri.parse('$_base/api/admin/updates'),
            headers: headers,
            body: jsonEncode(config),
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {}
  }

  static Future<bool> adminForceUserPasswordReset(String userId) async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .post(
            Uri.parse('$_base/api/admin/users/$userId/force-password-reset'),
            headers: headers,
            body: jsonEncode({'userId': userId}),
          )
          .timeout(const Duration(seconds: 10));
      return resp.statusCode == 200;
    } catch (e) {
      if (kDebugMode) debugPrint('adminForceUserPasswordReset error: $e');
      return false;
    }
  }

  static Future<Map<String, dynamic>> setMaintenanceMode(
    bool enabled,
    String message, {
    String? scheduledStart,
    String? scheduledEnd,
  }) async {
    final trimmedMessage = message.trim();
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http
          .post(
            Uri.parse('$_base/api/admin/maintenance'),
            headers: headers,
            body: jsonEncode({
              'enabled': enabled,
              'message': trimmedMessage,
              if (scheduledStart != null) 'scheduledStart': scheduledStart,
              if (scheduledEnd != null) 'scheduledEnd': scheduledEnd,
            }),
          )
          .timeout(const Duration(seconds: 12)),
    );
    _checkUnauthorized(resp);

    if (resp.statusCode == 404 || resp.statusCode == 405) {
      final fallbackResp = await ApiClient.authenticatedRequest(
        (headers) => http
            .post(
              Uri.parse('$_base/api/admin/settings'),
              headers: headers,
              body: jsonEncode({
                'maintenance': {
                  'enabled': enabled,
                  'message': trimmedMessage,
                },
              }),
            )
            .timeout(const Duration(seconds: 12)),
      );
      _checkUnauthorized(fallbackResp);
      if (fallbackResp.statusCode < 200 || fallbackResp.statusCode >= 300) {
        String err =
            'Error al actualizar mantenimiento (${fallbackResp.statusCode})';
        try {
          final parsed = jsonDecode(fallbackResp.body);
          if (parsed is Map && parsed['error'] != null) {
            err = parsed['error'].toString();
          }
        } catch (_) {}
        throw Exception(err);
      }
      logAuditEvent(
        action: 'maintenance_update',
        details: enabled
            ? 'Mantenimiento activado: $trimmedMessage'
            : 'Mantenimiento desactivado',
      );
      return {'success': true, 'enabled': enabled, 'message': trimmedMessage};
    }

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      String err = 'Error al actualizar mantenimiento (${resp.statusCode})';
      try {
        final parsed = jsonDecode(resp.body);
        if (parsed is Map && parsed['error'] != null) {
          err = parsed['error'].toString();
        }
      } catch (_) {}
      throw Exception(err);
    }

    logAuditEvent(
      action: 'maintenance_update',
      details: enabled
          ? 'Mantenimiento activado: $trimmedMessage'
          : 'Mantenimiento desactivado',
    );
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return {'success': true, 'enabled': enabled, 'message': trimmedMessage};
  }

  static Future<Map<String, dynamic>> grantEmeralds({
    required String identifier,
    required int amount,
    String? reason,
  }) async {
    final cleanId = identifier.trim();
    if (cleanId.isEmpty) {
      throw Exception('Debes indicar un @usuario o ID válido');
    }
    if (amount == 0) {
      throw Exception('La cantidad de esmeraldas debe ser distinta de 0');
    }
    final cleanReason = reason?.trim();
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http
          .post(
            Uri.parse('$_base/api/admin/emeralds/grant'),
            headers: headers,
            body: jsonEncode({
              'identifier': cleanId,
              'amount': amount,
              if (cleanReason != null && cleanReason.isNotEmpty)
                'reason': cleanReason,
            }),
          )
          .timeout(const Duration(seconds: 15)),
    );
    _checkUnauthorized(resp);
    Map<String, dynamic> data = <String, dynamic>{};
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map) data = Map<String, dynamic>.from(decoded);
    } catch (_) {}
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final err = data['error']?.toString() ??
          data['message']?.toString() ??
          'No se pudieron aplicar esmeraldas (${resp.statusCode})';
      throw Exception(err);
    }
    logAuditEvent(
      action: 'grant_emeralds',
      targetName: cleanId,
      details: 'Esmeraldas: $amount${cleanReason != null && cleanReason.isNotEmpty ? ' ($cleanReason)' : ''}',
    );
    return data.isNotEmpty ? data : {'success': true, 'amount': amount};
  }

  static Future<Map<String, dynamic>> sendAdminEmail({
    required String mode,
    String? from,
    String? to,
    required String subject,
    required String message,
  }) async {
    final cleanSubject = subject.trim();
    final cleanMessage = message.trim();
    final cleanTo = to?.trim();
    final cleanFrom = from?.trim();
    if (cleanSubject.isEmpty) {
      throw Exception('El asunto es obligatorio');
    }
    if (cleanMessage.isEmpty) {
      throw Exception('El mensaje es obligatorio');
    }
    if (mode != 'all' && (cleanTo == null || cleanTo.isEmpty)) {
      throw Exception('Debes indicar un destinatario (@usuario o correo)');
    }
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http
          .post(
            Uri.parse('$_base/api/admin/send-email'),
            headers: headers,
            body: jsonEncode({
              'mode': mode,
              if (cleanFrom != null && cleanFrom.isNotEmpty) 'from': cleanFrom,
              if (cleanTo != null && cleanTo.isNotEmpty) 'to': cleanTo,
              'subject': cleanSubject,
              'message': cleanMessage,
            }),
          )
          .timeout(const Duration(seconds: 30)),
    );
    _checkUnauthorized(resp);
    Map<String, dynamic> data = <String, dynamic>{};
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map) data = Map<String, dynamic>.from(decoded);
    } catch (_) {}
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final err = data['error']?.toString() ??
          data['message']?.toString() ??
          'No se pudo enviar el correo (${resp.statusCode})';
      throw Exception(err);
    }
    logAuditEvent(
      action: 'send_admin_email',
      targetName: mode == 'all' ? 'ALL_USERS' : cleanTo,
      details: 'Asunto: $cleanSubject',
    );
    return data.isNotEmpty ? data : {'success': true};
  }

  static Future<Map<String, dynamic>> adminForceAllUsersPasswordReset({
    String reason = 'Auditoría y política de seguridad obligatoria',
    bool notifyUsers = true,
  }) async {
    try {
      final headers = await _authHeaders();
      final nowIso = DateTime.now().toUtc().toIso8601String();
      await http
          .post(
            Uri.parse('$_base/api/admin/security/force-password-reset-all'),
            headers: headers,
            body: jsonEncode({
              'reason': reason,
              'timestamp': nowIso,
              'notifyUsers': notifyUsers
            }),
          )
          .timeout(const Duration(seconds: 10));
      return {'success': true};
    } catch (e) {
      if (kDebugMode) debugPrint('adminForceAllUsersPasswordReset error: $e');
      return {'success': false, 'error': e.toString()};
    }
  }
}

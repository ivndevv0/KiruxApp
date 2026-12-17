import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_client.dart';

class ModerationApi {
  static dynamic _decodeBody(String rawBody) {
    final trimmed = rawBody.trim();
    if (trimmed.isEmpty) return <String, dynamic>{};
    if (trimmed.startsWith('<') ||
        trimmed.toLowerCase().startsWith('<!doctype')) {
      return null;
    }
    try {
      return jsonDecode(trimmed);
    } catch (_) {
      return null;
    }
  }

  static Future<dynamic> _request(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
    String? fallbackPath,
  }) async {
    Future<http.Response> send(String targetPath) {
      return ApiClient.authenticatedRequest((headers) async {
        final request = http.Request(
            method, Uri.parse('${ApiClient.baseUrl}/api$targetPath'));
        request.headers.addAll(headers);
        if (body != null) request.body = jsonEncode(body);
        return http.Response.fromStream(
            await request.send().timeout(const Duration(seconds: 20)));
      });
    }

    var response = await send(path);
    ApiClient.checkUnauthorized(response);
    var data = _decodeBody(response.body);

    if ((response.statusCode == 404 || data == null) &&
        fallbackPath != null &&
        fallbackPath != path) {
      response = await send(fallbackPath);
      ApiClient.checkUnauthorized(response);
      data = _decodeBody(response.body);
    }

    if (data == null) {
      throw Exception(
          'El servidor devolvió una respuesta no válida (HTTP ${response.statusCode}).');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(data is Map
          ? data['error'] ?? 'No se pudo completar la solicitud.'
          : 'Error del servidor.');
    }
    return data;
  }

  static Future<List<Map<String, dynamic>>> pending(bool verification) async {
    final data = await _request(
      verification
          ? '/admin/verification-requests?status=pending'
          : '/ads/admin/campaigns',
      fallbackPath: verification ? null : '/admin/ads/campaigns',
    );
    final list = data is List
        ? data
        : (data is Map
            ? (data[verification ? 'requests' : 'campaigns'] ?? const [])
            : const []);
    return List<Map<String, dynamic>>.from(
            (list as List).map((e) => Map<String, dynamic>.from(e as Map)))
        .where((item) =>
            item['status'] == 'pending' || item['status'] == 'pending_review')
        .toList();
  }

  static Future<void> review(
      bool verification, String id, bool approve, String reason) async {
    final encoded = Uri.encodeComponent(id);
    await _request(
      verification
          ? '/admin/verification-requests/$encoded'
          : '/ads/admin/campaigns/$encoded/review',
      fallbackPath: verification ? null : '/admin/ads/campaigns/$encoded/review',
      method: verification ? 'PATCH' : 'PUT',
      body: {
        'action': approve ? 'approve' : 'reject',
        'status': approve ? 'approved' : 'rejected',
        'adminNote': reason,
        'rejection_reason': reason,
      },
    );
  }
}

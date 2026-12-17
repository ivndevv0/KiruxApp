import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_client.dart';

class ModerationApi {
  static Future<dynamic> _request(String path,
      {String method = 'GET', Map<String, dynamic>? body}) async {
    final response = await ApiClient.authenticatedRequest((headers) async {
      final request =
          http.Request(method, Uri.parse('${ApiClient.baseUrl}/api$path'));
      request.headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      return http.Response.fromStream(
          await request.send().timeout(const Duration(seconds: 20)));
    });
    ApiClient.checkUnauthorized(response);
    final data = jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(data is Map
          ? data['error'] ?? 'No se pudo completar la solicitud.'
          : 'Error del servidor.');
    }
    return data;
  }

  static Future<List<Map<String, dynamic>>> pending(bool verification) async {
    final data = await _request(verification
        ? '/admin/verification-requests?status=pending'
        : '/ads/admin/campaigns');
    final list = data is List
        ? data
        : (data[verification ? 'requests' : 'campaigns'] ?? []);
    return List<Map<String, dynamic>>.from(list)
        .where((item) =>
            item['status'] == 'pending' || item['status'] == 'pending_review')
        .toList();
  }

  static Future<void> review(
      bool verification, String id, bool approve, String reason) async {
    await _request(
        verification
            ? '/admin/verification-requests/${Uri.encodeComponent(id)}'
            : '/ads/admin/campaigns/${Uri.encodeComponent(id)}/review',
        method: verification ? 'PATCH' : 'PUT',
        body: {
          'action': approve ? 'approve' : 'reject',
          'status': approve ? 'approved' : 'rejected',
          'adminNote': reason,
          'rejection_reason': reason,
        });
  }
}

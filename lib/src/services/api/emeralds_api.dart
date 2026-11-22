import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_client.dart';

class EmeraldsApi {
  static String get _base => ApiClient.baseUrl;

  static Map<String, dynamic> _asMap(dynamic value) => value is Map
      ? Map<String, dynamic>.from(value)
      : <String, dynamic>{};

  static String _error(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['error'] != null) {
        return decoded['error'].toString();
      }
    } catch (_) {}
    return 'Error de conexión (${response.statusCode})';
  }

  static Future<dynamic> _authenticated(
    String method,
    Uri uri, {
    Map<String, dynamic>? body,
  }) async {
    final response = await ApiClient.authenticatedRequest((headers) {
      if (method == 'GET') return http.get(uri, headers: headers);
      final encoded = jsonEncode(body ?? const <String, dynamic>{});
      if (method == 'POST') {
        return http.post(uri, headers: headers, body: encoded);
      }
      return http.put(uri, headers: headers, body: encoded);
    }, json: true).timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_error(response));
    }
    if (response.body.trim().isEmpty) return <String, dynamic>{};
    return jsonDecode(response.body);
  }

  static Future<List<Map<String, dynamic>>> getCatalog() async {
    final response = await http
        .get(Uri.parse('$_base/api/shop/emeralds/catalog'),
            headers: await ApiClient.authHeaders(json: false))
        .timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_error(response));
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! List) return const [];
    return decoded.map(_asMap).toList(growable: false);
  }

  static Future<Map<String, dynamic>> getMine() async =>
      _asMap(await _authenticated('GET', Uri.parse('$_base/api/shop/emeralds/me')));

  static Future<Map<String, dynamic>> getProfile(String userId) async => _asMap(
        await _authenticated(
          'GET',
          Uri.parse('$_base/api/shop/emeralds/profile/${Uri.encodeComponent(userId)}'),
        ),
      );

  static Future<Map<String, dynamic>> purchase(String itemId) async => _asMap(
        await _authenticated(
          'POST',
          Uri.parse('$_base/api/shop/emeralds/items/${Uri.encodeComponent(itemId)}/purchase'),
        ),
      );

  static Future<Map<String, dynamic>> saveProfile(
    Map<String, dynamic> customization,
  ) async => _asMap(
        await _authenticated(
          'PUT',
          Uri.parse('$_base/api/shop/emeralds/profile'),
          body: customization,
        ),
      );
}

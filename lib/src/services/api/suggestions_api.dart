import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/suggestion_model.dart';
import 'api_client.dart';

class SuggestionsApi {
  SuggestionsApi._();

  static String get _base => ApiClient.baseUrl;
  static Future<String?> get currentUserId => ApiClient.currentUserId;

  static Future<SuggestionsPage> list({
    String sort = 'top',
    int offset = 0,
    int limit = 20,
  }) async {
    final uri = Uri.parse('$_base/api/suggestions').replace(
      queryParameters: {
        'sort': sort == 'recent' ? 'recent' : 'top',
        'offset': '$offset',
        'limit': '$limit',
      },
    );
    final response = await ApiClient.authenticatedRequest(
      (headers) => http.get(uri, headers: headers),
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) throw _error(response);

    final body = jsonDecode(response.body);
    final map = body is Map ? Map<String, dynamic>.from(body) : const {};
    final rows = map['suggestions'];
    final suggestions = rows is List
        ? rows
            .whereType<Map>()
            .map((item) =>
                SuggestionModel.fromJson(Map<String, dynamic>.from(item)))
            .toList(growable: false)
        : const <SuggestionModel>[];
    return SuggestionsPage(
      suggestions: suggestions,
      hasMore: map['hasMore'] == true || map['has_more'] == true,
    );
  }

  static Future<SuggestionModel> create({
    required String title,
    required String description,
  }) async {
    final response = await ApiClient.authenticatedRequest(
      (headers) => http.post(
        Uri.parse('$_base/api/suggestions'),
        headers: headers,
        body: jsonEncode({'title': title, 'description': description}),
      ),
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode != 201 && response.statusCode != 200) {
      throw _error(response);
    }
    final body = jsonDecode(response.body);
    final payload = body is Map ? body['suggestion'] ?? body : body;
    if (payload is! Map) throw Exception('Respuesta inválida del servidor.');
    return SuggestionModel.fromJson(Map<String, dynamic>.from(payload));
  }

  static Future<void> setVote(String suggestionId,
      {required bool voted}) async {
    final uri = Uri.parse(
        '$_base/api/suggestions/${Uri.encodeComponent(suggestionId)}/vote');
    final response = await ApiClient.authenticatedRequest((headers) => voted
            ? http.delete(uri, headers: headers)
            : http.post(uri, headers: headers))
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) throw _error(response);
  }

  static Exception _error(http.Response response) {
    try {
      final body = jsonDecode(response.body);
      if (body is Map) {
        final message = body['error'] ?? body['message'];
        if (message is String && message.trim().isNotEmpty) {
          return Exception(message.trim());
        }
      }
    } catch (_) {}
    return Exception(
        'No se pudo completar la solicitud (${response.statusCode}).');
  }
}

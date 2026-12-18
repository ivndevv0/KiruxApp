import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../config/app_config.dart';
import 'api_client.dart';

class KrixService {
  static Future<String> chat(
    String text, {
    String? context,
    List<Map<String, String>> history = const [],
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) {
      throw Exception('El mensaje no puede estar vacío.');
    }

    final uri = Uri.parse('${AppConfig.backendUrl}/api/krix/chat');
    final cleanContext = context?.trim();
    final fullText = (cleanContext != null && cleanContext.isNotEmpty)
        ? '$cleanText\n\nContexto:\n$cleanContext'
        : cleanText;

    final headers = await ApiClient.authHeaders();
    final resp = await http
        .post(
          uri,
          headers: {...headers, 'Content-Type': 'application/json'},
          body: jsonEncode({'text': fullText, 'history': history}),
        )
        .timeout(const Duration(seconds: 120));

    if (resp.statusCode != 200) {
      throw Exception('Krix no pudo responder (${resp.statusCode}).');
    }

    final decoded = jsonDecode(resp.body);
    if (decoded is Map<String, dynamic>) {
      return (decoded['reply'] ?? '').toString().trim();
    }
    return '';
  }
}

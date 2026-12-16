import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../config/app_config.dart';

class KrixService {
  static Future<String> chat(String text, {String? context}) async {
    final uri = Uri.parse('${AppConfig.backendUrl}/api/krix/chat');
    final fullText = context != null && context.trim().isNotEmpty
        ? '$text\n\nContexto: $context'
        : text;
    final resp = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'text': fullText}),
    ).timeout(const Duration(seconds: 120));
    if (resp.statusCode != 200) {
      throw Exception('Krix error ${resp.statusCode}: ${resp.body}');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return (data['reply'] ?? '').toString();
  }
}
PY
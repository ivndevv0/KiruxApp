import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class KrixConversationStore {
  static String _key(String owner) => 'kirux_krix_chat_v1_$owner';

  static Future<List<Map<String, dynamic>>> load(String owner) async {
    if (owner.isEmpty) return [];
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(owner));
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .where((m) => m['text'] is String && m['isUser'] is bool)
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(
      String owner, List<Map<String, dynamic>> messages) async {
    if (owner.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final start = messages.length > 100 ? messages.length - 100 : 0;
    await prefs.setString(_key(owner), jsonEncode(messages.sublist(start)));
  }
}

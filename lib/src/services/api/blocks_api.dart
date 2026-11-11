import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../models/user/user_model.dart';
import 'api_client.dart';

class BlocksApi {
  static Future<bool> blockUser(String targetUserId) async {
    try {
      final uri = Uri.parse('${ApiClient.baseUrl}/api/users/$targetUserId/block');
      final headers = await ApiClient.authHeaders();
      final resp = await http.post(uri, headers: headers).timeout(const Duration(seconds: 15));
      ApiClient.checkUnauthorized(resp);
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> unblockUser(String targetUserId) async {
    try {
      final uri = Uri.parse('${ApiClient.baseUrl}/api/users/$targetUserId/block');
      final headers = await ApiClient.authHeaders();
      final resp = await http.delete(uri, headers: headers).timeout(const Duration(seconds: 15));
      ApiClient.checkUnauthorized(resp);
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<List<UserModel>> getBlockedUsers() async {
    try {
      final uri = Uri.parse('${ApiClient.baseUrl}/api/users/me/blocks');
      final headers = await ApiClient.authHeaders();
      final resp = await http.get(uri, headers: headers).timeout(const Duration(seconds: 15));
      ApiClient.checkUnauthorized(resp);
      if (resp.statusCode != 200) return [];
      final decoded = jsonDecode(resp.body);
      if (decoded is List) {
        return decoded
            .map((j) => UserModel.fromJson(Map<String, dynamic>.from(j as Map)))
            .toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }
}

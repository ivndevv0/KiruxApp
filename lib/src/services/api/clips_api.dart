import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../../models/post/clip_model.dart';
import 'api_client.dart';
import 'api_service.dart';

class ClipsPage {
  final List<ClipModel> clips;
  final String? next;
  ClipsPage(this.clips, this.next);
}

class ClipsApi {
  static Future<ClipsPage> feed({
    String? before,
    String? postId,
    String? userId,
    Iterable<String>? seen,
    int limit = 12,
  }) async {
    final seenList = seen == null
        ? const <String>[]
        : seen.where((id) => id.trim().isNotEmpty).take(80).toList();
    final uri =
        Uri.parse('${ApiClient.baseUrl}/api/clips').replace(queryParameters: {
      'limit': '$limit',
      if (before != null && before.isNotEmpty) 'before': before,
      if (postId != null && postId.isNotEmpty) 'postId': postId,
      if (userId != null && userId.isNotEmpty) 'userId': userId,
      if (seenList.isNotEmpty) 'seen': seenList.join(','),
    });
    final response = await ApiClient.authenticatedRequest((headers) =>
        http.get(uri, headers: headers).timeout(const Duration(seconds: 20)));
    ApiClient.checkUnauthorized(response);
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(data['error'] ?? 'No se pudieron cargar los clips.');
    }
    return ClipsPage(
      (data['clips'] as List? ?? const [])
          .map((j) => ClipModel.fromJson(Map<String, dynamic>.from(j as Map)))
          .where((clip) => clip.videoUrl.isNotEmpty)
          .toList(),
      data['next'] as String?,
    );
  }

  static Future<List<Map<String, dynamic>>> searchMusic({
    String query = '',
  }) async {
    final trimmed = query.trim();
    final uri = Uri.parse('${ApiClient.baseUrl}/api/clips/music').replace(
      queryParameters: trimmed.isEmpty ? null : {'q': trimmed},
    );
    final response = await ApiClient.authenticatedRequest((headers) =>
        http.get(uri, headers: headers).timeout(const Duration(seconds: 15)));
    ApiClient.checkUnauthorized(response);
    if (response.statusCode != 200) {
      throw Exception('No se pudo cargar la música.');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final raw = data['tracks'] as List? ?? const [];
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  static Future<void> publish(
      XFile file, ClipEdit edit, String caption, String requestId) async {
    final owner = await ApiClient.currentUserId;
    final url = await ApiService.uploadVideo(file, throwOnError: true);
    if (url == null || url.isEmpty) {
      throw Exception('No se pudo subir el vídeo.');
    }
    if (owner != await ApiClient.currentUserId) {
      throw StateError('La cuenta ha cambiado.');
    }
    final response = await ApiClient.authenticatedRequest((headers) => http
        .post(Uri.parse('${ApiClient.baseUrl}/api/clips'),
            headers: headers,
            body: jsonEncode({
              'videoUrl': url,
              'caption': caption,
              'edit': edit.toJson(),
              'requestId': requestId,
            }))
        .timeout(const Duration(seconds: 30)));
    ApiClient.checkUnauthorized(response);
    if (response.statusCode != 200 && response.statusCode != 201) {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'No se pudo publicar el clip.');
    }
  }
}

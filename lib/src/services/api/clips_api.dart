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
    String? history,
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
      if (history != null) 'history': history,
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

  static Future<String> publish(
    XFile file,
    ClipEdit edit,
    String caption,
    String requestId, {
    XFile? coverFile,
    void Function(double progress)? onProgress,
  }) async {
    final owner = await ApiClient.currentUserId;
    onProgress?.call(0.03);

    if (coverFile != null) {
      final uploadedCover = await ApiService.uploadImage(
        coverFile,
        throwOnError: true,
        onSendProgress: (sent, total) {
          if (total > 0) {
            onProgress?.call(0.03 + (sent / total).clamp(0.0, 1.0) * 0.12);
          }
        },
      );
      if (uploadedCover != null && uploadedCover.isNotEmpty) {
        edit.coverUrl = uploadedCover;
      }
    }

    final videoStart = coverFile != null ? 0.15 : 0.05;
    final videoSpan = coverFile != null ? 0.77 : 0.87;
    onProgress?.call(videoStart);

    final url = await ApiService.uploadVideo(
      file,
      throwOnError: true,
      onSendProgress: (sent, total) {
        if (total > 0) {
          onProgress?.call(
            videoStart + (sent / total).clamp(0.0, 1.0) * videoSpan,
          );
        }
      },
    );
    if (url == null || url.isEmpty) {
      throw Exception('No se pudo subir el vídeo.');
    }
    if (owner != await ApiClient.currentUserId) {
      throw StateError('La cuenta ha cambiado.');
    }

    onProgress?.call(0.94);
    final response = await ApiClient.authenticatedRequest((headers) => http
        .post(Uri.parse('${ApiClient.baseUrl}/api/clips'),
            headers: headers,
            body: jsonEncode({
              'videoUrl': url,
              'caption': caption,
              'title': edit.title,
              'hashtags': edit.hashtags,
              'coverUrl': edit.coverUrl,
              'edit': edit.toJson(),
              'requestId': requestId,
            }))
        .timeout(const Duration(seconds: 30)));
    ApiClient.checkUnauthorized(response);
    final data = jsonDecode(response.body);
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(data is Map
          ? data['error'] ?? 'No se pudo publicar el clip.'
          : 'No se pudo publicar el clip.');
    }
    onProgress?.call(1.0);
    return data is Map ? '${data['id'] ?? ''}' : '';
  }
}

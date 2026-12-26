import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart' as dio;
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/post/post_model.dart';
import '../../models/user/user_model.dart';
import '../../models/post/comment_model.dart';
import '../../models/notifications/notification_model.dart';
import '../../models/badges/badge_model.dart';
import '../../models/chat/conversation_model.dart';
import '../../models/community/community_model.dart';
import '../../models/post/poll_model.dart';
import '../../config/app_config.dart';
import '../auth/auth_service.dart';
import '../offline/pending_post.dart';
import 'api_client.dart';
import 'blocks_api.dart';
import 'chat_api.dart';
import 'communities_api.dart';
import 'stickers_api.dart';
import 'users_api.dart';
import 'admin_api.dart';

class MediaUploadException implements Exception {
  final String message;

  const MediaUploadException(this.message);

  @override
  String toString() => message;
}

String? _uploadExtensionFromPrefix(Uint8List bytes) {
  bool matchesAt(int offset, String value) =>
      bytes.length >= offset + value.length &&
      String.fromCharCodes(bytes.sublist(offset, offset + value.length)) ==
          value;

  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4e &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0d &&
      bytes[5] == 0x0a &&
      bytes[6] == 0x1a &&
      bytes[7] == 0x0a) {
    return '.png';
  }
  if (bytes.length >= 3 &&
      bytes[0] == 0xff &&
      bytes[1] == 0xd8 &&
      bytes[2] == 0xff) {
    return '.jpg';
  }
  if (bytes.length >= 12 && matchesAt(0, 'RIFF') && matchesAt(8, 'WEBP')) {
    return '.webp';
  }
  if (bytes.length >= 6 && (matchesAt(0, 'GIF87a') || matchesAt(0, 'GIF89a'))) {
    return '.gif';
  }
  if (bytes.length >= 12 && matchesAt(4, 'ftyp')) {
    final brand = String.fromCharCodes(bytes.sublist(8, 12));
    if ({'heic', 'heix', 'hevc', 'hevx', 'mif1', 'msf1'}.contains(brand)) {
      return '.heic';
    }
    if (brand == 'avif' || brand == 'avis') return '.avif';
    if (brand.startsWith('qt')) return '.mov';
    if (brand.startsWith('M4A')) return '.m4a';
    return '.mp4';
  }
  if (bytes.length >= 4 &&
      bytes[0] == 0x1a &&
      bytes[1] == 0x45 &&
      bytes[2] == 0xdf &&
      bytes[3] == 0xa3) {
    return '.webm';
  }
  if (bytes.length >= 4 && matchesAt(0, 'OggS')) return '.ogg';
  if (bytes.length >= 12 && matchesAt(0, 'RIFF') && matchesAt(8, 'WAVE')) {
    return '.wav';
  }
  if (bytes.length >= 3 && matchesAt(0, 'ID3')) return '.mp3';
  if (bytes.length >= 2 && bytes[0] == 0xff && (bytes[1] & 0xe0) == 0xe0) {
    return '.mp3';
  }
  if (bytes.length >= 2 && bytes[0] == 0xff && (bytes[1] & 0xf6) == 0xf0) {
    return '.aac';
  }
  if (bytes.length >= 4 &&
      bytes[0] == 0x50 &&
      bytes[1] == 0x4b &&
      bytes[2] == 0x03 &&
      bytes[3] == 0x04) {
    return '.apk';
  }
  return null;
}

String _replaceUploadExtension(String fileName, String extension) {
  final normalized = fileName.replaceAll('\\', '/');
  final slash = normalized.lastIndexOf('/');
  final filePart = normalized.substring(slash + 1);
  final dot = filePart.lastIndexOf('.');
  final stem = dot > 0 ? filePart.substring(0, dot) : filePart;
  return '${stem.isEmpty ? DateTime.now().millisecondsSinceEpoch : stem}$extension';
}

Future<Uint8List> _readUploadPrefix(XFile file, int length) async {
  final prefixLength = length < 16 ? length : 16;
  if (prefixLength <= 0) return Uint8List(0);

  final builder = BytesBuilder(copy: false);
  await for (final chunk in file.openRead(0, prefixLength)) {
    final remaining = prefixLength - builder.length;
    if (remaining <= 0) break;
    builder
        .add(chunk.length <= remaining ? chunk : chunk.sublist(0, remaining));
  }
  return builder.takeBytes();
}

String _uploadErrorMessage(http.Response response) {
  dynamic serverError;
  try {
    final body = jsonDecode(response.body);
    if (body is Map) serverError = body['error'] ?? body['message'];
  } catch (_) {}
  final detail = serverError?.toString().trim();

  if (response.statusCode == 413) {
    return 'La imagen supera el límite permitido de 50 MB.';
  }
  if (response.statusCode == 415) {
    return 'El servidor rechazó el formato de la imagen${detail?.isNotEmpty == true ? ': $detail' : '.'}';
  }
  if (response.statusCode == 401) {
    return 'Tu sesión ha caducado. Inicia sesión de nuevo e inténtalo otra vez.';
  }
  if (response.statusCode == 429) {
    return 'Has subido demasiados archivos seguidos. Espera un minuto y vuelve a intentarlo.';
  }
  if (detail != null && detail.isNotEmpty) return detail;
  return 'No se pudo subir el archivo (HTTP ${response.statusCode}). Inténtalo de nuevo.';
}

class BookmarkPage {
  const BookmarkPage({
    required this.posts,
    required this.hasMore,
    this.before,
    this.beforeId,
    this.nextOffset,
  });

  final List<PostModel> posts;
  final bool hasMore;
  final String? before;
  final String? beforeId;
  final int? nextOffset;
}

class PostPage {
  const PostPage({
    required this.posts,
    required this.hasMore,
    this.before,
    this.beforeId,
    this.nextOffset,
  });

  final List<PostModel> posts;
  final bool hasMore;
  final String? before;
  final String? beforeId;
  final int? nextOffset;
}

class CommentPage {
  const CommentPage({
    required this.comments,
    required this.hasMore,
    this.before,
    this.beforeId,
    this.nextOffset,
  });

  final List<CommentModel> comments;
  final bool hasMore;
  final String? before;
  final String? beforeId;
  final int? nextOffset;
}

class ApiService {
  static String get _base => ApiClient.baseUrl;

  static Future<bool> hasNetworkConnection() async {
    try {
      await http
          .get(Uri.parse('$_base/healthz'))
          .timeout(const Duration(seconds: 3));
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, String>> _authHeaders({bool json = true}) =>
      ApiClient.authHeaders(json: json);

  static Future<String?> _getUid() => ApiClient.currentUserId;

  static void _checkUnauthorized(http.Response resp) =>
      ApiClient.checkUnauthorized(resp);

  static Future<T> _retry<T>(Future<T> Function() fn, {int maxRetries = 2}) =>
      ApiClient.retry(fn, maxRetries: maxRetries);

  static String _fixAvatar(String? url) => ApiClient.fixMediaUrl(url);

  static Future<List<PostModel>> getFeed(
    String userId, {
    String filter = 'algoritmo',
    String mode = 'publico',
    String? seen,
    String? history,
    int? limit,
    int? offset,
    String? before,
    String? beforeId,
    int? beforeScore,
  }) async {
    return _retry(() => _getFeedImpl(
          userId,
          filter: filter,
          mode: mode,
          seen: seen,
          history: history,
          limit: limit,
          offset: offset,
          before: before,
          beforeId: beforeId,
          beforeScore: beforeScore,
        ));
  }

  static const String _prefFeedCachePrefix = 'kirux_cached_feed_';
  static const String _prefProfileCachePrefix = 'kirux_cached_prof_';

  static Future<String> _profileCacheKey(String identifier,
      {String? viewerId}) async {
    final viewer = viewerId ?? await _getUid();
    return '${_prefProfileCachePrefix}v2_${viewer ?? 'guest'}_${identifier.toLowerCase()}';
  }

  static Future<List<ConversationModel>> getCachedConversations(
          String userId) =>
      ChatApi.getCachedConversations(userId);

  static Future<List<MessageModel>> getCachedMessages(String conversationId) =>
      ChatApi.getCachedMessages(conversationId);

  static Future<List<CommunityModel>> getCachedCommunities() =>
      CommunitiesApi.getCachedCommunities();

  static Future<void> _saveFeedToCache(
      String mode, String filter, List rawList) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final user = await _getUid();
      final key =
          '${_prefFeedCachePrefix}v2_${user ?? 'guest'}_${mode}_$filter';
      final toCache = rawList.take(40).toList();
      final encoded = jsonEncode(toCache);
      await prefs.setString(key, encoded);
    } catch (_) {}
  }

  static Future<List<PostModel>> getCachedFeed(
      {String mode = 'publico', String filter = 'algoritmo'}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final user = await _getUid();
      final key =
          '${_prefFeedCachePrefix}v2_${user ?? 'guest'}_${mode}_$filter';
      final rawJson = prefs.getString(key);
      if (rawJson == null || rawJson.isEmpty) return [];
      final decoded = jsonDecode(rawJson);
      if (decoded is! List) return [];
      final uid = await _getUid();
      return decoded.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        if (m['profiles'] is Map) {
          final prof = Map<String, dynamic>.from(m['profiles'] as Map);
          prof['avatar_url'] = _fixAvatar(prof['avatar_url'] as String?);
          m['profiles'] = prof;
        }
        m['likeCount'] ??= m['likeCount'] ?? 0;
        m['commentCount'] ??= m['commentCount'] ?? 0;
        m['userHasLiked'] ??= false;
        m['isOwnPost'] = m['user_id']?.toString() == uid;
        return PostModel.fromJson(m);
      }).toList();
    } catch (e) {
      debugPrint('getCachedFeed error: $e');
      return [];
    }
  }

  static Future<List<PostModel>> _getFeedImpl(
    String userId, {
    String filter = 'algoritmo',
    String mode = 'publico',
    String? seen,
    String? history,
    int? limit,
    int? offset,
    String? before,
    String? beforeId,
    int? beforeScore,
  }) async {
    try {
      final owner = await _getUid();
      final params = <String, String>{
        if (filter.isNotEmpty) 'filter': filter,
        if (seen != null && seen.isNotEmpty) 'seen': seen,
        if (history != null) 'history': history,
        if (mode == 'anonimos') 'filter': 'anonimo',
        if (limit != null) 'limit': limit.toString(),
        if (offset != null) 'offset': offset.toString(),
        if (before != null && before.isNotEmpty) 'before': before,
        if (beforeId != null && beforeId.isNotEmpty) 'beforeId': beforeId,
        if (beforeScore != null) 'beforeScore': beforeScore.toString(),
      };
      final uri = Uri.parse('$_base/api/feed').replace(queryParameters: params);
      final headers = await _authHeaders(json: false);
      final stopwatch = Stopwatch()..start();
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 20));
      if (kDebugMode) {
        debugPrint(
          '[perf][feed] ${resp.statusCode} ${resp.bodyBytes.length} bytes '
          '${stopwatch.elapsedMilliseconds} ms; filter=${params['filter'] ?? 'anonimo'}',
        );
      }
      _checkUnauthorized(resp);
      if (resp.statusCode != 200) {
        throw Exception('No se pudo cargar el feed (${resp.statusCode})');
      }
      final decoded = jsonDecode(resp.body);
      List rawList;
      if (decoded is List) {
        rawList = decoded;
      } else if (decoded is Map && decoded['posts'] is List) {
        rawList = decoded['posts'] as List;
      } else if (decoded is Map && decoded['data'] is List) {
        rawList = decoded['data'] as List;
      } else {
        if (history != null) {
          throw const FormatException('Respuesta del feed no válida');
        }
        final cached = await getCachedFeed(mode: mode, filter: filter);
        if (cached.isNotEmpty) return cached;
        return [];
      }

      if (owner != await _getUid()) return [];
      if (history != 'seen' &&
          (seen == null || seen.isEmpty) &&
          (before == null || before.isEmpty) &&
          (offset == null || offset == 0)) {
        unawaited(_saveFeedToCache(mode, filter, rawList));
      }

      final uid = await _getUid();
      return rawList.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        if (m['profiles'] is Map) {
          final prof = Map<String, dynamic>.from(m['profiles'] as Map);
          prof['avatar_url'] = _fixAvatar(prof['avatar_url'] as String?);
          m['profiles'] = prof;
        }
        m['likeCount'] ??= m['likeCount'] ?? 0;
        m['commentCount'] ??= m['commentCount'] ?? 0;
        if (j['likes'] is List && uid != null && uid.isNotEmpty) {
          m['userHasLiked'] = (j['likes'] as List)
              .any((l) => l is Map && l['user_id']?.toString() == uid);
        } else {
          m['userHasLiked'] ??= false;
        }
        m['isOwnPost'] = m['user_id']?.toString() == uid;
        return PostModel.fromJson(m);
      }).toList();
    } catch (e) {
      debugPrint('getFeed error: $e');
      rethrow;
    }
  }

  static Future<void> createPost({
    required String content,
    bool isAnonymous = false,
    bool isUpdate = false,
    String? imageUrl,
    List<String>? imageUrls,
    String? videoUrl,
    String? pollQuestion,
    List<String>? pollOptions,
    String? communityId,
    bool showInFeed = true,
    bool isAnnouncement = false,
    String? clientRequestId,
    String? expectedAuthorId,
  }) async {
    if (expectedAuthorId != null && expectedAuthorId != await _getUid()) {
      throw StateError("La cuenta ha cambiado");
    }
    final requestId = clientRequestId ?? PendingPost.newRequestId();
    String finalContent = content;
    if (videoUrl != null && videoUrl.trim().isNotEmpty) {
      final vUrl = videoUrl.trim();
      if (!finalContent.contains('[VIDEO:')) {
        finalContent = finalContent.isNotEmpty
            ? '$finalContent\n[VIDEO:$vUrl]'
            : '[VIDEO:$vUrl]';
      }
    }
    Map<String, dynamic>? pollData;
    if (pollQuestion != null &&
        pollQuestion.trim().isNotEmpty &&
        pollOptions != null &&
        pollOptions.where((o) => o.trim().isNotEmpty).length >= 2) {
      final validOpts = pollOptions.where((o) => o.trim().isNotEmpty).toList();
      pollData = {
        'question': pollQuestion.trim(),
        'options': validOpts
            .asMap()
            .entries
            .map((e) =>
                {'id': 'opt_${e.key}', 'text': e.value.trim(), 'votes': 0})
            .toList(),
        'total_votes': 0,
      };
      final pollJson = jsonEncode(pollData);
      finalContent = finalContent.isNotEmpty
          ? '$finalContent\n[POLL:$pollJson]'
          : '[POLL:$pollJson]';
    }

    final cleanImg = (imageUrl != null && imageUrl.trim().isNotEmpty)
        ? imageUrl.trim()
        : null;
    final cleanImgList =
        imageUrls?.map((u) => u.trim()).where((u) => u.isNotEmpty).toList() ??
            (cleanImg != null ? [cleanImg] : <String>[]);
    final primaryImg =
        cleanImg ?? (cleanImgList.isNotEmpty ? cleanImgList.first : null);

    final resp = await ApiClient.authenticatedRequest((headers) => http
        .post(
          Uri.parse('$_base/api/posts'),
          headers: headers,
          body: jsonEncode({
            'content': finalContent,
            if (videoUrl != null && videoUrl.trim().isNotEmpty)
              'video_url': videoUrl.trim(),
            if (pollData != null) 'poll_data': pollData,
            'image_url': primaryImg,
            'image_urls': cleanImgList,
            'client_request_id': requestId,
            'isAnonymous': isAnonymous,
            'isUpdate': isUpdate,
            if (communityId != null) 'community_id': communityId,
            if (communityId != null) 'show_in_feed': showInFeed,
            if (communityId != null) 'is_announcement': isAnnouncement,
          }),
        )
        .timeout(const Duration(seconds: 25)));

    _checkUnauthorized(resp);
    if (resp.statusCode != 200 && resp.statusCode != 201) {
      String errMsg = 'Error al publicar (${resp.statusCode})';
      try {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map && decoded['error'] != null) {
          errMsg = decoded['error'].toString();
        }
      } catch (_) {
        if (resp.body.trim().isNotEmpty && resp.body.length < 150) {
          errMsg = resp.body.trim();
        }
      }
      throw Exception(errMsg);
    }
  }

  static Future<PostModel> getPostById(String postId) async {
    final uri = Uri.parse('$_base/api/posts/${Uri.encodeComponent(postId)}');
    final resp = await ApiClient.authenticatedRequest((headers) =>
        http.get(uri, headers: headers).timeout(const Duration(seconds: 12)));
    _checkUnauthorized(resp);
    if (resp.statusCode != 200) {
      throw Exception('No se pudo cargar la publicación (${resp.statusCode})');
    }
    final decoded = jsonDecode(resp.body);
    if (decoded is! Map) throw const FormatException('Publicación inválida');
    return PostModel.fromJson(Map<String, dynamic>.from(decoded));
  }

  static Future<List<PostModel>> getPostResponses(String postId,
      {int limit = 50}) async {
    final uri = Uri.parse(
      '$_base/api/posts/${Uri.encodeComponent(postId)}/responses',
    ).replace(queryParameters: {'limit': '${limit.clamp(1, 100)}'});
    final resp = await ApiClient.authenticatedRequest((headers) =>
        http.get(uri, headers: headers).timeout(const Duration(seconds: 15)));
    _checkUnauthorized(resp);
    if (resp.statusCode != 200) {
      throw Exception(
          'No se pudieron cargar las respuestas (${resp.statusCode})');
    }
    final decoded = jsonDecode(resp.body);
    final rows = decoded is List
        ? decoded
        : ((decoded is Map ? decoded['posts'] as List? : null) ?? const []);
    return rows
        .whereType<Map>()
        .map((row) => PostModel.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }

  static Future<bool> togglePinPost(String postId) async {
    final headers = await _authHeaders();
    final resp = await http
        .post(
          Uri.parse('$_base/api/posts/$postId/pin'),
          headers: headers,
        )
        .timeout(const Duration(seconds: 10));
    if (resp.statusCode == 200) {
      final data = jsonDecode(resp.body);
      return data['is_pinned'] == true;
    }
    final err = jsonDecode(resp.body) as Map?;
    throw Exception(err?['error'] ?? 'Error al fijar post');
  }

  static Future<Map<String, dynamic>?> getLinkPreview(String url) async {
    try {
      final uri = Uri.parse('$_base/api/link-preview')
          .replace(queryParameters: {'url': url});
      final resp = await http.get(uri).timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        return jsonDecode(resp.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  static Future<void> deletePost(String postId) async {
    final headers = await _authHeaders(json: false);
    final resp = await http
        .delete(Uri.parse('$_base/api/posts/$postId'), headers: headers)
        .timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200 && resp.statusCode != 204) {
      throw Exception('Error al eliminar post (${resp.statusCode})');
    }
  }

  static Future<bool> toggleLike(String postId) async {
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http
          .post(
            Uri.parse('$_base/api/likes'),
            headers: headers,
            body: jsonEncode({'postId': postId}),
          )
          .timeout(const Duration(seconds: 10)),
    );
    if (resp.statusCode != 200 && resp.statusCode != 201) {
      String msg = 'Error al dar like (${resp.statusCode})';
      try {
        final data = jsonDecode(resp.body);
        if (data is Map && data['error'] != null) {
          msg = data['error'].toString();
        }
      } catch (_) {}
      throw Exception(msg);
    }
    try {
      final data = jsonDecode(resp.body);
      if (data is Map && data['liked'] is bool) {
        return data['liked'] as bool;
      }
    } catch (_) {}
    return true;
  }

  static Future<int> recordPostView(String postId) async {
    final headers = await _authHeaders();
    final response = await http
        .post(
          Uri.parse('$_base/api/posts/$postId/view'),
          headers: headers,
          body: jsonEncode(const <String, dynamic>{}),
        )
        .timeout(const Duration(seconds: 10));
    _checkUnauthorized(response);
    if (response.statusCode != 200) {
      throw Exception('No se pudo actualizar el contador de vistas');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is Map) {
      final value = decoded['viewCount'] ?? decoded['view_count'];
      if (value is num) return value.toInt();
      return int.tryParse(value?.toString() ?? '') ?? 0;
    }
    return 0;
  }

  static Future<void> reportPost(String postId, String reason,
      {String? details, String? reportedUserId}) async {
    final headers = await _authHeaders();
    final resp = await http
        .post(
          Uri.parse('$_base/api/reports'),
          headers: headers,
          body: jsonEncode({
            'postId': postId,
            'reason': reason,
            'description': details ?? reason,
            'reportedUserId': reportedUserId
          }),
        )
        .timeout(const Duration(seconds: 10));
    _checkUnauthorized(resp);
    if (resp.statusCode != 200 && resp.statusCode != 201) {
      String message = 'No se pudo enviar el reporte (${resp.statusCode})';
      try {
        final data = jsonDecode(resp.body);
        if (data is Map && data['error'] != null) {
          message = data['error'].toString();
        }
      } catch (_) {}
      throw Exception(message);
    }
  }

  static Future<void> editPost(String postId, String newContent) async {
    final headers = await _authHeaders();
    final resp = await http
        .put(
          Uri.parse('$_base/api/posts/$postId'),
          headers: headers,
          body: jsonEncode({'content': newContent}),
        )
        .timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) {
      final err = jsonDecode(resp.body) as Map?;
      throw Exception(err?['error'] ?? 'Error al editar');
    }
  }

  static Future<void> repostPost(String originalPostId, String content) async {
    final headers = await _authHeaders();
    final resp = await http
        .post(
          Uri.parse('$_base/api/posts/$originalPostId/repost'),
          headers: headers,
          body: jsonEncode({'content': content}),
        )
        .timeout(const Duration(seconds: 10));
    _checkUnauthorized(resp);
    if (resp.statusCode != 200 && resp.statusCode != 201) {
      String message = 'No se pudo responder (${resp.statusCode})';
      try {
        final data = jsonDecode(resp.body);
        if (data is Map && data['error'] != null) {
          message = data['error'].toString();
        }
      } catch (_) {}
      throw Exception(message);
    }
  }

  static Future<List<CommentModel>> getComments(
    String postId,
  ) async {
    final comments = <CommentModel>[];
    var offset = 0;
    String? before;
    String? beforeId;
    while (true) {
      final page = await getCommentPage(
        postId,
        limit: 100,
        offset: offset,
        before: before,
        beforeId: beforeId,
      );
      comments.addAll(page.comments);
      if (!page.hasMore || page.comments.isEmpty) break;
      if (page.nextOffset != null) {
        offset = page.nextOffset!;
      } else if (page.before != null && page.beforeId != null) {
        before = page.before;
        beforeId = page.beforeId;
      } else {
        break;
      }
    }
    return comments;
  }

  static Future<CommentPage> getCommentPage(
    String postId, {
    int limit = 40,
    int offset = 0,
    String? before,
    String? beforeId,
  }) async {
    return _retry(() => _getCommentPageImpl(
          postId,
          limit: limit,
          offset: offset,
          before: before,
          beforeId: beforeId,
        ));
  }

  static Future<CommentPage> _getCommentPageImpl(
    String postId, {
    required int limit,
    required int offset,
    String? before,
    String? beforeId,
  }) async {
    final uid = await _getUid();
    final effectiveLimit = limit < 200 ? 200 : limit;
    final uri = Uri.parse('$_base/api/posts/$postId/comments').replace(
      queryParameters: {
        'limit': effectiveLimit.toString(),
        if (offset > 0) 'offset': offset.toString(),
        if (uid != null && uid.isNotEmpty) 'viewerId': uid,
        if (before != null && before.isNotEmpty) 'before': before,
        if (beforeId != null && beforeId.isNotEmpty) 'beforeId': beforeId,
      },
    );
    final resp = await ApiClient.authenticatedRequest(
      (headers) =>
          http.get(uri, headers: headers).timeout(const Duration(seconds: 15)),
      json: false,
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200) {
      throw Exception(
          'No se pudieron cargar los comentarios (${resp.statusCode})');
    }
    final decoded = jsonDecode(resp.body);
    final List comments = decoded is List
        ? decoded
        : (decoded is Map ? (decoded['comments'] as List? ?? []) : []);
    final List<Map<String, dynamic>> rawMaps = [];
    final Map<String, Map<String, dynamic>> byId = {};
    for (final j in comments) {
      final m = Map<String, dynamic>.from(j as Map);
      if (m['profiles'] is Map) {
        final prof = Map<String, dynamic>.from(m['profiles'] as Map);
        prof['avatar_url'] = _fixAvatar(prof['avatar_url'] as String?);
        m['profiles'] = prof;
      }
      m['likeCount'] ??= 0;
      m['userHasLiked'] ??= false;
      m['replies'] = <Map<String, dynamic>>[];
      rawMaps.add(m);
      final id = m['id']?.toString() ?? '';
      if (id.isNotEmpty) byId[id] = m;
    }
    final List<Map<String, dynamic>> rootMaps = [];
    for (final m in rawMaps) {
      final id = m['id']?.toString() ?? '';
      final pid = m['parent_id']?.toString();
      if (pid != null && pid.isNotEmpty && pid != id && byId.containsKey(pid)) {
        (byId[pid]!['replies'] as List<Map<String, dynamic>>).add(m);
      } else {
        rootMaps.add(m);
      }
    }
    final parsedComments = rootMaps.map((m) => CommentModel.fromJson(m)).toList();
    final response = decoded is Map ? decoded : const <String, dynamic>{};
    return CommentPage(
      comments: parsedComments,
      hasMore: response.containsKey('hasMore')
          ? response['hasMore'] == true
          : rawMaps.length >= effectiveLimit,
      before: response['nextBefore']?.toString(),
      beforeId: response['nextBeforeId']?.toString(),
      nextOffset:
          !response.containsKey('hasMore') && rawMaps.length >= effectiveLimit
              ? offset + rawMaps.length
              : null,
    );
  }

  static Future<void> addComment(String postId, String content,
      {String? parentId, String? stickerUrl, String? replyToUsername}) async {
    final headers = await _authHeaders();
    final resp = await http
        .post(
          Uri.parse('$_base/api/posts/$postId/comments'),
          headers: headers,
          body: jsonEncode({
            'content': content,
            if (parentId != null) 'parentId': parentId,
            if (stickerUrl != null) 'stickerUrl': stickerUrl,
            if (replyToUsername != null && replyToUsername.isNotEmpty)
              'replyToUsername': replyToUsername,
          }),
        )
        .timeout(const Duration(seconds: 15));
    _checkUnauthorized(resp);
    if (resp.statusCode != 200 && resp.statusCode != 201) {
      String errMsg = 'Error al comentar (${resp.statusCode})';
      try {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map && decoded['error'] != null) {
          errMsg = decoded['error'].toString();
        }
      } catch (_) {}
      throw Exception(errMsg);
    }
  }

  static Future<void> deleteComment(String commentId) async {
    final headers = await _authHeaders(json: false);
    final resp = await http
        .delete(Uri.parse('$_base/api/comments/$commentId'), headers: headers)
        .timeout(const Duration(seconds: 10));
    _checkUnauthorized(resp);
    if (resp.statusCode != 200 && resp.statusCode != 204) {
      String msg = 'Error al eliminar comentario';
      try {
        final data = jsonDecode(resp.body);
        if (data is Map && data['error'] != null) {
          msg = data['error'].toString();
        }
      } catch (_) {}
      throw Exception(msg);
    }
  }

  static Future<void> toggleCommentLike(String commentId) async {
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http
          .post(
            Uri.parse('$_base/api/comment-likes'),
            headers: headers,
            body: jsonEncode({'commentId': commentId}),
          )
          .timeout(const Duration(seconds: 10)),
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200 && resp.statusCode != 201) {
      throw Exception('No se pudo actualizar el like (${resp.statusCode})');
    }
  }

  static Future<PollModel?> votePoll(String postId, int optionIndex) async {
    try {
      final resp = await ApiClient.authenticatedRequest(
        (headers) => http
            .post(
              Uri.parse('$_base/api/posts/$postId/poll/vote'),
              headers: headers,
              body: jsonEncode({'optionIndex': optionIndex}),
            )
            .timeout(const Duration(seconds: 10)),
      );
      _checkUnauthorized(resp);

      if (resp.statusCode != 200) {
        var message = 'No se pudo registrar el voto';
        try {
          final errorData = jsonDecode(resp.body);
          if (errorData is Map && errorData['error'] != null) {
            message = errorData['error'].toString();
          }
        } catch (_) {}
        throw Exception('$message (${resp.statusCode})');
      }
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      if (data['poll'] is Map<String, dynamic>) {
        return PollModel.fromJson(data['poll'] as Map<String, dynamic>);
      }
      throw const FormatException(
          'El servidor devolvió una encuesta inválida.');
    } catch (e) {
      debugPrint('votePoll error: $e');
      rethrow;
    }
  }

  static Future<UserModel> getProfile(String profileId,
      {String? viewerId}) async {
    final cleanId = profileId.trim().replaceAll('@', '');
    if (cleanId.isEmpty) {
      throw Exception('ID de perfil inválido o vacío');
    }
    final isUuid = RegExp(
            r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
        .hasMatch(cleanId);
    if (!isUuid) {
      final byUser = await getProfileByUsername(cleanId);
      if (byUser != null) return byUser;
    }

    final vId = viewerId ?? await AuthService.getCurrentUserId();
    final idCacheKey = await _profileCacheKey(cleanId, viewerId: vId);
    try {
      final headers = await _authHeaders();
      final uri = Uri.parse(
          '$_base/api/profiles/$cleanId${vId != null ? '?viewerId=$vId' : ''}');
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) {
        final byUser = await getProfileByUsername(cleanId);
        if (byUser != null) return byUser;
        final prefs = await SharedPreferences.getInstance();
        final cached = prefs.getString(idCacheKey);
        if (cached != null && cached.isNotEmpty) {
          final m = Map<String, dynamic>.from(jsonDecode(cached) as Map);
          return UserModel.fromJson(m);
        }
        throw Exception('Profile not found (${resp.statusCode})');
      }
      final m = Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
      m['avatar_url'] = _fixAvatar(m['avatar_url']?.toString());
      m['counts'] ??= {
        'posts': m['postsCount'] ?? 0,
        'followers': m['followersCount'] ?? 0,
        'following': m['followingCount'] ?? 0
      };
      m['isFollowing'] = m['isFollowing'] ?? false;

      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(idCacheKey, jsonEncode(m));
        if (m['username'] != null) {
          await prefs.setString(
              await _profileCacheKey(m['username'].toString(), viewerId: vId),
              jsonEncode(m));
        }
      } catch (_) {}

      return UserModel.fromJson(m);
    } catch (e) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final cached = prefs.getString(idCacheKey);
        if (cached != null && cached.isNotEmpty) {
          final m = Map<String, dynamic>.from(jsonDecode(cached) as Map);
          return UserModel.fromJson(m);
        }
      } catch (_) {}
      rethrow;
    }
  }

  static Future<UserModel?> getProfileByUsername(String username) async {
    final clean = username.trim().replaceAll('@', '');
    if (clean.isEmpty) return null;
    final vId = await AuthService.getCurrentUserId();
    final usernameCacheKey = await _profileCacheKey(clean, viewerId: vId);
    try {
      final headers = await _authHeaders();
      final uri = Uri.parse(
          '$_base/api/profiles/by-username/$clean${vId != null ? '?viewerId=$vId' : ''}');
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) {
        final isUuid = RegExp(
                r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
            .hasMatch(clean);
        if (isUuid) {
          final resp2 = await http
              .get(
                  Uri.parse(
                      '$_base/api/profiles/$clean${vId != null ? '?viewerId=$vId' : ''}'),
                  headers: headers)
              .timeout(const Duration(seconds: 10));
          if (resp2.statusCode == 200) {
            final m2 = Map<String, dynamic>.from(jsonDecode(resp2.body) as Map);
            m2['avatar_url'] = _fixAvatar(m2['avatar_url']?.toString());
            m2['counts'] ??= {
              'posts': m2['postsCount'] ?? 0,
              'followers': m2['followersCount'] ?? 0,
              'following': m2['followingCount'] ?? 0
            };
            m2['isFollowing'] = m2['isFollowing'] ?? false;

            try {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString(usernameCacheKey, jsonEncode(m2));
            } catch (_) {}

            return UserModel.fromJson(m2);
          }
        }
        try {
          final prefs = await SharedPreferences.getInstance();
          final cached = prefs.getString(usernameCacheKey);
          if (cached != null && cached.isNotEmpty) {
            final m = Map<String, dynamic>.from(jsonDecode(cached) as Map);
            return UserModel.fromJson(m);
          }
        } catch (_) {}
        return null;
      }
      final m = Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
      m['avatar_url'] = _fixAvatar(m['avatar_url']?.toString());
      m['counts'] ??= {
        'posts': m['postsCount'] ?? 0,
        'followers': m['followersCount'] ?? 0,
        'following': m['followingCount'] ?? 0
      };
      m['isFollowing'] = m['isFollowing'] ?? false;

      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(usernameCacheKey, jsonEncode(m));
        if (m['id'] != null) {
          await prefs.setString(
              await _profileCacheKey(m['id'].toString(), viewerId: vId),
              jsonEncode(m));
        }
      } catch (_) {}

      return UserModel.fromJson(m);
    } catch (e) {
      debugPrint('getProfileByUsername error: $e');
      try {
        final prefs = await SharedPreferences.getInstance();
        final cached =
            prefs.getString('$_prefProfileCachePrefix${clean.toLowerCase()}');
        if (cached != null && cached.isNotEmpty) {
          final m = Map<String, dynamic>.from(jsonDecode(cached) as Map);
          return UserModel.fromJson(m);
        }
      } catch (_) {}
      return null;
    }
  }

  static Future<List<UserModel>> getFollowers(String profileId) async {
    try {
      final uid = await _getUid();
      final headers = await _authHeaders(json: false);
      final uri = Uri.parse('$_base/api/profiles/$profileId/followers').replace(
        queryParameters: {
          if (uid != null && uid.isNotEmpty) 'viewerId': uid,
        },
      );
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final decoded = jsonDecode(resp.body);
      final List data = decoded is List
          ? decoded
          : ((decoded as Map<String, dynamic>)['profiles'] as List? ?? []);
      return data.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        m['avatar_url'] = _fixAvatar(m['avatar_url'] as String?);
        m['counts'] =
            m['counts'] ?? {'posts': 0, 'followers': 0, 'following': 0};
        m['isFollowing'] = m['isFollowing'] ?? m['is_following'] ?? false;
        return UserModel.fromJson(m);
      }).toList();
    } catch (e) {
      debugPrint('getFollowers error: $e');
      return [];
    }
  }

  static Future<List<UserModel>> getFollowing(String profileId) async {
    try {
      final uid = await _getUid();
      final headers = await _authHeaders(json: false);
      final uri = Uri.parse('$_base/api/profiles/$profileId/following').replace(
        queryParameters: {
          if (uid != null && uid.isNotEmpty) 'viewerId': uid,
        },
      );
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final decoded = jsonDecode(resp.body);
      final List data = decoded is List
          ? decoded
          : ((decoded as Map<String, dynamic>)['profiles'] as List? ?? []);
      return data.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        m['avatar_url'] = _fixAvatar(m['avatar_url'] as String?);
        m['counts'] =
            m['counts'] ?? {'posts': 0, 'followers': 0, 'following': 0};
        if (uid != null && uid == profileId) {
          m['isFollowing'] = true;
        } else {
          m['isFollowing'] = m['isFollowing'] ?? m['is_following'] ?? false;
        }
        return UserModel.fromJson(m);
      }).toList();
    } catch (e) {
      debugPrint('getFollowing error: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getUserCommunities(
      String profileId) async {
    try {
      final uid = await _getUid();
      final headers = await _authHeaders(json: false);
      final uri =
          Uri.parse('$_base/api/profiles/$profileId/communities').replace(
        queryParameters: {
          if (uid != null && uid.isNotEmpty) 'viewerId': uid,
        },
      );
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final decoded = jsonDecode(resp.body);
      final List list = (decoded is Map<String, dynamic>)
          ? (decoded['communities'] as List? ?? [])
          : [];
      return list
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } catch (e) {
      debugPrint('getUserCommunities error: $e');
      return [];
    }
  }

  static Future<Map<String, dynamic>> toggleFollow(String followingId) async {
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http
          .post(
            Uri.parse('$_base/api/follows'),
            headers: headers,
            body: jsonEncode({'followingId': followingId}),
          )
          .timeout(const Duration(seconds: 10)),
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200 && resp.statusCode != 201) {
      String msg = 'No se pudo actualizar el seguimiento (${resp.statusCode})';
      try {
        final d = jsonDecode(resp.body);
        if (d is Map && d['error'] != null) msg = d['error'].toString();
      } catch (_) {}
      throw Exception(msg);
    }

    Map<String, dynamic> decoded = {};
    try {
      final d = jsonDecode(resp.body);
      if (d is Map) decoded = Map<String, dynamic>.from(d);
    } catch (_) {}

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_prefProfileCachePrefix$followingId');
    } catch (_) {}
    await invalidateProfileCache(followingId);
    return decoded;
  }

  static Future<List<Map<String, dynamic>>> getFollowRequests() async {
    try {
      final resp = await ApiClient.authenticatedRequest(
        (headers) => http
            .get(Uri.parse('$_base/api/follow-requests'), headers: headers)
            .timeout(const Duration(seconds: 10)),
        json: false,
      );
      _checkUnauthorized(resp);
      if (resp.statusCode != 200) return [];
      final decoded = jsonDecode(resp.body);
      final raw = decoded is Map ? (decoded['requests'] as List? ?? []) : [];
      return raw.whereType<Map>().map((e) {
        final m = Map<String, dynamic>.from(e);
        m['avatar_url'] = _fixAvatar(m['avatar_url']?.toString());
        return m;
      }).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> acceptFollowRequest(String requesterId) async {
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http
          .post(
            Uri.parse('$_base/api/follow-requests/${Uri.encodeComponent(requesterId)}/accept'),
            headers: headers,
            body: jsonEncode({}),
          )
          .timeout(const Duration(seconds: 10)),
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200 && resp.statusCode != 201) {
      throw Exception('No se pudo aceptar la solicitud');
    }
  }

  static Future<void> rejectFollowRequest(String requesterId) async {
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http
          .post(
            Uri.parse('$_base/api/follow-requests/${Uri.encodeComponent(requesterId)}/reject'),
            headers: headers,
            body: jsonEncode({}),
          )
          .timeout(const Duration(seconds: 10)),
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200 && resp.statusCode != 201) {
      throw Exception('No se pudo rechazar la solicitud');
    }
  }

  static Future<void> invalidateProfileCache(String identifier) async {
    try {
      final clean = identifier.trim().replaceAll('@', '').toLowerCase();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_prefProfileCachePrefix$clean');
      await prefs.remove('$_prefProfileCachePrefix$identifier');
      final viewer = await _getUid() ?? 'guest';
      final prefix = '${_prefProfileCachePrefix}v2_${viewer}_';
      for (final key
          in prefs.getKeys().where((key) => key.startsWith(prefix))) {
        if (key == '$prefix$clean') {
          await prefs.remove(key);
          continue;
        }
        final raw = prefs.getString(key);
        if (raw == null) continue;
        try {
          final profile = jsonDecode(raw);
          if (profile is Map &&
              (profile['id']?.toString().toLowerCase() == clean ||
                  profile['username']?.toString().toLowerCase() == clean)) {
            await prefs.remove(key);
          }
        } catch (_) {
          await prefs.remove(key);
        }
      }
    } catch (_) {}
  }

  static Future<PostPage> getUserPosts(
    String userId, {
    String? viewerId,
    int limit = 30,
    int offset = 0,
    String? before,
    String? beforeId,
  }) async {
    try {
      final uid = viewerId ?? await _getUid();
      String effectiveTarget = userId.trim().replaceAll('@', '');
      final isUuid = RegExp(
              r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
          .hasMatch(effectiveTarget);
      if (!isUuid && effectiveTarget.isNotEmpty) {
        final prof = await getProfileByUsername(effectiveTarget);
        if (prof != null) {
          effectiveTarget = prof.id;
        }
      }
      final uri = Uri.parse('$_base/api/posts/user/$effectiveTarget').replace(
        queryParameters: {
          if (uid != null && uid.isNotEmpty) 'viewerId': uid,
          'limit': limit.toString(),
          if (offset > 0) 'offset': offset.toString(),
          if (before != null && before.isNotEmpty) 'before': before,
          if (beforeId != null && beforeId.isNotEmpty) 'beforeId': beforeId,
        },
      );
      final headers = await _authHeaders(json: false);
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
      _checkUnauthorized(resp);
      if (resp.statusCode != 200) {
        return const PostPage(posts: [], hasMore: false);
      }
      final decoded = jsonDecode(resp.body);
      final response =
          decoded is Map<String, dynamic> ? decoded : const <String, dynamic>{};
      final List data =
          decoded is List ? decoded : (response['posts'] as List? ?? []);
      final posts = data.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        if (m['profiles'] is Map) {
          final prof = m['profiles'] as Map<String, dynamic>;
          prof['avatar_url'] = _fixAvatar(prof['avatar_url'] as String?);
        }
        m['likeCount'] ??= 0;
        m['commentCount'] ??= 0;
        m['userHasLiked'] ??= false;
        m['isOwnPost'] = m['user_id']?.toString() == uid;
        return PostModel.fromJson(m);
      }).toList();
      return PostPage(
        posts: posts,
        hasMore: response.containsKey('hasMore')
            ? response['hasMore'] == true
            : posts.length >= limit,
        before: response['nextBefore']?.toString(),
        beforeId: response['nextBeforeId']?.toString(),
        nextOffset: !response.containsKey('hasMore') && posts.length >= limit
            ? offset + posts.length
            : null,
      );
    } catch (e) {
      debugPrint('getUserPosts error: $e');
      return const PostPage(posts: [], hasMore: false);
    }
  }

  static Future<void> updateProfile({
    required String fullName,
    required String username,
    String? email,
    String? phone,
    String? bio,
    String? website,
    String? avatarUrl,
    String? avatarRingColor,
    String? bannerUrl,
    bool? accountPrivate,
    bool? showOnline,
    bool? showBirthDate,
    bool? allowTagging,
    String? dmPrivacy,
  }) async {
    final headers = await _authHeaders();
    final body = <String, dynamic>{
      'fullName': fullName,
      'username': username,
      if (email != null) 'email': email.trim().toLowerCase(),
      if (phone != null) 'phone': phone.trim(),
      if (bio != null) 'bio': bio,
      if (website != null) 'website': website.trim(),
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      if (avatarRingColor != null) 'avatarRingColor': avatarRingColor,
      if (bannerUrl != null) 'bannerUrl': bannerUrl,
      if (accountPrivate != null) 'accountPrivate': accountPrivate,
      if (showOnline != null) 'showOnline': showOnline,
      if (showBirthDate != null) 'showBirthDate': showBirthDate,
      if (allowTagging != null) 'allowTagging': allowTagging,
      if (dmPrivacy != null) 'dmPrivacy': dmPrivacy,
    };
    final resp = await http
        .post(
          Uri.parse('$_base/api/profiles/update'),
          headers: headers,
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      final err = jsonDecode(resp.body) as Map?;
      throw Exception(err?['error'] ?? 'Error al actualizar perfil');
    }
  }

  static Future<Map<String, dynamic>> requestEmailChange(
      String newEmail) async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .post(
            Uri.parse('$_base/api/profiles/request-email-change'),
            headers: headers,
            body: jsonEncode({'newEmail': newEmail.trim().toLowerCase()}),
          )
          .timeout(const Duration(seconds: 20));

      final rawBody = resp.body.trim();
      Map<String, dynamic> data = {};
      if (rawBody.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawBody);
          if (decoded is Map<String, dynamic>) {
            data = decoded;
          }
        } catch (_) {
          if (resp.statusCode >= 500 || rawBody.startsWith('<')) {
            return {
              'success': false,
              'error':
                  'El servidor de correo no respondió correctamente (HTTP ${resp.statusCode}). Inténtalo de nuevo.',
            };
          }
          return {
            'success': false,
            'error': 'Respuesta no válida del servidor (HTTP ${resp.statusCode})',
          };
        }
      }

      if (resp.statusCode == 200) {
        return {
          'success': true,
          'message': data['message'] ?? 'Código enviado'
        };
      } else {
        return {
          'success': false,
          'error': data['error']?.toString() ??
              'Error al enviar código (HTTP ${resp.statusCode})'
        };
      }
    } on TimeoutException {
      return {
        'success': false,
        'error':
            'Tiempo de espera agotado al enviar el correo. Inténtalo de nuevo.',
      };
    } catch (e) {
      return {
        'success': false,
        'error': 'Error de conexión al enviar el código: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> confirmEmailChange(
      String newEmail, String code) async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .post(
            Uri.parse('$_base/api/profiles/confirm-email-change'),
            headers: headers,
            body: jsonEncode({
              'newEmail': newEmail.trim().toLowerCase(),
              'code': code.trim()
            }),
          )
          .timeout(const Duration(seconds: 20));

      final rawBody = resp.body.trim();
      Map<String, dynamic> data = {};
      if (rawBody.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawBody);
          if (decoded is Map<String, dynamic>) {
            data = decoded;
          }
        } catch (_) {
          if (resp.statusCode >= 500 || rawBody.startsWith('<')) {
            return {
              'success': false,
              'error':
                  'El servidor no respondió correctamente (HTTP ${resp.statusCode}). Inténtalo de nuevo.',
            };
          }
          return {
            'success': false,
            'error': 'Respuesta no válida del servidor (HTTP ${resp.statusCode})',
          };
        }
      }

      if (resp.statusCode == 200) {
        return {'success': true, 'email': data['email'] ?? newEmail};
      } else {
        return {
          'success': false,
          'error': data['error']?.toString() ?? 'Código incorrecto o expirado'
        };
      }
    } on TimeoutException {
      return {
        'success': false,
        'error':
            'Tiempo de espera agotado al verificar el código. Inténtalo de nuevo.',
      };
    } catch (e) {
      return {
        'success': false,
        'error': 'Error de conexión al verificar el código: $e',
      };
    }
  }

  static Future<void> updateUserSettings(Map<String, dynamic> settings) async {
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http
          .post(
            Uri.parse('$_base/api/profiles/update'),
            headers: headers,
            body: jsonEncode(settings),
          )
          .timeout(const Duration(seconds: 10)),
    );
    _checkUnauthorized(resp);
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception(
          'No se pudieron guardar los ajustes (${resp.statusCode})');
    }
  }

  static Future<List<UserModel>> searchUsers(String query) async {
    if (query.trim().replaceAll('@', '').isEmpty) return [];
    final clean = query.trim().replaceAll('@', '');
    final uid = await _getUid() ?? '';
    final uri = Uri.parse('$_base/api/search').replace(queryParameters: {
      'q': clean,
      if (uid.isNotEmpty) 'viewerId': uid,
    });
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http.get(uri, headers: headers).timeout(
            const Duration(seconds: 10),
          ),
      json: false,
    );
    ApiClient.checkUnauthorized(resp);
    if (resp.statusCode != 200) {
      String? message;
      try {
        final body = jsonDecode(resp.body);
        if (body is Map) message = body['error']?.toString();
      } catch (_) {}
      throw Exception(
          message ?? 'No se pudieron buscar usuarios (${resp.statusCode})');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final users = (data['profiles'] ?? data['users'] ?? []) as List;
    return users.map((j) {
      final m = Map<String, dynamic>.from(j as Map);
      m['avatar_url'] = _fixAvatar(m['avatar_url'] as String?);
      m['counts'] = {'posts': 0, 'followers': 0, 'following': 0};
      m['isFollowing'] = m['isFollowing'] ?? m['is_following'] ?? false;
      return UserModel.fromJson(m);
    }).toList();
  }

  static Future<List<PostModel>> searchPosts(String query) async {
    if (query.trim().length < 2) return [];
    try {
      final clean = query.trim();
      final uid = await _getUid() ?? '';
      final searchUri =
          Uri.parse('$_base/api/search').replace(queryParameters: {
        'q': clean,
        if (uid.isNotEmpty) 'viewerId': uid,
      });
      final searchResp = await ApiClient.authenticatedRequest(
        (headers) => http
            .get(searchUri, headers: headers)
            .timeout(const Duration(seconds: 10)),
        json: false,
      );
      _checkUnauthorized(searchResp);
      if (searchResp.statusCode == 200) {
        final data = jsonDecode(searchResp.body);
        if (data is Map && data['posts'] is List) {
          final posts = data['posts'] as List;
          return posts.map((j) {
            final m = Map<String, dynamic>.from(j as Map);
            if (m['profiles'] is Map) {
              final prof = m['profiles'] as Map<String, dynamic>;
              prof['avatar_url'] = _fixAvatar(prof['avatar_url'] as String?);
            }
            m['likeCount'] ??= 0;
            m['commentCount'] ??= 0;
            m['userHasLiked'] ??= false;
            m['isOwnPost'] = m['user_id']?.toString() == uid;
            return PostModel.fromJson(m);
          }).toList();
        }
      }

      final cleanTag = clean.replaceFirst(RegExp(r'^#'), '').toLowerCase();
      final feedUri = Uri.parse('$_base/api/feed').replace(queryParameters: {
        'filter': 'recientes',
        if (uid.isNotEmpty) 'userId': uid,
      });
      final feedResp = await ApiClient.authenticatedRequest(
        (headers) => http
            .get(feedUri, headers: headers)
            .timeout(const Duration(seconds: 10)),
        json: false,
      );
      _checkUnauthorized(feedResp);
      if (feedResp.statusCode != 200) return [];
      final feedData = jsonDecode(feedResp.body) as List? ?? [];
      final allRecent = feedData.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        if (m['profiles'] is Map) {
          final prof = m['profiles'] as Map<String, dynamic>;
          prof['avatar_url'] = _fixAvatar(prof['avatar_url'] as String?);
        }
        m['likeCount'] ??= 0;
        m['commentCount'] ??= 0;
        m['userHasLiked'] ??= false;
        m['isOwnPost'] = m['user_id']?.toString() == uid;
        return PostModel.fromJson(m);
      }).toList();

      final filtered = allRecent.where((p) {
        final contentLower = p.content.toLowerCase();
        final usernameLower = p.username.toLowerCase();
        return contentLower.contains(cleanTag) ||
            contentLower.contains('#$cleanTag') ||
            usernameLower.contains(cleanTag);
      }).toList();

      return filtered;
    } catch (e) {
      debugPrint('searchPosts error: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> searchHashtags(String query) async {
    if (query.trim().length < 2) return [];
    try {
      final clean = query.trim();
      final uri =
          Uri.parse('$_base/api/search').replace(queryParameters: {'q': clean});
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body);
      if (data is Map && (data['hashtags'] is List || data['tags'] is List)) {
        final tags = (data['hashtags'] ?? data['tags']) as List;
        return tags
            .map((t) {
              if (t is Map) {
                return {
                  'hashtag': (t['hashtag'] ?? t['tag'] ?? t['name'] ?? '')
                      .toString()
                      .replaceFirst(RegExp(r'^#'), ''),
                  'count': t['count'] is int
                      ? t['count']
                      : (int.tryParse(t['count']?.toString() ?? '0') ?? 0),
                };
              } else {
                return {
                  'hashtag': t.toString().replaceFirst(RegExp(r'^#'), ''),
                  'count': 0,
                };
              }
            })
            .where((m) => (m['hashtag'] as String).isNotEmpty)
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('searchHashtags error: $e');
      return [];
    }
  }

  static Future<Map<String, dynamic>> searchGlobal(String query) async {
    if (query.trim().length < 2) {
      return {
        'users': <UserModel>[],
        'posts': <PostModel>[],
        'communities': <CommunityModel>[],
        'hashtags': <Map<String, dynamic>>[]
      };
    }
    try {
      final clean = query.trim();
      final uid = await _getUid() ?? '';
      final uri = Uri.parse('$_base/api/search').replace(queryParameters: {
        'q': clean,
        if (uid.isNotEmpty) 'viewerId': uid,
      });
      final headers = await _authHeaders(json: false);
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) {
        return {
          'users': <UserModel>[],
          'posts': <PostModel>[],
          'communities': <CommunityModel>[],
          'hashtags': <Map<String, dynamic>>[]
        };
      }
      final data = jsonDecode(resp.body) as Map<String, dynamic>;

      final rawUsers = (data['profiles'] ?? data['users'] ?? []) as List;
      final users = rawUsers.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        m['avatar_url'] = _fixAvatar(m['avatar_url'] as String?);
        m['counts'] = {'posts': 0, 'followers': 0, 'following': 0};
        m['isFollowing'] = m['isFollowing'] ?? m['is_following'] ?? false;
        return UserModel.fromJson(m);
      }).toList();

      List<PostModel> posts = [];
      if (data['posts'] is List && (data['posts'] as List).isNotEmpty) {
        final rawPosts = data['posts'] as List;
        posts = rawPosts.map((j) {
          final m = Map<String, dynamic>.from(j as Map);
          if (m['profiles'] is Map) {
            final prof = m['profiles'] as Map<String, dynamic>;
            prof['avatar_url'] = _fixAvatar(prof['avatar_url'] as String?);
          }
          m['likeCount'] ??= 0;
          m['commentCount'] ??= 0;
          m['userHasLiked'] ??= false;
          m['isOwnPost'] = m['user_id']?.toString() == uid;
          return PostModel.fromJson(m);
        }).toList();
      } else {
        posts = await searchPosts(query);
      }

      final rawTags = (data['hashtags'] ?? data['tags'] ?? []) as List;
      List<Map<String, dynamic>> hashtags = rawTags
          .map((t) {
            if (t is Map) {
              return {
                'hashtag': (t['hashtag'] ?? t['tag'] ?? t['name'] ?? '')
                    .toString()
                    .replaceFirst(RegExp(r'^#'), ''),
                'count': t['count'] is int
                    ? t['count']
                    : (int.tryParse(t['count']?.toString() ?? '0') ?? 0),
              };
            } else {
              return {
                'hashtag': t.toString().replaceFirst(RegExp(r'^#'), ''),
                'count': 0,
              };
            }
          })
          .where((m) => (m['hashtag'] as String).isNotEmpty)
          .toList();

      if (hashtags.isEmpty && posts.isNotEmpty) {
        final tagCounts = <String, int>{};
        final cleanTag = clean.replaceFirst(RegExp(r'^#'), '').toLowerCase();
        for (final p in posts) {
          final matches =
              RegExp(r'#([a-zA-Z0-9_\u00C0-\u017F]+)').allMatches(p.content);
          for (final m in matches) {
            final t = m.group(1)!.toLowerCase();
            if (t.contains(cleanTag) || cleanTag.isEmpty) {
              tagCounts[t] = (tagCounts[t] ?? 0) + 1;
            }
          }
        }
        hashtags = tagCounts.entries
            .map((e) => {'hashtag': e.key, 'count': e.value})
            .toList()
          ..sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));
      }

      List<CommunityModel> communities = [];
      if (data['communities'] is List) {
        final rawComm = data['communities'] as List;
        communities = rawComm
            .map((j) =>
                CommunityModel.fromJson(Map<String, dynamic>.from(j as Map)))
            .toList();
      }
      if (communities.isEmpty) {
        try {
          communities = await getCommunities(query: clean);
        } catch (_) {}
      }

      return {
        'users': users,
        'posts': posts,
        'hashtags': hashtags,
        'communities': communities,
      };
    } catch (e) {
      debugPrint('searchGlobal error: $e');
      return {
        'users': <UserModel>[],
        'posts': <PostModel>[],
        'hashtags': <Map<String, dynamic>>[],
        'communities': <CommunityModel>[],
      };
    }
  }

  static Future<List<NotificationModel>> getNotifications(String userId,
      {int limit = 40, int offset = 0}) async {
    return _retry(() => _getNotificationsImpl(userId, limit: limit, offset: offset));
  }

  static Future<List<NotificationModel>> _getNotificationsImpl(
      String userId, {int limit = 40, int offset = 0}) async {
    final uri = Uri.parse('$_base/api/notifications').replace(
      queryParameters: {
        if (userId.isNotEmpty) 'userId': userId,
        'limit': '${limit.clamp(1, 100)}',
        'offset': '${offset.clamp(0, 10000)}',
      },
    );
    final resp = await ApiClient.authenticatedRequest(
      (headers) =>
          http.get(uri, headers: headers).timeout(const Duration(seconds: 10)),
      json: false,
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200) {
      throw Exception(
          'No se pudieron cargar las notificaciones (${resp.statusCode})');
    }
    final data = jsonDecode(resp.body) as List? ?? [];
    return data.map((j) {
      final m = Map<String, dynamic>.from(j as Map);
      if (m['actor'] is Map) {
        final actorMap = Map<String, dynamic>.from(m['actor'] as Map);
        actorMap['avatar_url'] = _fixAvatar(actorMap['avatar_url']?.toString());
        m['actor'] = actorMap;
      }
      return NotificationModel.fromJson(m);
    }).toList();
  }

  static Future<int> getUnreadNotificationCount() async {
    try {
      final headers = await _authHeaders(json: false);
      final resp = await http
          .get(
            Uri.parse('$_base/api/notifications/unread-count'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 6));
      _checkUnauthorized(resp);
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        return int.tryParse(data['count']?.toString() ?? '0') ?? 0;
      }
    } catch (e) {
      debugPrint('[ApiService] getUnreadNotificationCount error: $e');
    }
    return 0;
  }

  static Future<void> markNotificationAsRead(String notificationId) async {
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http
          .post(
            Uri.parse('$_base/api/notifications/$notificationId/read'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 6)),
      json: false,
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200) {
      throw Exception(
          'No se pudo marcar la notificación como leída (${resp.statusCode})');
    }
  }

  static Future<void> markAllNotificationsAsRead(String userId) async {
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http
          .post(
            Uri.parse('$_base/api/notifications/read-all'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10)),
      json: false,
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200) {
      throw Exception('No se pudieron marcar como leídas (${resp.statusCode})');
    }
  }

  static Future<void> deleteNotification(String notificationId) async {
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http
          .delete(
            Uri.parse('$_base/api/notifications/$notificationId'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10)),
      json: false,
    );
    _checkUnauthorized(resp);
    if (resp.statusCode != 200 && resp.statusCode != 204) {
      throw Exception(
          'No se pudo eliminar la notificación (${resp.statusCode})');
    }
  }

  static Future<void> deleteMessage(String messageId) async {
    final response = await ApiClient.authenticatedRequest(
        (headers) => http
            .delete(Uri.parse('$_base/api/dms/messages/$messageId'),
                headers: headers)
            .timeout(const Duration(seconds: 10)),
        json: false);
    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception(
          'No se pudo eliminar el mensaje (${response.statusCode})');
    }
  }

  static Future<List<UserModel>> getSuggestedUsers() async {
    try {
      final uid = await _getUid() ?? '';
      final params = <String, String>{if (uid.isNotEmpty) 'userId': uid};
      final uri = Uri.parse('$_base/api/suggested-users')
          .replace(queryParameters: params.isNotEmpty ? params : null);
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final decoded = jsonDecode(resp.body);
      final List data = decoded is List
          ? decoded
          : (decoded is Map
              ? ((decoded['users'] ?? decoded['profiles']) as List? ?? [])
              : []);
      return data.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        m['avatar_url'] = _fixAvatar(m['avatar_url'] as String?);
        m['counts'] = {
          'posts': 0,
          'followers': m['followersCount'] ?? 0,
          'following': 0
        };
        return UserModel.fromJson(m);
      }).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<List<BadgeModel>> getUserBadges(String userId) async {
    try {
      final resp = await http
          .get(Uri.parse('$_base/api/badges/user/$userId'))
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body) as List? ?? [];
      return data
          .map((j) => BadgeModel.fromJson(j as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<List<BadgeModel>> getBadgeCollection() async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .get(Uri.parse('$_base/api/badges/collection'), headers: headers)
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode != 200) {
        throw Exception('Respuesta de insignias: ${resp.statusCode}');
      }
      final data = jsonDecode(resp.body);
      if (data is! List) {
        throw const FormatException('Respuesta de insignias no válida');
      }
      return data
          .whereType<Map>()
          .map((item) => BadgeModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (e) {
      debugPrint('getBadgeCollection error: $e');
      rethrow;
    }
  }

  static Future<bool> setFeaturedBadgeIds(List<String> badgeIds) async {
    try {
      final headers = await _authHeaders();
      final response = await http
          .put(
            Uri.parse('$_base/api/badges/featured'),
            headers: headers,
            body: jsonEncode({'badgeIds': badgeIds}),
          )
          .timeout(const Duration(seconds: 12));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('setFeaturedBadgeIds error: $e');
      return false;
    }
  }

  static Future<bool> claimBadge(String badgeId) async {
    try {
      final headers = await _authHeaders();
      final response = await http
          .post(
            Uri.parse('$_base/api/badges/$badgeId/claim'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 12));
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('claimBadge error: $e');
      return false;
    }
  }

  static Future<List<BadgeModel>> getAllBadges() async {
    try {
      final resp = await http
          .get(Uri.parse('$_base/api/badges'))
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body) as List? ?? [];
      return data
          .map((j) => BadgeModel.fromJson(j as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<List<BadgeModel>> getAvailableBadges() => getAllBadges();

  static Future<List<String>> getUserBadgeIds(String userId) async {
    final badges = await getUserBadges(userId);
    return badges.map((b) => b.id).toList();
  }

  static Future<void> grantBadge(String userId, String badgeId) async {
    final headers = await _authHeaders();
    final response = await http
        .post(
          Uri.parse('$_base/api/admin/users/$userId/action'),
          headers: headers,
          body: jsonEncode({'action': 'grant_badge', 'badgeId': badgeId}),
        )
        .timeout(const Duration(seconds: 10));
    _checkUnauthorized(response);
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data is Map
          ? data['error'] ?? 'No se pudo conceder'
          : 'No se pudo conceder');
    }
  }

  static Future<void> revokeBadge(String userId, String badgeId) async {
    final headers = await _authHeaders();
    final response = await http
        .post(
          Uri.parse('$_base/api/admin/users/$userId/action'),
          headers: headers,
          body: jsonEncode({'action': 'revoke_badge', 'badgeId': badgeId}),
        )
        .timeout(const Duration(seconds: 10));
    _checkUnauthorized(response);
    if (response.statusCode != 200) {
      final data = jsonDecode(response.body);
      throw Exception(data is Map
          ? data['error'] ?? 'No se pudo retirar'
          : 'No se pudo retirar');
    }
  }

  static Future<BadgeModel?> createBadge({
    required String name,
    required String description,
    required String iconUrl,
    required String rarity,
    int? requiredMonths,
    String requirementType = 'manual',
    int? requirementTarget,
  }) async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .post(
            Uri.parse('$_base/api/stickers/admin/badges'),
            headers: headers,
            body: jsonEncode({
              'name': name,
              'description': description,
              'icon_url': iconUrl,
              'rarity': rarity,
              'required_months': requiredMonths,
              'requirement_type': requirementType,
              'requirement_target': requirementTarget,
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        return BadgeModel.fromJson(Map<String, dynamic>.from(data));
      }
    } catch (e) {
      debugPrint('createBadge error: $e');
    }
    return null;
  }

  static Future<bool> deleteBadge(String badgeId) async {
    final headers = await _authHeaders(json: false);
    final response = await http
        .delete(
          Uri.parse('$_base/api/stickers/admin/badges/$badgeId'),
          headers: headers,
        )
        .timeout(const Duration(seconds: 10));
    _checkUnauthorized(response);
    if (response.statusCode == 200) return true;
    final decoded = jsonDecode(response.body);
    throw Exception(decoded is Map
        ? decoded['error']?.toString() ?? 'No se pudo borrar la insignia'
        : 'No se pudo borrar la insignia');
  }

  static Future<bool> equipBadge(String? badgeId, {bool? equipped}) async {
    try {
      final headers = await _authHeaders();
      final payload = <String, dynamic>{'badgeId': badgeId};
      if (equipped != null) {
        payload['equipped'] = equipped;
      }
      final resp = await http
          .post(
            Uri.parse('$_base/api/stickers/badges/equip'),
            headers: headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>?> sendActivityHeartbeat(
      {int activeSeconds = 30}) async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .post(
            Uri.parse('$_base/api/users/activity-heartbeat'),
            headers: headers,
            body: jsonEncode({'active_seconds': activeSeconds}),
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        return jsonDecode(resp.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> getActivityStreak() async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .get(
            Uri.parse('$_base/api/users/activity-streak'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        return jsonDecode(resp.body) as Map<String, dynamic>;
      }
      final uid = await _getUid();
      if (uid != null && uid.isNotEmpty) {
        final profResp = await http
            .get(
              Uri.parse('$_base/api/profiles/$uid'),
              headers: headers,
            )
            .timeout(const Duration(seconds: 8));
        if (profResp.statusCode == 200) {
          final prof = jsonDecode(profResp.body) as Map<String, dynamic>;
          final streak = (prof['activity_streak'] as num?)?.toInt() ?? 0;
          final todaySec =
              (prof['activity_today_seconds'] as num?)?.toInt() ?? 0;
          final lastCompletedStr =
              prof['activity_last_completed_at']?.toString();
          double hoursRem = 42.0;
          if (lastCompletedStr != null && lastCompletedStr.isNotEmpty) {
            final lastDate = DateTime.tryParse(lastCompletedStr);
            if (lastDate != null) {
              final elapsed =
                  DateTime.now().difference(lastDate).inMinutes / 60.0;
              hoursRem = (42.0 - elapsed).clamp(0.0, 42.0);
            }
          }
          return {
            'activity_streak': streak,
            'today_seconds': todaySec,
            'goal_seconds': 600,
            'is_completed_today': todaySec >= 600,
            'hours_remaining_42h': hoursRem,
          };
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<List<CommunityModel>> getCommunities({
    String? query,
    String? category,
    bool? mine,
    bool? created,
    String? sort,
    int limit = 40,
    int offset = 0,
  }) =>
      CommunitiesApi.getCommunities(
        query: query,
        category: category,
        mine: mine,
        created: created,
        sort: sort,
        limit: limit,
        offset: offset,
      );

  static Future<CommunityModel?> getCommunity(String idOrSlug) =>
      CommunitiesApi.getCommunity(idOrSlug);

  static Future<CommunityModel?> createCommunity({
    required String name,
    String? description,
    String? category,
    String? avatarUrl,
    String? bannerUrl,
    String? rules,
    bool isPrivate = false,
  }) =>
      CommunitiesApi.createCommunity(
        name: name,
        description: description,
        category: category,
        avatarUrl: avatarUrl,
        bannerUrl: bannerUrl,
        rules: rules,
        isPrivate: isPrivate,
      );

  static Future<Map<String, dynamic>> joinCommunity(String communityId) =>
      CommunitiesApi.joinCommunity(communityId);

  static Future<List<PostModel>> getCommunityPosts(String communityId,
          {int limit = 20,
          int offset = 0,
          String? before,
          String? beforeId,
          bool newsOnly = false}) =>
      CommunitiesApi.getCommunityPosts(communityId,
          limit: limit,
          offset: offset,
          before: before,
          beforeId: beforeId,
          newsOnly: newsOnly);

  static Future<List<Map<String, dynamic>>> getCommunityChatMessages(
    String communityId, {
    int limit = 60,
    String? beforeId,
  }) =>
      CommunitiesApi.getCommunityChatMessages(communityId,
          limit: limit, beforeId: beforeId);

  static Future<Map<String, dynamic>> sendCommunityChatMessage(
    String communityId,
    String content,
  ) =>
      CommunitiesApi.sendCommunityChatMessage(communityId, content);

  static Future<Map<String, dynamic>> getCommunityMembers(
    String idOrSlug, {
    int limit = 80,
    int offset = 0,
    String? query,
  }) =>
      CommunitiesApi.getCommunityMembers(idOrSlug,
          limit: limit, offset: offset, query: query);

  static Future<Map<String, dynamic>> leaveCommunity(String idOrSlug) =>
      CommunitiesApi.leaveCommunity(idOrSlug);

  static Future<CommunityModel?> updateCommunity({
    required String idOrSlug,
    String? name,
    String? description,
    String? category,
    String? avatarUrl,
    String? bannerUrl,
    String? rules,
    bool? isPrivate,
    bool? chatEnabled,
    bool? newsEnabled,
  }) =>
      CommunitiesApi.updateCommunity(
        idOrSlug: idOrSlug,
        name: name,
        description: description,
        category: category,
        avatarUrl: avatarUrl,
        bannerUrl: bannerUrl,
        rules: rules,
        isPrivate: isPrivate,
        chatEnabled: chatEnabled,
        newsEnabled: newsEnabled,
      );

  static Future<bool> deleteCommunity(String idOrSlug) =>
      CommunitiesApi.deleteCommunity(idOrSlug);

  static Future<bool> updateCommunityMemberRole(
          String idOrSlug, String memberId, String role) =>
      CommunitiesApi.updateCommunityMemberRole(idOrSlug, memberId, role);

  static Future<bool> kickCommunityMember(String idOrSlug, String memberId) =>
      CommunitiesApi.kickCommunityMember(idOrSlug, memberId);

  static Future<List<Map<String, dynamic>>> getCommunitySanctions(
          String idOrSlug) =>
      CommunitiesApi.getCommunitySanctions(idOrSlug);

  static Future<Map<String, dynamic>> applyCommunitySanction({
    required String idOrSlug,
    required String memberId,
    required String type,
    required String duration,
    required String reason,
    bool permanent = false,
  }) =>
      CommunitiesApi.applyCommunitySanction(
        idOrSlug: idOrSlug,
        memberId: memberId,
        type: type,
        duration: duration,
        reason: reason,
        permanent: permanent,
      );

  static Future<void> revokeCommunitySanction({
    required String idOrSlug,
    required String memberId,
    required String type,
  }) =>
      CommunitiesApi.revokeCommunitySanction(
        idOrSlug: idOrSlug,
        memberId: memberId,
        type: type,
      );

  static Future<List<Map<String, dynamic>>> getCommunityCategories() =>
      CommunitiesApi.getCommunityCategories();

  static Future<List<Map<String, dynamic>>> getShopThemes() async {
    try {
      final resp = await http
          .get(Uri.parse('$_base/api/catalog/themes'))
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body);
      if (data is List) {
        return List<Map<String, dynamic>>.from(
            data.map((e) => Map<String, dynamic>.from(e as Map)));
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getShopDecorations() async {
    try {
      final resp = await http
          .get(Uri.parse('$_base/api/catalog/decorations'))
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body);
      if (data is List) {
        return List<Map<String, dynamic>>.from(
            data.map((e) => Map<String, dynamic>.from(e as Map)));
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<int> getCoinBalance() async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .get(Uri.parse('$_base/api/coins/balance'), headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return 0;
      final data = jsonDecode(resp.body);
      if (data is Map && data['balance'] != null) {
        return (data['balance'] as num).toInt();
      }
      return 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<List<Map<String, dynamic>>> getShoutouts() async {
    try {
      final resp = await http
          .get(Uri.parse('$_base/api/shoutouts'))
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body);
      if (data is List) {
        return List<Map<String, dynamic>>.from(
            data.map((e) => Map<String, dynamic>.from(e as Map)));
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> getUserInventory() async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .get(Uri.parse('$_base/api/user/inventory'), headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) {
        return const {'decorations': [], 'themes': [], 'badges': []};
      }
      final data = jsonDecode(resp.body);
      if (data is Map) {
        return {
          'decorations': (data['decorations'] as List?) ?? const [],
          'themes': (data['themes'] as List?) ?? const [],
          'badges': (data['badges'] as List?) ?? const [],
        };
      }
    } catch (_) {}
    return const {'decorations': [], 'themes': [], 'badges': []};
  }

  static Future<List<Map<String, dynamic>>> getTrendingHashtags() async {
    List<Map<String, dynamic>> parseHashtags(dynamic data) {
      final rawItems = data is Map
          ? (data['items'] ?? data['hashtags'] ?? data['tags'])
          : data;
      if (rawItems is! List) return [];

      return rawItems
          .map((item) {
            final value = item is Map
                ? (item['hashtag'] ?? item['tag'] ?? item['name'] ?? '')
                : item;
            final hashtag =
                value.toString().trim().replaceFirst(RegExp(r'^#'), '');
            final countValue = item is Map ? item['count'] : null;
            final count = countValue is int
                ? countValue
                : int.tryParse(countValue?.toString() ?? '0') ?? 0;
            return {
              'hashtag': hashtag,
              'tag': hashtag,
              'name': hashtag,
              'count': count,
            };
          })
          .where((item) => (item['hashtag'] as String).isNotEmpty)
          .toList();
    }

    for (final endpoint in [
      '$_base/api/trending-hashtags',
      '$_base/api/search/suggestions?limit=15',
    ]) {
      try {
        final resp = await http
            .get(Uri.parse(endpoint))
            .timeout(const Duration(seconds: 10));
        if (resp.statusCode != 200) continue;
        final hashtags = parseHashtags(jsonDecode(resp.body));
        if (hashtags.isNotEmpty) return hashtags;
      } catch (_) {
      }
    }
    return [];
  }

  static Future<List<ConversationModel>> getConversations(String userId) =>
      ChatApi.getConversations(userId);

  static Future<String> getGroupInvitePrivacy() =>
      ChatApi.getGroupInvitePrivacy();

  static Future<void> setGroupInvitePrivacy(String privacy) =>
      ChatApi.setGroupInvitePrivacy(privacy);

  static Future<void> updateConversationPreferences(
    String conversationId, {
    bool? isPinned,
    bool? isArchived,
    bool? isMuted,
  }) =>
      ChatApi.updateConversationPreferences(
        conversationId,
        isPinned: isPinned,
        isArchived: isArchived,
        isMuted: isMuted,
      );

  static Future<ConversationModel?> getOrCreateConversation({
    required String user1Id,
    required String user2Id,
  }) =>
      ChatApi.getOrCreateConversation(user1Id: user1Id, user2Id: user2Id);

  static Future<ConversationModel> startConversation(
          String targetUserId, String currentUserId) =>
      ChatApi.startConversation(targetUserId, currentUserId);

  static Future<ConversationModel?> createGroupConversation({
    required String name,
    required List<String> memberIds,
    String? avatarUrl,
  }) =>
      ChatApi.createGroupConversation(
        name: name,
        memberIds: memberIds,
        avatarUrl: avatarUrl,
      );

  static Future<void> reportConversation({
    required String conversationId,
    required String reportedUserId,
    required String reason,
    String? details,
  }) =>
      ChatApi.reportConversation(
        conversationId: conversationId,
        reportedUserId: reportedUserId,
        reason: reason,
        details: details,
      );

  static Future<List<MessageModel>> getMessages(String conversationId) =>
      ChatApi.getMessages(conversationId);

  static Future<List<MessageModel>> getReportedChatMessages(
          String conversationId,
          {int limit = 8}) =>
      ChatApi.getReportedChatMessages(conversationId, limit: limit);

  static Future<Map<String, dynamic>> getConversationBundle(
          String conversationId,
          {String? before,
          String? beforeId}) =>
      ChatApi.getConversationBundle(conversationId,
          before: before, beforeId: beforeId);

  static Future<void> sendMessage(
    String conversationId,
    String content, {
    String? stickerUrl,
    String? stickerType,
    String? mediaUrl,
    String? mediaType,
    int? mediaDuration,
    String? replyToId,
    String? replyToAuthor,
    String? replyToSnippet,
  }) =>
      ChatApi.sendMessage(
        conversationId,
        content,
        stickerUrl: stickerUrl,
        stickerType: stickerType,
        mediaUrl: mediaUrl,
        mediaType: mediaType,
        mediaDuration: mediaDuration,
        replyToId: replyToId,
        replyToAuthor: replyToAuthor,
        replyToSnippet: replyToSnippet,
      );

  static Future<void> toggleMessageReaction(String messageId, String emoji) =>
      ChatApi.toggleMessageReaction(messageId, emoji);

  static Future<void> pinMessage(String conversationId, String? messageId) =>
      ChatApi.pinMessage(conversationId, messageId);

  static Future<void> editMessage(String messageId, String content) =>
      ChatApi.editMessage(messageId, content);

  static Future<void> updateGroupInfo(
    String conversationId, {
    String? name,
    String? avatarUrl,
    String? description,
  }) =>
      ChatApi.updateGroupInfo(
        conversationId,
        name: name,
        avatarUrl: avatarUrl,
        description: description,
      );

  static Future<void> transferGroupAdmin(
          String conversationId, String memberId) =>
      ChatApi.transferGroupAdmin(conversationId, memberId);

  static Future<void> addGroupMembers(
          String conversationId, List<String> memberIds) =>
      ChatApi.addGroupMembers(conversationId, memberIds);

  static Future<void> removeGroupMember(
          String conversationId, String targetUserId) =>
      ChatApi.removeGroupMember(conversationId, targetUserId);

  static Future<void> leaveGroup(String conversationId) =>
      ChatApi.leaveGroup(conversationId);

  static Future<void> markConversationAsRead(String conversationId) =>
      ChatApi.markConversationAsRead(conversationId);

  static Future<bool> acceptDmRequest(String conversationId) =>
      ChatApi.acceptDmRequest(conversationId);

  static Future<bool> rejectDmRequest(String conversationId) =>
      ChatApi.rejectDmRequest(conversationId);

  static Future<bool> blockUser(String userId) => BlocksApi.blockUser(userId);
  static Future<bool> unblockUser(String userId) =>
      BlocksApi.unblockUser(userId);
  static Future<List<UserModel>> getBlockedUsers() =>
      BlocksApi.getBlockedUsers();

  static Future<Map<String, dynamic>?> exportUserData() =>
      UsersApi.exportUserData();

  static Future<String?> uploadToKiruxStorage(
    dynamic file, {
    required String bucket,
    bool throwOnError = false,
    dio.CancelToken? cancelToken,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    if (file is Uint8List &&
        (bucket == AppConfig.bucketAvatars ||
            bucket == AppConfig.bucketBanners ||
            bucket == AppConfig.bucketStickers) &&
        (cancelToken != null || onSendProgress != null)) {
      return _uploadProfileMediaWithProgress(
        file,
        bucket: bucket,
        throwOnError: throwOnError,
        cancelToken: cancelToken,
        onSendProgress: onSendProgress,
      );
    }
    try {
      Uint8List? bytes;
      XFile? streamFile;
      int? streamLength;
      String fileName;
      Uint8List prefix;

      if (file is Uint8List) {
        bytes = file;
        prefix = bytes.length > 16 ? bytes.sublist(0, 16) : bytes;
        final detectedExtension = _uploadExtensionFromPrefix(prefix);
        final fallbackExtension =
            bucket == AppConfig.bucketStickers ? '.png' : '.jpg';
        fileName =
            '${DateTime.now().millisecondsSinceEpoch}${detectedExtension ?? fallbackExtension}';
      } else if (file is XFile) {
        streamFile = file;
        streamLength = await file.length();
        fileName = file.name;
        if (!fileName.contains('.')) {
          final p = file.path;
          if (p.contains('.')) {
            fileName = p.split('/').last.split('\\').last;
          } else {
            fileName =
                '${DateTime.now().millisecondsSinceEpoch}.${bucket == AppConfig.bucketStickers ? 'png' : 'jpg'}';
          }
        }
        prefix = await _readUploadPrefix(file, streamLength);
      } else {
        final fileBytes = (await (file as dynamic).readAsBytes()) as Uint8List;
        bytes = fileBytes;
        final pathStr = (file.path ?? file.name ?? 'file.jpg').toString();
        fileName = pathStr.split('/').last.split('\\').last;
        prefix = fileBytes.length > 16 ? fileBytes.sublist(0, 16) : fileBytes;
      }

      final detectedExtension = _uploadExtensionFromPrefix(prefix);
      if (detectedExtension != null) {
        fileName = _replaceUploadExtension(fileName, detectedExtension);
      }
      const imageOnlyBuckets = {'avatars', 'banners', 'stickers'};
      const imageExtensions = {'.jpg', '.png', '.webp', '.gif'};
      final requiresKnownMedia = imageOnlyBuckets.contains(bucket) ||
          bucket == AppConfig.bucketPosts ||
          bucket == AppConfig.bucketDms;
      if (requiresKnownMedia && detectedExtension == null) {
        throw const MediaUploadException(
          'El formato del archivo no se reconoce. Usa JPG, PNG, WebP o GIF para imágenes; MP4, MOV o WebM para vídeos.',
        );
      }
      if (requiresKnownMedia &&
          (detectedExtension == '.heic' || detectedExtension == '.avif')) {
        throw const MediaUploadException(
          'Este formato no se puede publicar todavía. Convierte la imagen a JPG o PNG e inténtalo otra vez.',
        );
      }
      if (imageOnlyBuckets.contains(bucket) &&
          !imageExtensions.contains(detectedExtension)) {
        throw const MediaUploadException(
          'Este espacio solo admite imágenes JPG, PNG, WebP o GIF.',
        );
      }

      final lowerName = fileName.toLowerCase();
      MediaType mediaType;
      if (lowerName.endsWith('.png')) {
        mediaType = MediaType('image', 'png');
      } else if (lowerName.endsWith('.jpg') || lowerName.endsWith('.jpeg')) {
        mediaType = MediaType('image', 'jpeg');
      } else if (lowerName.endsWith('.webp')) {
        mediaType = MediaType('image', 'webp');
      } else if (lowerName.endsWith('.gif')) {
        mediaType = MediaType('image', 'gif');
      } else if (lowerName.endsWith('.mp4')) {
        mediaType = MediaType('video', 'mp4');
      } else if (lowerName.endsWith('.mov')) {
        mediaType = MediaType('video', 'quicktime');
      } else if (lowerName.endsWith('.webm')) {
        mediaType = MediaType('video', 'webm');
      } else if (lowerName.endsWith('.apk')) {
        mediaType = MediaType('application', 'vnd.android.package-archive');
      } else if (lowerName.endsWith('.m4a')) {
        mediaType = MediaType('audio', 'm4a');
      } else if (lowerName.endsWith('.mp3')) {
        mediaType = MediaType('audio', 'mpeg');
      } else if (lowerName.endsWith('.aac')) {
        mediaType = MediaType('audio', 'aac');
      } else if (lowerName.endsWith('.wav')) {
        mediaType = MediaType('audio', 'wav');
      } else if (lowerName.endsWith('.ogg')) {
        mediaType = MediaType('audio', 'ogg');
      } else {
        if (!lowerName.contains('.')) {
          fileName = '$fileName.jpg';
        }
        mediaType = MediaType('image', 'jpeg');
      }

      final resp = await ApiClient.authenticatedRequest((headers) async {
        final request = http.MultipartRequest(
            'POST',
            Uri.parse('$_base/api/upload')
                .replace(queryParameters: {'bucket': bucket}));
        request.headers.addAll(headers);
        request.fields['bucket'] = bucket;
        if (streamFile != null && streamLength != null) {
          request.files.add(http.MultipartFile(
            'file',
            streamFile.openRead(),
            streamLength,
            filename: fileName,
            contentType: mediaType,
          ));
        } else {
          request.files.add(http.MultipartFile.fromBytes(
            'file',
            bytes!,
            filename: fileName,
            contentType: mediaType,
          ));
        }
        final streamed = await request.send().timeout(
              mediaType.type == 'video'
                  ? const Duration(minutes: 5)
                  : const Duration(seconds: 45),
            );
        return http.Response.fromStream(streamed);
      }, json: false);

      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final url = data['url']?.toString();
        if (url != null && url.isNotEmpty) return url;
        throw const MediaUploadException(
          'El servidor terminó la carga, pero no devolvió la dirección del archivo.',
        );
      } else {
        final message = _uploadErrorMessage(resp);
        debugPrint(
            '[KiruxStorage] Upload failed (${resp.statusCode}): $message');
        if (throwOnError) throw MediaUploadException(message);
        return null;
      }
    } catch (e) {
      debugPrint('[KiruxStorage] Upload error: $e');
      if (throwOnError) {
        if (e is MediaUploadException) rethrow;
        throw const MediaUploadException(
          'No se pudo conectar con el servicio de archivos. Comprueba tu conexión e inténtalo otra vez.',
        );
      }
      return null;
    }
  }

  static Future<String?> _uploadProfileMediaWithProgress(
    Uint8List bytes, {
    required String bucket,
    required bool throwOnError,
    dio.CancelToken? cancelToken,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    final client = dio.Dio(dio.BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      sendTimeout: const Duration(seconds: 60),
      receiveTimeout: const Duration(seconds: 45),
    ));
    try {
      if (bytes.isEmpty) {
        throw const MediaUploadException('La imagen está vacía.');
      }
      final extension = _uploadExtensionFromPrefix(bytes);
      if (extension == null ||
          !const {'.jpg', '.png', '.webp', '.gif'}.contains(extension)) {
        throw MediaUploadException(bucket == AppConfig.bucketStickers
            ? 'Usa una imagen JPG, PNG, WebP o GIF para el sticker.'
            : 'Usa una imagen JPG, PNG, WebP o GIF para el perfil.');
      }
      final prefix = bucket == AppConfig.bucketStickers ? 'sticker' : 'profile';
      final fileName =
          '${prefix}_${DateTime.now().millisecondsSinceEpoch}$extension';
      final uri = Uri.parse('$_base/api/upload')
          .replace(queryParameters: {'bucket': bucket});

      final response = await ApiClient.authenticatedRequest((headers) async {
        final result = await client.postUri<dynamic>(
          uri,
          data: dio.FormData.fromMap({
            'bucket': bucket,
            'file': dio.MultipartFile.fromBytes(
              bytes,
              filename: fileName,
              contentType: MediaType('image', extension.substring(1)),
            ),
          }),
          options: dio.Options(
            headers: headers,
            contentType: 'multipart/form-data',
            validateStatus: (status) => status != null && status < 600,
          ),
          cancelToken: cancelToken,
          onSendProgress: onSendProgress,
        );
        final body = result.data is String
            ? result.data as String
            : jsonEncode(result.data ?? <String, dynamic>{});
        return http.Response(body, result.statusCode ?? 500);
      }, json: false);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final url = data['url']?.toString();
        if (url != null && url.isNotEmpty) return url;
        throw const MediaUploadException(
          'La carga terminó, pero el servidor no devolvió la dirección de la imagen.',
        );
      }
      throw MediaUploadException(_uploadErrorMessage(response));
    } catch (error) {
      if (error is dio.DioException && dio.CancelToken.isCancel(error)) {
        rethrow;
      }
      debugPrint('[KiruxStorage] Profile media upload error: $error');
      if (!throwOnError) return null;
      if (error is MediaUploadException) rethrow;
      if (error is dio.DioException && error.response?.statusCode != null) {
        final body = error.response?.data;
        final response = http.Response(
          body is String ? body : jsonEncode(body ?? <String, dynamic>{}),
          error.response!.statusCode!,
        );
        throw MediaUploadException(_uploadErrorMessage(response));
      }
      throw const MediaUploadException(
        'No se pudo subir la imagen. Comprueba la conexión e inténtalo de nuevo.',
      );
    } finally {
      client.close(force: true);
    }
  }

  static Future<String?> uploadImage(dynamic imageFile,
          {bool throwOnError = false,
          void Function(int sent, int total)? onSendProgress}) =>
      uploadToKiruxStorage(imageFile,
          bucket: AppConfig.bucketPosts,
          throwOnError: throwOnError,
          onSendProgress: onSendProgress);
  static Future<String?> uploadVideo(dynamic videoFile,
          {bool throwOnError = false,
          void Function(int sent, int total)? onSendProgress}) =>
      uploadToKiruxStorage(videoFile,
          bucket: AppConfig.bucketPosts,
          throwOnError: throwOnError,
          onSendProgress: onSendProgress);
  static Future<String?> uploadAvatar(dynamic imageFile,
          {bool throwOnError = false,
          dio.CancelToken? cancelToken,
          void Function(int sent, int total)? onSendProgress}) =>
      uploadToKiruxStorage(imageFile,
          bucket: AppConfig.bucketAvatars,
          throwOnError: throwOnError,
          cancelToken: cancelToken,
          onSendProgress: onSendProgress);
  static Future<String?> uploadBanner(dynamic imageFile,
          {bool throwOnError = false,
          dio.CancelToken? cancelToken,
          void Function(int sent, int total)? onSendProgress}) =>
      uploadToKiruxStorage(imageFile,
          bucket: AppConfig.bucketBanners,
          throwOnError: throwOnError,
          cancelToken: cancelToken,
          onSendProgress: onSendProgress);
  static Future<String?> uploadCommunityMedia(dynamic imageFile,
          {bool throwOnError = false,
          dio.CancelToken? cancelToken,
          void Function(int sent, int total)? onSendProgress}) =>
      uploadToKiruxStorage(imageFile,
          bucket: AppConfig.bucketCommunities,
          throwOnError: throwOnError,
          cancelToken: cancelToken,
          onSendProgress: onSendProgress);
  static Future<String?> uploadSticker(dynamic imageFile,
          {bool throwOnError = false,
          void Function(int sent, int total)? onSendProgress}) =>
      uploadToKiruxStorage(imageFile,
          bucket: AppConfig.bucketStickers,
          throwOnError: throwOnError,
          onSendProgress: onSendProgress);
  static Future<String?> uploadApp(dynamic file, {bool throwOnError = false}) =>
      uploadToKiruxStorage(file,
          bucket: AppConfig.bucketApps, throwOnError: throwOnError);

  static Future<List<Map<String, dynamic>>> getApprovedStickers(
          {bool forceRefresh = false}) =>
      StickersApi.getApprovedStickers(forceRefresh: forceRefresh);

  static Future<Map<String, dynamic>> getStickerLibrary(
          {bool forceRefresh = false}) =>
      StickersApi.getUserLibrary(forceRefresh: forceRefresh);

  static Future<Map<String, dynamic>> saveStickerLibrary(
          Map<String, dynamic> library) =>
      StickersApi.saveUserLibrary(library);

  static Future<void> recordStickerUse(String stickerId) =>
      StickersApi.recordUse(stickerId);

  static Future<void> reportSticker(String stickerId, String reason,
          {String? details}) =>
      StickersApi.reportSticker(stickerId, reason, details: details);

  static Future<List<Map<String, dynamic>>> getPendingStickers() =>
      StickersApi.getPendingStickers();

  static Future<void> submitStickerReview({
    required String url,
    required String type,
    String? name,
    List<String>? tags,
  }) =>
      StickersApi.submitStickerReview(
          url: url, type: type, name: name, tags: tags);

  static Future<void> reviewSticker(String reviewId, String status,
          {String? customName, List<String>? customTags}) =>
      StickersApi.reviewSticker(reviewId, status,
          customName: customName, customTags: customTags);

  static Future<void> approveSticker(String reviewId,
          {String? customName, List<String>? customTags}) =>
      StickersApi.approveSticker(reviewId,
          customName: customName, customTags: customTags);

  static Future<void> rejectSticker(String reviewId) =>
      StickersApi.rejectSticker(reviewId);

  static Future<void> deleteApprovedSticker(String stickerId) =>
      StickersApi.deleteApprovedSticker(stickerId);

  static Future<BookmarkPage> getBookmarks(
    String userId, {
    int limit = 30,
    int offset = 0,
    String? before,
    String? beforeId,
  }) async {
    try {
      final headers = await _authHeaders(json: false);
      final uri = Uri.parse('$_base/api/bookmarks').replace(
        queryParameters: {
          'limit': limit.toString(),
          if (offset > 0) 'offset': offset.toString(),
          if (before != null && before.isNotEmpty) 'before': before,
          if (beforeId != null && beforeId.isNotEmpty) 'beforeId': beforeId,
        },
      );
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
      _checkUnauthorized(resp);
      if (resp.statusCode != 200) {
        return const BookmarkPage(posts: [], hasMore: false);
      }
      final data = jsonDecode(resp.body);
      final response =
          data is Map<String, dynamic> ? data : const <String, dynamic>{};
      final List list =
          data is List ? data : (response['bookmarks'] as List? ?? []);
      final uid = await _getUid();
      final posts = list.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        if (m['profiles'] is Map) {
          final prof = m['profiles'] as Map<String, dynamic>;
          prof['avatar_url'] = _fixAvatar(prof['avatar_url'] as String?);
        }
        m['likeCount'] ??= 0;
        m['commentCount'] ??= 0;
        m['userHasLiked'] ??= false;
        m['isOwnPost'] = m['user_id']?.toString() == uid;
        return PostModel.fromJson(m);
      }).toList();
      return BookmarkPage(
        posts: posts,
        hasMore: response.containsKey('hasMore')
            ? response['hasMore'] == true
            : posts.length >= limit,
        before: response['nextBefore']?.toString(),
        beforeId: response['nextBeforeId']?.toString(),
        nextOffset: !response.containsKey('hasMore') && posts.length >= limit
            ? offset + posts.length
            : null,
      );
    } catch (e) {
      debugPrint('getBookmarks error: $e');
      return const BookmarkPage(posts: [], hasMore: false);
    }
  }

  static Future<bool> isBookmarked(String postId) async {
    try {
      final headers = await _authHeaders(json: false);
      final resp = await http
          .get(Uri.parse('$_base/api/bookmarks/check/$postId'),
              headers: headers)
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return false;
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      return data['bookmarked'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> toggleBookmark(String postId) async {
    try {
      final resp = await ApiClient.authenticatedRequest(
        (headers) => http
            .post(
              Uri.parse('$_base/api/bookmarks'),
              headers: headers,
              body: jsonEncode({'postId': postId}),
            )
            .timeout(const Duration(seconds: 10)),
      );
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        return data['bookmarked'] == true;
      }
      String? message;
      try {
        final data = jsonDecode(resp.body);
        if (data is Map) message = data['error']?.toString();
      } catch (_) {}
      throw Exception(
          message ?? 'No se pudo actualizar Guardados (${resp.statusCode})');
    } catch (e) {
      debugPrint('[ApiService] toggleBookmark error: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> getAdminStats() =>
      AdminApi.getAdminStats();
  static Future<Map<String, dynamic>> getAdminUsersPage({
    String query = '',
    String status = '',
    String role = '',
    int page = 1,
    int limit = 25,
  }) =>
      AdminApi.getAdminUsersPage(
          query: query, status: status, role: role, page: page, limit: limit);
  static Future<List<UserModel>> getAdminUsers({String query = ''}) =>
      AdminApi.getAdminUsers(query: query);
  static Future<List<Map<String, dynamic>>> getAdminPosts() =>
      AdminApi.getAdminPosts();
  static Future<List<Map<String, dynamic>>> getAdminAnonymousPosts() =>
      AdminApi.getAdminAnonymousPosts();
  static Future<void> adminBanUser(String userId,
          {int hours = 24,
          String reason = 'Violación de normas',
          String? targetUsername}) =>
      AdminApi.adminBanUser(userId,
          hours: hours, reason: reason, targetUsername: targetUsername);
  static Future<void> adminUnbanUser(String userId, {String? targetUsername}) =>
      AdminApi.adminUnbanUser(userId, targetUsername: targetUsername);
  static Future<void> adminVerifyUser(String userId,
          {required bool value, String? targetUsername}) =>
      AdminApi.adminVerifyUser(userId,
          value: value, targetUsername: targetUsername);
  static Future<void> adminSetStaffRole(String userId, StaffRole newRole,
          {String? targetUsername}) =>
      AdminApi.adminSetStaffRole(userId, newRole,
          targetUsername: targetUsername);
  static Future<void> adminToggleBetatester(String userId,
          {String? targetUsername}) =>
      AdminApi.adminToggleBetatester(userId, targetUsername: targetUsername);
  static Future<void> adminToggleSponsor(String userId,
          {String? targetUsername}) =>
      AdminApi.adminToggleSponsor(userId, targetUsername: targetUsername);
  static Future<void> adminDeletePost(String postId,
          {String? postContent, String? authorUsername}) =>
      AdminApi.adminDeletePost(postId,
          postContent: postContent, authorUsername: authorUsername);
  static Future<List<Map<String, dynamic>>> getAdminReports(
          {String status = 'pending'}) =>
      AdminApi.getAdminReports(status: status);
  static Future<Map<String, dynamic>> getAdminReportsPage({
    String status = 'pending',
    String type = '',
    String query = '',
    int page = 1,
    int limit = 20,
  }) =>
      AdminApi.getAdminReportsPage(
          status: status, type: type, query: query, page: page, limit: limit);
  static Future<void> adminResolveReportWithAction(
          {required String reportId,
          required String action,
          String? status,
          String? reason,
          String? notifyMessage}) =>
      AdminApi.adminResolveReportWithAction(
          reportId: reportId,
          action: action,
          status: status,
          reason: reason,
          notifyMessage: notifyMessage);
  static Future<void> adminDeleteUser(String userId,
          {String? targetUsername}) =>
      AdminApi.adminDeleteUser(userId, targetUsername: targetUsername);
  static Future<List<Map<String, dynamic>>> getAdminAds() =>
      AdminApi.getAdminAds();
  static Future<void> deleteAdminAd(String adId) =>
      AdminApi.deleteAdminAd(adId);
  static Future<Map<String, dynamic>> getAdminSettings() =>
      AdminApi.getAdminSettings();
  static Future<void> saveAdminSettings(Map<String, dynamic> settings) =>
      AdminApi.saveAdminSettings(settings);
  static Future<bool> adminForceUserPasswordReset(String userId) =>
      AdminApi.adminForceUserPasswordReset(userId);

  static Future<List<Map<String, dynamic>>> getAuditLogs(
          {String? action, int limit = 60}) =>
      AdminApi.getAuditLogs(action: action, limit: limit);
  static Future<Map<String, dynamic>> getAuditLogsPage({
    String? action,
    String query = '',
    String? from,
    String? to,
    int page = 1,
    int limit = 60,
  }) =>
      AdminApi.getAuditLogsPage(
          action: action,
          query: query,
          from: from,
          to: to,
          page: page,
          limit: limit);
  static Future<Map<String, dynamic>> getAppUpdateConfig({bool? isBeta}) =>
      AdminApi.getAppUpdateConfig(isBeta: isBeta);
  static Future<void> saveAppUpdateConfig(Map<String, dynamic> config) =>
      AdminApi.saveAppUpdateConfig(config);
  static Future<void> adminPublishUpdate(String content,
          {String? version, int? build}) =>
      AdminApi.adminPublishUpdate(content, version: version, build: build);
  static Future<void> adminBroadcastAnnouncement(
          {required String title, required String message}) =>
      AdminApi.adminBroadcastAnnouncement(title: title, message: message);
  static Future<void> adminBroadcastSystemNotification(
          {required String type,
          required String title,
          required String message}) =>
      AdminApi.adminBroadcastSystemNotification(
          type: type, title: title, message: message);
  static Future<Map<String, dynamic>> broadcastEmailAnnouncement(
          {required String type, String? title, required String message}) =>
      AdminApi.broadcastEmailAnnouncement(
          type: type, title: title, message: message);
  static Future<Map<String, dynamic>> broadcastMaintenanceNotification(
          String message,
          {bool sendEmail = false}) =>
      AdminApi.broadcastMaintenanceNotification(message, sendEmail: sendEmail);
  static Future<Map<String, dynamic>> adminForceAllUsersPasswordReset(
          {String reason = 'Auditoría', bool notifyUsers = true}) =>
      AdminApi.adminForceAllUsersPasswordReset(
          reason: reason, notifyUsers: notifyUsers);

  static Future<void> toggleAdminAd(String adId, bool isActive) =>
      AdminApi.toggleAdminAd(adId, isActive);
  static Future<void> createAdminAd(
          {required String title,
          required String content,
          String? imageUrl,
          String? targetUrl,
          String type = 'banner',
          int? daysDuration,
          bool sendNotification = true}) =>
      AdminApi.createAdminAd(
          title: title,
          content: content,
          imageUrl: imageUrl,
          targetUrl: targetUrl,
          type: type,
          daysDuration: daysDuration,
          sendNotification: sendNotification);
  static Future<Map<String, int>> getPostLikeCounts(List<String> postIds) =>
      AdminApi.getPostLikeCounts(postIds);
  static Future<Map<String, int>> getPostCommentCounts(List<String> postIds) =>
      AdminApi.getPostCommentCounts(postIds);
  static Future<void> resolveReport(String reportId,
          [String status = 'resolved']) =>
      AdminApi.resolveReport(reportId, status);

  static String get _recoveryServiceUrl => AppConfig.backendUrl;

  static Future<Map<String, dynamic>> sendRecoveryEmail(String identifier,
      {String? providedEmail}) async {
    try {
      final reqBody = <String, dynamic>{
        'email': identifier.trim().toLowerCase(),
      };
      if (providedEmail != null && providedEmail.trim().isNotEmpty) {
        reqBody['providedEmail'] = providedEmail.trim().toLowerCase();
      }
      final resp = await http
          .post(
            Uri.parse('$_recoveryServiceUrl/api/auth/send-recovery-code'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(reqBody),
          )
          .timeout(const Duration(seconds: 20));

      final rawBody = resp.body.trim();
      dynamic decoded;
      try {
        decoded = jsonDecode(rawBody);
      } catch (_) {
        if (resp.statusCode == 404 || rawBody.startsWith('<')) {
          return {
            'success': false,
            'error':
                'El servicio de recuperación no está disponible. Contacta con soporte.',
          };
        }
        return {
          'success': false,
          'error': 'Respuesta no válida del servidor (HTTP ${resp.statusCode})',
        };
      }

      final data =
          decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
      if (resp.statusCode >= 200 &&
          resp.statusCode < 300 &&
          data['success'] == true) {
        return {
          'success': true,
          'message': data['message'] ?? 'Código enviado con éxito',
          'devCode': data['devCode'],
          'targetEmail': data['targetEmail'],
          'maskedEmail': data['maskedEmail'],
        };
      } else if (data['needsEmail'] == true) {
        return {
          'success': false,
          'needsEmail': true,
          'username': data['username']?.toString() ?? identifier,
          'message': data['message'] ??
              'Tu cuenta no tiene un correo asignado. Introduce tu correo.',
          'error': data['message'] ?? 'Introduce tu correo',
        };
      } else {
        return {
          'success': false,
          'error':
              data['error'] ?? 'No se pudo enviar el correo de recuperación'
        };
      }
    } on TimeoutException {
      return {
        'success': false,
        'error':
            'Tiempo de espera agotado al enviar el correo de recuperación. Inténtalo de nuevo.'
      };
    } catch (e) {
      return {
        'success': false,
        'error': 'Error de conexión con el servicio de correo: $e'
      };
    }
  }

  static Future<Map<String, dynamic>> verifyRecoveryCode(
      {required String email, required String code}) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$_recoveryServiceUrl/api/auth/verify-recovery-code'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(
                {'email': email.trim().toLowerCase(), 'code': code.trim()}),
          )
          .timeout(const Duration(seconds: 20));

      final rawBody = resp.body.trim();
      dynamic decoded;
      try {
        decoded = jsonDecode(rawBody);
      } catch (_) {
        if (resp.statusCode == 404 || rawBody.startsWith('<')) {
          return {
            'success': false,
            'error':
                'El endpoint de verificación no está disponible en el servidor remoto.',
          };
        }
        return {
          'success': false,
          'error': 'Respuesta no válida del servidor (HTTP ${resp.statusCode})',
        };
      }

      final data =
          decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
      if (resp.statusCode >= 200 &&
          resp.statusCode < 300 &&
          data['success'] == true) {
        return {'success': true, 'resetToken': data['resetToken']};
      } else {
        return {
          'success': false,
          'error': data['error'] ??
              'El código introducido no es válido o ha expirado'
        };
      }
    } catch (e) {
      return {'success': false, 'error': 'Error de conexión: $e'};
    }
  }

  static Future<Map<String, dynamic>> resetPasswordWithCode({
    required String email,
    required String resetToken,
    required String newPassword,
  }) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$_recoveryServiceUrl/api/auth/reset-password'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email.trim().toLowerCase(),
              'resetToken': resetToken,
              'newPassword': newPassword,
            }),
          )
          .timeout(const Duration(seconds: 20));

      final rawBody = resp.body.trim();
      dynamic decoded;
      try {
        decoded = jsonDecode(rawBody);
      } catch (_) {
        if (resp.statusCode == 404 || rawBody.startsWith('<')) {
          return {
            'success': false,
            'error':
                'El endpoint de restablecimiento no está disponible en el servidor remoto.',
          };
        }
        return {
          'success': false,
          'error': 'Respuesta no válida del servidor (HTTP ${resp.statusCode})',
        };
      }

      final data =
          decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
      if (resp.statusCode >= 200 &&
          resp.statusCode < 300 &&
          data['success'] == true) {
        return {
          'success': true,
          'message': data['message'] ?? 'Contraseña restablecida exitosamente'
        };
      } else {
        return {
          'success': false,
          'error': data['error'] ?? 'No se pudo restablecer la contraseña'
        };
      }
    } catch (e) {
      return {'success': false, 'error': 'Error de conexión: $e'};
    }
  }

  static Future<bool> isPasswordRecoveryEnabled() async {
    try {
      final resp = await http
          .get(Uri.parse('$_base/api/public/modules'))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        if (data.containsKey('security')) {
          final sec = data['security'];
          if (sec is Map && sec.containsKey('password_recovery_enabled')) {
            return sec['password_recovery_enabled'] == true;
          }
        }
        if (data.containsKey('modules')) {
          final mods = data['modules'];
          if (mods is Map && mods.containsKey('password_recovery')) {
            return mods['password_recovery'] == true;
          }
        }
      }
    } catch (_) {}
    return true;
  }

  static Future<bool> setPasswordRecoveryEnabled(bool enabled) async {
    try {
      final headers = await _authHeaders();
      http
          .post(
            Uri.parse('$_base/api/admin/security/password-recovery'),
            headers: headers,
            body: jsonEncode({'enabled': enabled}),
          )
          .timeout(const Duration(seconds: 10))
          .catchError((_) => http.Response('{}', 500));

      final current = await getAdminSettings();
      final sec = Map<String, dynamic>.from(current['security'] ?? {});
      sec['password_recovery_enabled'] = enabled;
      final mods = Map<String, dynamic>.from(current['modules'] ?? {});
      mods['password_recovery'] = enabled;
      await saveAdminSettings({
        ...current,
        'security': sec,
        'modules': mods,
      });

      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> getMaintenanceStatus() =>
      AdminApi.getMaintenanceStatus();
  static Future<Map<String, dynamic>> setMaintenanceMode(
    bool enabled,
    String message, {
    String? scheduledStart,
    String? scheduledEnd,
  }) =>
      AdminApi.setMaintenanceMode(
        enabled,
        message,
        scheduledStart: scheduledStart,
        scheduledEnd: scheduledEnd,
      );
  static Future<Map<String, dynamic>> grantEmeralds({
    required String identifier,
    required int amount,
    String? reason,
  }) =>
      AdminApi.grantEmeralds(
        identifier: identifier,
        amount: amount,
        reason: reason,
      );
  static Future<Map<String, dynamic>> sendAdminEmail({
    required String mode,
    String? from,
    String? to,
    required String subject,
    required String message,
  }) =>
      AdminApi.sendAdminEmail(
        mode: mode,
        from: from,
        to: to,
        subject: subject,
        message: message,
      );
  static Future<List<Map<String, dynamic>>> getActiveAds() =>
      AdminApi.getActiveAds();
  static Future<Map<String, dynamic>>
      checkGlobalPasswordResetRequirement() async {
    try {
      final resp = await http
          .get(Uri.parse('$_base/api/public/modules'))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        if (data.containsKey('security')) {
          final sec = data['security'];
          if (sec is Map) return Map<String, dynamic>.from(sec);
        }
      }
    } catch (_) {}
    return {};
  }

  static Future<Map<String, dynamic>> getSecuritySettings(String userId) async {
    try {
      final headers = await _authHeaders(json: false);
      final resp = await http
          .get(Uri.parse('$_base/api/profiles/$userId/security'),
              headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        return Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('getSecuritySettings error: $e');
    }
    return {};
  }

  static Future<bool> verify2FACode(
      {required String userId,
      required String enteredCode,
      String? method}) async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .post(
            Uri.parse('$_base/api/auth/verify-2fa'),
            headers: headers,
            body: jsonEncode({
              'userId': userId,
              'code': enteredCode,
              if (method != null) 'method': method
            }),
          )
          .timeout(const Duration(seconds: 10));
      return resp.statusCode == 200;
    } catch (e) {
      if (kDebugMode) debugPrint('verify2FACode error: $e');
      return false;
    }
  }

  static Future<bool> enable2FA(
      {required String pin,
      required List<String> backupCodes,
      required String phone}) async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .post(
            Uri.parse('$_base/api/auth/enable-2fa'),
            headers: headers,
            body: jsonEncode(
                {'pin': pin, 'backupCodes': backupCodes, 'phone': phone}),
          )
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200) return false;
      final data = jsonDecode(resp.body);
      if (data is! Map || data['session'] is! Map) return false;
      await AuthService.instance?.acceptSecuritySession(
          Map<String, dynamic>.from(data['session'] as Map));
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('enable2FA error: $e');
      return false;
    }
  }

  static Future<bool> disable2FA() async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .post(Uri.parse('$_base/api/auth/disable-2fa'), headers: headers)
          .timeout(const Duration(seconds: 10));
      return resp.statusCode == 200;
    } catch (e) {
      if (kDebugMode) debugPrint('disable2FA error: $e');
      return false;
    }
  }

  static List<String> generateBackupCodes({int count = 8}) {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random.secure();
    String part() =>
        List.generate(4, (_) => chars[random.nextInt(chars.length)]).join();
    final codes = <String>{};
    while (codes.length < count) {
      codes.add('KX-${part()}-${part()}');
    }
    return codes.toList();
  }

  static Future<Map<String, dynamic>?> getAdsterraConfig() => AdminApi.getAdsterraConfig();
  static Future<void> registerAdImpression(String adId) => AdminApi.registerAdImpression(adId);
  static Future<void> registerAdClick(String adId) => AdminApi.registerAdClick(adId);
}

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/post/post_model.dart';
import '../../models/post/comment_model.dart';
import '../../models/post/poll_model.dart';
import 'api_client.dart';
import 'api_service.dart';

/// API de Posts: feed, publicaciones, likes, comentarios, encuestas y marcadores.
class PostsApi {
  static String get _base => ApiClient.baseUrl;
  static Future<Map<String, String>> _authHeaders({bool json = true}) =>
      ApiClient.authHeaders(json: json);
  static Future<T> _retry<T>(Future<T> Function() fn, {int maxRetries = 2}) =>
      ApiClient.retry(fn, maxRetries: maxRetries);
  static String _fixAvatar(String? url) => ApiClient.fixMediaUrl(url);
  static void _checkUnauthorized(http.Response resp) =>
      ApiClient.checkUnauthorized(resp);
  static Future<String?> get _uid => ApiClient.currentUserId;

  static const String _feedCachePrefix = 'kirux_cached_feed_';

  // ─── Feed ────────────────────────────────────────────────────────────────

  static Future<List<PostModel>> getFeed(
    String userId, {
    String filter = 'algoritmo',
    String mode = 'publico',
    String? seen,
    int? limit,
    int? offset,
    String? before,
  }) =>
      _retry(() => _getFeedImpl(userId,
          filter: filter,
          mode: mode,
          seen: seen,
          limit: limit,
          offset: offset,
          before: before));

  static Future<List<PostModel>> getCachedFeed(
      {String mode = 'publico', String filter = 'algoritmo'}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final user = await _uid;
      final key = '${_feedCachePrefix}v2_${user ?? 'guest'}_${mode}_$filter';
      final rawJson = prefs.getString(key);
      if (rawJson == null || rawJson.isEmpty) return [];
      final decoded = jsonDecode(rawJson);
      if (decoded is! List) return [];
      final uid = await _uid;
      return decoded.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        if (m['profiles'] is Map) {
          final prof = Map<String, dynamic>.from(m['profiles'] as Map);
          prof['avatar_url'] = _fixAvatar(prof['avatar_url'] as String?);
          m['profiles'] = prof;
        }
        m['likeCount'] ??= 0;
        m['commentCount'] ??= 0;
        m['userHasLiked'] ??= false;
        m['isOwnPost'] = m['user_id']?.toString() == uid;
        return PostModel.fromJson(m);
      }).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _saveFeedToCache(
      String mode, String filter, List rawList) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final user = await _uid;
      final key = '${_feedCachePrefix}v2_${user ?? 'guest'}_${mode}_$filter';
      final toCache = rawList.take(40).toList();
      final encoded = jsonEncode(toCache);
      await prefs.setString(key, encoded);
    } catch (_) {}
  }

  static Future<List<PostModel>> _getFeedImpl(
    String userId, {
    String filter = 'algoritmo',
    String mode = 'publico',
    String? seen,
    int? limit,
    int? offset,
    String? before,
  }) async {
    try {
      final uid = userId.isNotEmpty ? userId : (await _uid ?? '');
      final params = <String, String>{
        'filter': filter,
        'mode': mode,
        if (seen != null && seen.isNotEmpty) 'seen': seen,
        if (limit != null) 'limit': limit.toString(),
        if (offset != null) 'offset': offset.toString(),
        if (before != null && before.isNotEmpty) 'before': before,
      };
      final headers = await _authHeaders(json: false);
      final uri = Uri.parse('$_base/api/feed').replace(queryParameters: params);
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 18));
      _checkUnauthorized(resp);
      if (resp.statusCode != 200) {
        return await getCachedFeed(mode: mode, filter: filter);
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
        return await getCachedFeed(mode: mode, filter: filter);
      }
      await _saveFeedToCache(mode, filter, rawList);
      return rawList.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        if (m['profiles'] is Map) {
          final prof = Map<String, dynamic>.from(m['profiles'] as Map);
          prof['avatar_url'] = _fixAvatar(prof['avatar_url'] as String?);
          m['profiles'] = prof;
        }
        m['likeCount'] ??= 0;
        m['commentCount'] ??= 0;
        if (j['likes'] is List && uid.isNotEmpty) {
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
      return await getCachedFeed(mode: mode, filter: filter);
    }
  }

  // ─── Crear / Editar / Eliminar ────────────────────────────────────────────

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
  }) async {
    return ApiService.createPost(
        content: content,
        isAnonymous: isAnonymous,
        isUpdate: isUpdate,
        imageUrl: imageUrl,
        imageUrls: imageUrls,
        videoUrl: videoUrl,
        pollQuestion: pollQuestion,
        pollOptions: pollOptions,
        communityId: communityId,
        showInFeed: showInFeed,
        isAnnouncement: isAnnouncement);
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
    await http
        .post(
          Uri.parse('$_base/api/posts/$originalPostId/repost'),
          headers: headers,
          body: jsonEncode({'content': content}),
        )
        .timeout(const Duration(seconds: 10));
  }

  static Future<bool> togglePinPost(String postId) async {
    final headers = await _authHeaders();
    final resp = await http
        .post(Uri.parse('$_base/api/posts/$postId/pin'), headers: headers)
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

  // ─── Likes ────────────────────────────────────────────────────────────────

  static Future<bool> toggleLike(String postId) async {
    final headers = await _authHeaders();
    final resp = await http
        .post(
          Uri.parse('$_base/api/likes'),
          headers: headers,
          body: jsonEncode({'postId': postId}),
        )
        .timeout(const Duration(seconds: 10));
    _checkUnauthorized(resp);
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
      if (data is Map && data['liked'] is bool) return data['liked'] as bool;
    } catch (_) {}
    return true;
  }

  // ─── Comentarios ──────────────────────────────────────────────────────────

  static Future<List<CommentModel>> getComments(String postId) =>
      _retry(() => _getCommentsImpl(postId));

  static Future<List<CommentModel>> _getCommentsImpl(String postId) async {
    try {
      final resp = await http
          .get(Uri.parse('$_base/api/posts/$postId/comments'))
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200) return [];
      final decoded = jsonDecode(resp.body);
      final List comments = decoded is List
          ? decoded
          : (decoded is Map ? (decoded['comments'] as List? ?? []) : []);
      return comments.map((j) {
        final m = Map<String, dynamic>.from(j as Map);
        if (m['profiles'] is Map) {
          final prof = Map<String, dynamic>.from(m['profiles'] as Map);
          prof['avatar_url'] = _fixAvatar(prof['avatar_url'] as String?);
          m['profiles'] = prof;
        }
        m['likeCount'] ??= 0;
        m['userHasLiked'] ??= false;
        m['replies'] ??= [];
        return CommentModel.fromJson(m);
      }).toList();
    } catch (e) {
      debugPrint('getComments error: $e');
      return [];
    }
  }

  static Future<void> addComment(
    String postId,
    String content, {
    String? parentId,
    String? stickerUrl,
    String? replyToUsername,
  }) async {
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
    final headers = await _authHeaders();
    await http
        .post(
          Uri.parse('$_base/api/comment-likes'),
          headers: headers,
          body: jsonEncode({'commentId': commentId}),
        )
        .timeout(const Duration(seconds: 10));
  }

  // ─── Encuestas ────────────────────────────────────────────────────────────

  static Future<PollModel?> votePoll(String postId, int optionIndex) async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .post(
            Uri.parse('$_base/api/posts/$postId/poll/vote'),
            headers: headers,
            body: jsonEncode({'optionIndex': optionIndex}),
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) {
        debugPrint('votePoll failed: ${resp.statusCode}: ${resp.body}');
        return null;
      }
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      if (data['poll'] is Map<String, dynamic>) {
        return PollModel.fromJson(data['poll'] as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      debugPrint('votePoll error: $e');
      return null;
    }
  }

  // ─── Reportes ─────────────────────────────────────────────────────────────

  static Future<void> reportPost(
    String postId,
    String reason, {
    String? details,
    String? reportedUserId,
  }) async {
    final headers = await _authHeaders();
    await http
        .post(
          Uri.parse('$_base/api/reports'),
          headers: headers,
          body: jsonEncode({
            'postId': postId,
            'reason': reason,
            'description': details ?? reason,
            'reportedUserId': reportedUserId,
          }),
        )
        .timeout(const Duration(seconds: 10));
  }

  // ─── Marcadores (Bookmarks) ───────────────────────────────────────────────

  static Future<List<PostModel>> getBookmarks(String userId) async {
    try {
      final headers = await _authHeaders(json: false);
      final resp = await http
          .get(Uri.parse('$_base/api/bookmarks'), headers: headers)
          .timeout(const Duration(seconds: 15));
      _checkUnauthorized(resp);
      if (resp.statusCode != 200) return [];
      final uid = await _uid;
      final decoded = jsonDecode(resp.body);
      final List data = decoded is List
          ? decoded
          : (decoded is Map ? (decoded['bookmarks'] as List? ?? []) : []);
      return data.map((j) {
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
    } catch (e) {
      debugPrint('getBookmarks error: $e');
      return [];
    }
  }

  static Future<bool> isBookmarked(String postId) async {
    try {
      final headers = await _authHeaders(json: false);
      final resp = await http
          .get(Uri.parse('$_base/api/bookmarks/$postId'), headers: headers)
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        return jsonDecode(resp.body)['bookmarked'] == true;
      }
    } catch (_) {}
    return false;
  }

  static Future<bool> toggleBookmark(String postId) async {
    try {
      final headers = await _authHeaders();
      final resp = await http
          .post(
            Uri.parse('$_base/api/bookmarks'),
            headers: headers,
            body: jsonEncode({'postId': postId}),
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        return jsonDecode(resp.body)['bookmarked'] == true;
      }
    } catch (_) {}
    return false;
  }
}

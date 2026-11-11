import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../auth/auth_service.dart';
import 'api_client.dart';
import '../../utils/url_helper.dart';

class StickersApi {
  static List<Map<String, dynamic>>? _cachedApprovedStickers;
  static DateTime? _stickersCacheTime;
  static String? _stickersCacheUserId;

  static String _catalogKey(String? userId) =>
      'kirux_sticker_catalog_v1_${userId ?? 'guest'}';

  static Future<List<Map<String, dynamic>>> _catalogFromDisk(
      String? userId) async {
    if (_stickersCacheUserId == userId &&
        _cachedApprovedStickers?.isNotEmpty == true) {
      return _cachedApprovedStickers!;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_catalogKey(userId));
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final list =
          decoded.whereType<Map>().map(normalizeStickerRecord).toList();
      _cachedApprovedStickers = list;
      _stickersCacheUserId = userId;
      return list;
    } catch (_) {
      return const [];
    }
  }

  static Future<String?> _currentUserId() async {
    try {
      return await AuthService.getCurrentUserId();
    } catch (_) {
      return null;
    }
  }

  static String _libraryKey(String? userId) =>
      'kirux_sticker_library_v1_${userId ?? 'guest'}';
  static String _libraryPendingKey(String? userId) =>
      '${_libraryKey(userId)}_pending_sync';

  static Map<String, dynamic> _normalizeLibrary(dynamic value) {
    final source = value is Map
        ? Map<String, dynamic>.from(value)
        : const <String, dynamic>{};
    List<String> idList(dynamic raw, int max) => raw is List
        ? raw
            .map((item) => item.toString().trim())
            .where((item) => item.isNotEmpty)
            .toSet()
            .take(max)
            .toList()
        : <String>[];
    final collections = source['collections'] is List
        ? (source['collections'] as List)
            .whereType<Map>()
            .take(30)
            .map((item) {
              final collection = Map<String, dynamic>.from(item);
              return <String, dynamic>{
                'id': (collection['id'] ?? '').toString(),
                'name': (collection['name'] ?? '').toString().trim(),
                'stickerIds': idList(collection['stickerIds'], 40),
              };
            })
            .where((item) =>
                (item['id'] as String).isNotEmpty &&
                (item['name'] as String).isNotEmpty)
            .toList()
        : <Map<String, dynamic>>[];
    return {
      'favorites': idList(source['favorites'], 300),
      'recents': idList(source['recents'], 50),
      'collections': collections,
    };
  }

  static Future<Map<String, dynamic>> getUserLibrary(
      {bool forceRefresh = false}) async {
    final userId = await _currentUserId();
    final prefs = await SharedPreferences.getInstance();
    final key = _libraryKey(userId);
    final cached = _normalizeLibrary(_decodeLibrary(prefs.getString(key)));
    if (userId == null || userId.isEmpty) return cached;
    if (prefs.getBool(_libraryPendingKey(userId)) == true) {
      try {
        final sync = await http
            .put(
              Uri.parse('${ApiClient.baseUrl}/api/stickers/library'),
              headers: await ApiClient.authHeaders(),
              body: jsonEncode(cached),
            )
            .timeout(const Duration(seconds: 10));
        if (sync.statusCode >= 200 && sync.statusCode < 300) {
          final saved = _normalizeLibrary(jsonDecode(sync.body));
          await prefs.setString(key, jsonEncode(saved));
          await prefs.setBool(_libraryPendingKey(userId), false);
          return saved;
        }
      } catch (_) {}
      return cached;
    }
    try {
      final response = await http
          .get(
            Uri.parse('${ApiClient.baseUrl}/api/stickers/library'),
            headers: await ApiClient.authHeaders(json: false),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 401) ApiClient.checkUnauthorized(response);
      if (response.statusCode != 200) return cached;
      final library = _normalizeLibrary(jsonDecode(response.body));
      await prefs.setString(key, jsonEncode(library));
      return library;
    } catch (_) {
      return cached;
    }
  }

  static dynamic _decodeLibrary(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> saveUserLibrary(
      Map<String, dynamic> value) async {
    final library = _normalizeLibrary(value);
    final userId = await _currentUserId();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_libraryKey(userId), jsonEncode(library));
    if (userId == null || userId.isEmpty) return library;
    await prefs.setBool(_libraryPendingKey(userId), true);
    try {
      final response = await http
          .put(
            Uri.parse('${ApiClient.baseUrl}/api/stickers/library'),
            headers: await ApiClient.authHeaders(),
            body: jsonEncode(library),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode == 401) ApiClient.checkUnauthorized(response);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final saved = _normalizeLibrary(jsonDecode(response.body));
        await prefs.setString(_libraryKey(userId), jsonEncode(saved));
        await prefs.setBool(_libraryPendingKey(userId), false);
        return saved;
      }
    } catch (_) {
      // Keep the local copy and sync it the next time the picker opens online.
    }
    return library;
  }

  static Future<void> recordUse(String stickerId) async {
    if (stickerId.isEmpty) return;
    try {
      final response = await http
          .post(
            Uri.parse('${ApiClient.baseUrl}/api/stickers/$stickerId/use'),
            headers: await ApiClient.authHeaders(json: false),
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 401) ApiClient.checkUnauthorized(response);
      if (response.statusCode < 200 || response.statusCode >= 300) return;
      final index = _cachedApprovedStickers?.indexWhere(
        (item) => item['id']?.toString() == stickerId,
      );
      if (index != null && index >= 0) {
        _cachedApprovedStickers![index]['usage_count'] = ((int.tryParse(
                    _cachedApprovedStickers![index]['usage_count']
                            ?.toString() ??
                        '') ??
                0) +
            1);
      }
    } catch (_) {}
  }

  static Future<void> reportSticker(String stickerId, String reason,
      {String? details}) async {
    final response = await http
        .post(
          Uri.parse('${ApiClient.baseUrl}/api/stickers/$stickerId/report'),
          headers: await ApiClient.authHeaders(),
          body: jsonEncode({'reason': reason, 'details': details ?? ''}),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 401) {
      ApiClient.checkUnauthorized(response);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      var message = 'No se pudo reportar el sticker (${response.statusCode})';
      try {
        final data = jsonDecode(response.body);
        if (data is Map && data['error'] != null) {
          message = data['error'].toString();
        }
      } catch (_) {}
      throw Exception(message);
    }
  }

  @visibleForTesting
  static Map<String, dynamic> normalizeStickerRecord(
      Map<dynamic, dynamic> entry) {
    final sticker = Map<String, dynamic>.from(entry);
    final rawUrl =
        sticker['url'] ?? sticker['sticker_url'] ?? sticker['image_url'];
    sticker['url'] = UrlHelper.fixMediaUrl(rawUrl?.toString());
    return sticker;
  }

  static List<Map<String, dynamic>> _cacheFor(String? userId) =>
      _stickersCacheUserId == userId ? (_cachedApprovedStickers ?? []) : [];

  static Future<List<Map<String, dynamic>>> getApprovedStickers(
      {bool forceRefresh = false}) async {
    final now = DateTime.now();
    String? myId;
    try {
      myId = await AuthService.getCurrentUserId();
    } catch (_) {
      return _catalogFromDisk(null);
    }
    if (!forceRefresh &&
        _stickersCacheUserId == myId &&
        _cachedApprovedStickers != null &&
        _stickersCacheTime != null &&
        now.difference(_stickersCacheTime!).inMinutes < 5) {
      return _cachedApprovedStickers!;
    }
    try {
      final uri = Uri.parse('${ApiClient.baseUrl}/api/stickers');
      // The API gateway requires the session token even on the public sticker
      // catalogue endpoint. Without it the picker silently received 401/[] .
      final headers = await ApiClient.authHeaders(json: false);
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode == 401) ApiClient.checkUnauthorized(resp);
      if (resp.statusCode != 200) {
        final cached = _cacheFor(myId);
        return cached.isNotEmpty ? cached : await _catalogFromDisk(myId);
      }
      final raw = jsonDecode(resp.body);
      if (raw is! List) {
        final cached = _cacheFor(myId);
        return cached.isNotEmpty ? cached : await _catalogFromDisk(myId);
      }
      final list = raw
          .whereType<Map>()
          .map(normalizeStickerRecord)
          .where((sticker) => (sticker['url'] as String).isNotEmpty)
          .toList();
      _cachedApprovedStickers = list;
      _stickersCacheTime = now;
      _stickersCacheUserId = myId;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_catalogKey(myId), jsonEncode(list));
      } catch (_) {}
      return list;
    } catch (_) {
      final cached = _cacheFor(myId);
      return cached.isNotEmpty ? cached : await _catalogFromDisk(myId);
    }
  }

  static Future<List<Map<String, dynamic>>> getPendingStickers() async {
    try {
      final headers = await ApiClient.authHeaders(json: false);
      final resp = await http
          .get(Uri.parse('${ApiClient.baseUrl}/api/stickers?pending=true'),
              headers: headers)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return [];
      return List<Map<String, dynamic>>.from(jsonDecode(resp.body) as List);
    } catch (_) {
      return [];
    }
  }

  static Future<void> submitStickerReview({
    required String url,
    required String type,
    String? name,
    List<String>? tags,
  }) async {
    final headers = await ApiClient.authHeaders();
    final response = await http
        .post(
          Uri.parse('${ApiClient.baseUrl}/api/admin/stickers'),
          headers: headers,
          body: jsonEncode({
            'url': url,
            'type': type,
            'name': name ?? 'Sticker',
            'tags': tags ?? [],
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 401) ApiClient.checkUnauthorized(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
          _responseError(response, 'No se pudo enviar el sticker a revisión'));
    }
  }

  static String _responseError(http.Response response, String fallback) {
    try {
      final data = jsonDecode(response.body);
      if (data is Map && data['error'] != null) return data['error'].toString();
    } catch (_) {}
    return '$fallback (${response.statusCode})';
  }

  static Future<void> reviewSticker(String reviewId, String status,
      {String? customName, List<String>? customTags}) async {
    final headers = await ApiClient.authHeaders();
    final response = await http
        .put(
          Uri.parse('${ApiClient.baseUrl}/api/admin/stickers/$reviewId'),
          headers: headers,
          body: jsonEncode({
            'status': status,
            if (customName != null) 'name': customName,
            if (customTags != null) 'tags': customTags,
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 401) ApiClient.checkUnauthorized(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
          _responseError(response, 'No se pudo revisar el sticker'));
    }
  }

  static Future<void> approveSticker(String reviewId,
      {String? customName, List<String>? customTags}) async {
    await reviewSticker(reviewId, 'approved',
        customName: customName, customTags: customTags);
  }

  static Future<void> rejectSticker(String reviewId) async {
    await reviewSticker(reviewId, 'rejected');
  }

  static Future<void> deleteApprovedSticker(String stickerId) async {
    final headers = await ApiClient.authHeaders();
    final response = await http
        .delete(
          Uri.parse('${ApiClient.baseUrl}/api/admin/stickers/$stickerId'),
          headers: headers,
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 401) ApiClient.checkUnauthorized(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
          _responseError(response, 'No se pudo eliminar el sticker'));
    }
  }
}

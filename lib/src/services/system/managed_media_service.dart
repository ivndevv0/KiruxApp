import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../config/app_config.dart';

/// Resolves animations from the updates backend while retaining bundled
/// fallbacks so startup and offline use do not depend on network availability.
class ManagedMediaService {
  ManagedMediaService._();

  static const _cacheKey = 'kirux_managed_media_manifest_v1';
  static const _allowedKeys = {
    'splash',
    'splash_halloween',
    'update_intro',
    'store_news',
  };
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);
  static Map<String, String> _urls = const {};
  static Future<void>? _initializing;

  static Uri get _origin => Uri.parse(
        Uri.parse(AppConfig.updateDownloadBaseUrl).origin,
      );

  static String? urlFor(String key) => _urls[key];

  static Future<void> initialize({bool refresh = false}) {
    if (!refresh && _initializing != null) return _initializing!;
    final future = _initialize();
    _initializing = future;
    return future;
  }

  static Future<void> _initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(_cacheKey);
      if (cached != null && cached.isNotEmpty) {
        final decoded = jsonDecode(cached);
        if (decoded is Map<String, dynamic>) _applyManifest(decoded);
      }
    } catch (error) {
      debugPrint('Managed media cache skipped: ${error.runtimeType}');
    }

    try {
      final response = await http.get(
        _origin.resolve('/api/media/animations'),
        headers: const {
          'Accept': 'application/json',
          'Cache-Control': 'no-cache',
        },
      ).timeout(const Duration(seconds: 4));
      if (response.statusCode != 200) return;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return;
      final safe = _safeManifest(decoded);
      if (safe == null) return;
      _applyManifest(safe);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(safe));
    } catch (error) {
      debugPrint('Managed media refresh skipped: ${error.runtimeType}');
    }
  }

  static Map<String, dynamic>? _safeManifest(Map<String, dynamic> payload) {
    final assets = payload['assets'];
    if (assets is! Map) return null;
    final version = (payload['version'] ?? '').toString().trim();
    final safeAssets = <String, String>{};

    for (final key in _allowedKeys) {
      final raw = assets[key];
      final path = raw is String
          ? raw
          : raw is Map
              ? raw['path']?.toString() ?? ''
              : '';
      final parsed = Uri.tryParse(path);
      if (parsed == null ||
          parsed.hasScheme ||
          parsed.hasAuthority ||
          parsed.hasQuery ||
          parsed.hasFragment ||
          parsed.pathSegments.any((segment) => segment == '..') ||
          path.contains('\\') ||
          !_isAllowedPath(path)) {
        continue;
      }
      var resolved = _origin.resolveUri(parsed);
      if (version.isNotEmpty &&
          RegExp(r'^[A-Za-z0-9._-]{1,40}$').hasMatch(version)) {
        resolved = resolved.replace(queryParameters: {'v': version});
      }
      if (resolved.scheme == 'https' &&
          resolved.host == _origin.host &&
          resolved.port == _origin.port) {
        safeAssets[key] = resolved.toString();
      }
    }

    return safeAssets.isEmpty
        ? null
        : {'version': version, 'assets': safeAssets};
  }

  static bool _isAllowedPath(String path) {
    final segments = path.split('/');
    if (segments.length != 3 || segments.first != '') return false;
    final directory = segments[1];
    final filename = segments[2];
    if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,119}$').hasMatch(filename)) {
      return false;
    }
    final extension = filename.split('.').last.toLowerCase();
    if (directory == 'gifs') return const {'gif', 'webp'}.contains(extension);
    if (directory == 'animation' || directory == 'animations') {
      return const {'mp4', 'webm', 'gif'}.contains(extension);
    }
    return false;
  }

  static void _applyManifest(Map<String, dynamic> manifest) {
    final raw = manifest['assets'];
    if (raw is! Map) return;
    final updated = <String, String>{};
    for (final entry in raw.entries) {
      if (_allowedKeys.contains(entry.key) && entry.value is String) {
        final uri = Uri.tryParse(entry.value as String);
        if (uri != null &&
            uri.scheme == 'https' &&
            uri.host == _origin.host &&
            uri.port == _origin.port &&
            _isAllowedPath(uri.path)) {
          updated[entry.key.toString()] = uri.toString();
        }
      }
    }
    if (mapEquals(_urls, updated)) return;
    _urls = Map.unmodifiable(updated);
    revision.value++;
  }
}

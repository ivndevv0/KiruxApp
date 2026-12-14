import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/app_config.dart';

class UrlHelper {
  static const String discordUrl = 'https://discord.gg/K8FQrFj7mK';

  static String resolveBaseUrl() => AppConfig.backendUrl;

  static String _urlForBackendPath(String path,
      {String? query, String? fragment}) {
    final base = Uri.parse(AppConfig.backendUrl);
    final basePath = base.path.replaceFirst(RegExp(r'/+$'), '');
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final alreadyPrefixed = basePath.isNotEmpty &&
        (normalizedPath == basePath || normalizedPath.startsWith('$basePath/'));
    return base
        .replace(
          path: alreadyPrefixed ? normalizedPath : '$basePath$normalizedPath',
          query: query,
          fragment: fragment,
        )
        .toString();
  }

  static bool isPrivateDmMediaUrl(String? url) {
    if (url == null || url.trim().isEmpty) return false;
    final uri = Uri.tryParse(fixMediaUrl(url));
    final base = Uri.tryParse(AppConfig.backendUrl);
    if (uri == null ||
        base == null ||
        uri.scheme != 'https' ||
        base.scheme != 'https') {
      return false;
    }
    if (uri.host.toLowerCase() != base.host.toLowerCase() ||
        uri.port != base.port) {
      return false;
    }
    final baseSegments =
        base.pathSegments.where((part) => part.isNotEmpty).toList();
    final pathSegments =
        uri.pathSegments.where((part) => part.isNotEmpty).toList();
    if (pathSegments.length < baseSegments.length + 3) return false;
    for (var i = 0; i < baseSegments.length; i++) {
      if (pathSegments[i] != baseSegments[i]) return false;
    }
    final privatePath = pathSegments.skip(baseSegments.length).toList();
    return privatePath[0] == 'uploads' && privatePath[1] == 'dms';
  }

  static String fixMediaUrl(String? url) {
    if (url == null || url.trim().isEmpty) return '';
    var clean = url.trim();
    // Redirect links saved by the retired API/storage hosts to the active one.
    final parsedHost = Uri.tryParse(clean);
    if (parsedHost != null &&
        const {
          'db.kirux.eu',
          'eu-1.veyrohost.xyz',
          'us-1.veyrohost.xyz',
          'api.kirux.eu',
        }.contains(parsedHost.host.toLowerCase())) {
      clean = _urlForBackendPath(parsedHost.path,
          query: parsedHost.hasQuery ? parsedHost.query : null,
          fragment: parsedHost.hasFragment ? parsedHost.fragment : null);
    }
    // Older accounts and a few API fallbacks use this path as a placeholder,
    // but the file is not served by the backend. Let avatar widgets render
    // their existing default instead of requesting a broken image.
    final mediaPath =
        Uri.tryParse(clean)?.path.toLowerCase() ?? clean.toLowerCase();
    if (mediaPath.endsWith('/noimg.png') ||
        mediaPath.endsWith('/default_avatar.png')) {
      return '';
    }
    if (clean.contains('://localhost:') || clean.contains('://127.0.0.1:')) {
      final uri = Uri.tryParse(clean);
      if (uri != null) {
        clean = _urlForBackendPath(uri.path,
            query: uri.hasQuery ? uri.query : null,
            fragment: uri.hasFragment ? uri.fragment : null);
      }
    }
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return clean;
    }
    if (clean.startsWith('/')) return _urlForBackendPath(clean);
    if (clean.startsWith('uploads/')) return _urlForBackendPath(clean);
    return _urlForBackendPath('/uploads/$clean');
  }

  /// Uses the API's cached WebP variant for small in-feed images.
  /// External URLs, animated formats and non-upload media keep their original URL.
  static String thumbnailUrl(String? url, {required int width}) {
    final fixed = fixMediaUrl(url);
    final uri = Uri.tryParse(fixed);
    final backendHost = Uri.tryParse(AppConfig.backendUrl)?.host.toLowerCase();
    if (uri == null ||
        backendHost == null ||
        uri.host.toLowerCase() != backendHost ||
        !uri.path.toLowerCase().contains('/uploads/')) {
      return fixed;
    }

    final path = uri.path.toLowerCase();
    if (!const ['.jpg', '.jpeg', '.png', '.webp'].any(path.endsWith)) {
      return fixed;
    }

    final requestedWidth = width.clamp(64, 1600).toInt();
    const widths = [128, 320, 640, 1280, 1600];
    final boundedWidth = widths.firstWhere(
      (candidate) => candidate >= requestedWidth,
      orElse: () => widths.last,
    );
    return uri.replace(queryParameters: {
      ...uri.queryParameters,
      'w': '$boundedWidth'
    }).toString();
  }

  static bool isVideoUrl(String? url) {
    if (url == null || url.trim().isEmpty) return false;
    final path = Uri.tryParse(url.trim())?.path.toLowerCase() ??
        url.trim().toLowerCase();
    return const ['.mp4', '.m4v', '.mov', '.webm', '.mkv', '.avi', '.m3u8']
        .any(path.endsWith);
  }

  static bool isImageUrl(String? url) {
    if (url == null || url.trim().isEmpty) return false;
    final clean = url.trim();
    final uri = Uri.tryParse(clean);
    final path = (uri?.path ?? clean).toLowerCase();
    return const ['.jpg', '.jpeg', '.png', '.gif', '.webp', '.avif', '.bmp']
            .any(path.endsWith) ||
        path.contains('/uploads/stickers/') ||
        path.contains('/stickers/');
  }

  static bool isMediaUrl(String? url) => isVideoUrl(url) || isImageUrl(url);

  static String? mediaUrlInText(String text) {
    final expression = RegExp(r'https?://[^\s<>"\u0027]+');
    for (final match in expression.allMatches(text)) {
      var candidate = match.group(0)!;
      while (candidate.isNotEmpty &&
          '.,!?;:)]}'.contains(candidate[candidate.length - 1])) {
        candidate = candidate.substring(0, candidate.length - 1);
      }
      if (isMediaUrl(candidate)) return candidate;
    }
    return null;
  }

  static Future<bool> launchDiscord([String? customUrl]) async {
    final target = (customUrl != null && customUrl.trim().isNotEmpty)
        ? customUrl.trim()
        : discordUrl;
    return await openUrl(target);
  }

  static const Set<String> _allowedSchemes = {'https', 'http', 'mailto'};

  static Future<bool> openUrl(String url) async {
    final cleanUrl = url.trim();
    if (cleanUrl.isEmpty) return false;

    try {
      final uri = Uri.tryParse(cleanUrl);
      if (uri == null || !_allowedSchemes.contains(uri.scheme.toLowerCase())) {
        if (kDebugMode) {
          debugPrint('[UrlHelper] Blocked unsupported URI scheme');
        }
        return false;
      }
      if ((uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isEmpty) {
        return false;
      }

      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          return true;
        }
      } catch (e) {
        if (kDebugMode) debugPrint('[UrlHelper] externalApplication failed: $e');
      }

      try {
        if (await launchUrl(uri, mode: LaunchMode.platformDefault)) {
          return true;
        }
      } catch (e) {
        if (kDebugMode) debugPrint('[UrlHelper] platformDefault failed: $e');
      }

      try {
        if (await launchUrl(uri, mode: LaunchMode.inAppWebView)) {
          return true;
        }
      } catch (e) {
        if (kDebugMode) debugPrint('[UrlHelper] inAppWebView failed: $e');
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[UrlHelper] parse/launch failed: $e');
    }
    return false;
  }
}

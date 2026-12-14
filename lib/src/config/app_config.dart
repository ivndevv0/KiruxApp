import 'package:flutter/foundation.dart';

class AppConfig {
  AppConfig._();

  // Backend principal en el servidor Pterodactyl kirux-backend+db.
  static const String _prodBackendUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://node1.flamehosting.es/kirux',
  );
  // Alias HTTPS que ahora sirve los releases del servidor activo.
  static const String updateDownloadBaseUrl = String.fromEnvironment(
    'UPDATE_DOWNLOAD_BASE_URL',
    defaultValue: 'https://updates.kirux.eu/kirux',
  );

  static const bool _useDevUrl = false;
  static const String _devBackendUrl = 'http://192.168.1.25:3002';

  static String get backendUrl {
    if (_useDevUrl && kDebugMode) return _devBackendUrl;
    return _prodBackendUrl;
  }

  static String get baseUrl {
    if (_useDevUrl && kDebugMode) return _devBackendUrl;
    if (kIsWeb) return Uri.base.origin;
    return _prodBackendUrl;
  }

  static String get storageBaseUrl => '$backendUrl/uploads';

  static const String bucketAvatars = 'avatars';
  static const String bucketPosts = 'posts';
  static const String bucketDms = 'dms';
  static const String bucketStickers = 'stickers';
  static const String bucketBanners = 'banners';
  static const String bucketCommunities = 'communities';
  static const String bucketApps = 'apps';
  static const String bucketAudio = 'audio';
}

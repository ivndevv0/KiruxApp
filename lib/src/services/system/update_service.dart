import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/system/update_model.dart';
import '../../widgets/dialogs/update_dialog.dart';
import '../../theme/app_theme.dart';
import '../../config/app_config.dart';
import '../../utils/url_helper.dart';
import '../notifications/push_notification_service.dart';
import 'apk_verifier.dart';

class UpdateService {
  static String get _updatesBaseUrl => AppConfig.backendUrl;
  static String get _staticManifestBaseUrl =>
      '${AppConfig.updateDownloadBaseUrl}/releases';

  static String get updatesServerUrl => '$_updatesBaseUrl/api/updates/latest';
  static String get defaultApkUrl =>
      '${AppConfig.updateDownloadBaseUrl}/releases/$defaultApkName';
  static Object? lastError;

  static const String defaultApkName = 'Kirux-Android.apk';

  static const String prefKeyInstalledBuild = 'kirux_installed_build';
  static const String prefKeyInstalledVersion = 'kirux_installed_version';
  static const String prefKeyLastUpdatePopup = 'kirux_last_update_popup_time';

  static const String prefKeyLastGoodApkUrl = 'kirux_last_good_apk_url';

  static const String prefKeyBadApkUrls = 'kirux_bad_apk_urls';

  static const Duration badApkUrlTtl = Duration(hours: 6);
  static const Duration updatePopupCooldown = Duration(hours: 4);

  static Future<Map<String, dynamic>> getCurrentAppVersion() async {
    String currentVersion = '0.5.18';
    int currentBuild = 6300;
    var hasPackageVersion = false;
    var hasPackageBuild = false;

    try {
      final pkg = await PackageInfo.fromPlatform();
      if (pkg.version.isNotEmpty) {
        currentVersion = pkg.version;
        hasPackageVersion = true;
      }
      final b = int.tryParse(pkg.buildNumber);
      if (b != null && b > 0) {
        currentBuild = b;
        hasPackageBuild = true;
      }
    } catch (_) {}

    if (!hasPackageVersion || !hasPackageBuild) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final installedV = prefs.getString(prefKeyInstalledVersion);
        final installedB = prefs.getInt(prefKeyInstalledBuild);
        if (!hasPackageVersion && installedV != null && installedV.isNotEmpty) {
          currentVersion = installedV;
        }
        if (!hasPackageBuild && installedB != null && installedB > 0) {
          currentBuild = installedB;
        }
      } catch (_) {}
    }

    return {
      'version': currentVersion,
      'build': currentBuild,
    };
  }

  static Future<void> recordUpdatePopupDismissed() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
          prefKeyLastUpdatePopup, DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  static Future<UpdateModel> checkForUpdate() async {
    lastError = null;
    final appInfo = await getCurrentAppVersion();
    final String currentVersion = appInfo['version'] as String;
    final int currentBuild = appInfo['build'] as int;

    if (Platform.isIOS) {
      final response = await http
          .get(Uri.parse(updatesServerUrl))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        throw UpdateCheckException(
            'El servidor de actualizaciones respondió ${response.statusCode}.');
      }

      final manifest = Map<String, dynamic>.from(
        jsonDecode(response.body) as Map,
      );
      final rawIos = manifest['ios'];
      final ios = rawIos is Map
          ? Map<String, dynamic>.from(rawIos)
          : const <String, dynamic>{};
      final remoteVersion = (ios['version'] ?? ios['iosVersion'])?.toString();
      final rawBuild = ios['versionCode'] ??
          ios['version_code'] ??
          ios['buildNumber'] ??
          ios['build_number'];
      final remoteBuild = rawBuild is int
          ? rawBuild
          : int.tryParse(rawBuild?.toString() ?? '') ?? 0;

      if (remoteVersion != null && remoteVersion.trim().isNotEmpty) {
        final updateAvailable = UpdateModel.isNewerVersion(
          currentVersion: currentVersion,
          currentBuild: currentBuild,
          remoteVersion: remoteVersion,
          remoteBuild: remoteBuild,
        );
        if (updateAvailable) {
          return UpdateModel.available(
            currentVersion: currentVersion,
            currentBuild: currentBuild,
            version: remoteVersion,
            versionCode: remoteBuild,
            title: ios['title']?.toString() ?? 'Kirux para iOS $remoteVersion',
            changelog: ios['changelog'] is List
                ? (ios['changelog'] as List)
                    .map((item) => item.toString())
                    .toList()
                : const ['Hay una versión nueva para iOS.'],
            mandatory: ios['mandatory'] == true,
            apkUrl: (ios['ipaUrl'] ?? ios['ipa_url'])?.toString(),
          );
        }
        return UpdateModel.upToDate(
          currentVersion: currentVersion,
          currentBuild: currentBuild,
          title: 'iOS está actualizado',
          changelog: const [
            'No hay una versión iOS más reciente publicada en el servidor.',
          ],
        );
      }

      return UpdateModel.upToDate(
        currentVersion: currentVersion,
        currentBuild: currentBuild,
        title: 'Consulta de iOS disponible',
        changelog: const [
          'El servidor responde, pero no publica metadatos de versión para iOS. Abre la página de actualizaciones para comprobar la IPA más reciente.',
        ],
      );
    }

    Map<String, dynamic>? currentUserProfile;
    bool isBetaTester = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawUser = prefs.getString('kirux_user');
      if (rawUser != null) {
        currentUserProfile = jsonDecode(rawUser) as Map<String, dynamic>?;
      }
      final role =
          (currentUserProfile?['role'] ?? '').toString().toLowerCase().trim();
      isBetaTester = currentUserProfile?['is_betatester'] == true ||
          role == 'betatester' ||
          role == 'tester' ||
          currentUserProfile?['is_ceo'] == true ||
          currentUserProfile?['is_dev'] == true ||
          currentUserProfile?['is_admin'] == true ||
          role == 'owner' ||
          role == 'ceo' ||
          role == 'dev' ||
          role == 'admin';
    } catch (_) {}

    final stableEndpoints = [
      '${AppConfig.backendUrl}/api/updates/latest',
      '$_staticManifestBaseUrl/latest.json',
    ];
    final betaEndpoints = [
      '${AppConfig.backendUrl}/api/updates/beta',
      '$_staticManifestBaseUrl/beta.json',
    ];
    final endpoints =
        isBetaTester ? [...betaEndpoints, ...stableEndpoints] : stableEndpoints;

    Map<String, dynamic>? bestUpdatePayload;
    int bestVersionCode = -1;
    String bestVersionStr = '';

    for (final url in endpoints) {
      try {
        final baseUri = Uri.parse(url);
        final requestUri = baseUri.replace(queryParameters: {
          ...baseUri.queryParameters,
          '_check': DateTime.now().microsecondsSinceEpoch.toString(),
        });
        final res = await http.get(requestUri, headers: const {
          'Accept': 'application/json',
          'Cache-Control': 'no-cache, no-store, max-age=0',
          'Pragma': 'no-cache',
        }).timeout(const Duration(seconds: 8));

        if (res.statusCode != 200) {
          lastError = HttpException(
            'HTTP ${res.statusCode} al consultar el manifiesto',
            uri: requestUri,
          );
          debugPrint(
              'UpdateService check failed ($requestUri): HTTP ${res.statusCode}');
          continue;
        }

        final rawData = json.decode(res.body);
        if (rawData is Map<String, dynamic>) {
          final data = rawData.containsKey('latest') &&
                  rawData['latest'] is Map<String, dynamic>
              ? rawData['latest'] as Map<String, dynamic>
              : rawData;

          final Map<String, dynamic> androidSection =
              (data['android'] is Map<String, dynamic>)
                  ? data['android'] as Map<String, dynamic>
                  : (data['android'] is Map
                      ? Map<String, dynamic>.from(data['android'] as Map)
                      : data);

          String serverVer = (androidSection['version'] ??
                      data['androidVersion'] ??
                      data['android_version'])
                  ?.toString()
                  .trim() ??
              '';
          final rawSc = androidSection['versionCode'] ??
              androidSection['version_code'] ??
              data['androidVersionCode'] ??
              data['android_version_code'];

          if (serverVer.isEmpty && data['windows'] == null) {
            serverVer =
                (data['version'] ?? data['latestVersion'])?.toString().trim() ??
                    '';
          }
          int serverCode = 0;
          if (rawSc != null) {
            serverCode =
                rawSc is int ? rawSc : (int.tryParse(rawSc.toString()) ?? 0);
          } else if (data['windows'] == null) {
            final rootSc = data['versionCode'] ?? data['version_code'];
            serverCode = rootSc is int
                ? rootSc
                : (int.tryParse(rootSc?.toString() ?? '') ?? 0);
          }

          if (serverVer.contains('+')) {
            final parts = serverVer.split('+');
            serverVer = parts[0].trim();
            if (serverCode == 0 && parts.length > 1) {
              serverCode = int.tryParse(parts[1].trim()) ?? 0;
            }
          }

          final bool isCandidateBetter = bestUpdatePayload == null ||
              serverCode > bestVersionCode ||
              (serverCode == bestVersionCode &&
                  UpdateModel.compareSemver(serverVer, bestVersionStr) > 0);

          if (isCandidateBetter && (serverCode > 0 || serverVer.isNotEmpty)) {
            bestVersionCode = serverCode;
            bestVersionStr = serverVer;
            bestUpdatePayload = data;
          }
        } else {
          lastError =
              const FormatException('El manifiesto no es un objeto JSON');
        }
      } catch (e) {
        lastError = e;
        debugPrint('UpdateService check url error ($url): $e');
      }
    }

    if (bestUpdatePayload == null) {
      lastError ??= const FormatException('No se recibió un manifiesto válido');
      throw const UpdateCheckException(
        'No se pudo comprobar la actualización. Revisa tu conexión e inténtalo de nuevo.',
      );
    }
    lastError = null;

    final bool forceAlert = bestUpdatePayload['force_update_alert'] == true ||
        bestUpdatePayload['forcedByAdmin'] == true;

    final bool isNewer = UpdateModel.isNewerVersion(
      currentVersion: currentVersion,
      currentBuild: currentBuild,
      remoteVersion:
          bestVersionStr.isNotEmpty ? bestVersionStr : currentVersion,
      remoteBuild: bestVersionCode,
    );

    final bool hasRealUpdate = currentBuild > 0 && bestVersionCode > 0
        ? bestVersionCode > currentBuild
        : isNewer;

    if (hasRealUpdate) {
      final parsed = UpdateModel.fromJson(
        bestUpdatePayload,
        currentVersion: currentVersion,
        currentBuild: currentBuild,
      );

      Map<String, dynamic>? currentUserProfile;
      try {
        final prefs = await SharedPreferences.getInstance();
        final rawUser = prefs.getString('kirux_user');
        if (rawUser != null) {
          currentUserProfile = jsonDecode(rawUser) as Map<String, dynamic>?;
        }
      } catch (_) {}

      if (!parsed.isRoleAllowed(currentUserProfile)) {
        debugPrint(
            '[UpdateService] Actualización v${parsed.version} omitida para el usuario actual (roles requeridos: ${parsed.targetRoles})');
        return UpdateModel.upToDate(
          currentVersion: currentVersion,
          currentBuild: currentBuild,
          changelog: parsed.changelog,
          targetRoles: parsed.targetRoles,
        );
      }

      final rawApk = (bestUpdatePayload['apk_url'] ??
              bestUpdatePayload['apkUrl'] ??
              bestUpdatePayload['downloadUrl'])
          ?.toString()
          .trim();

      return UpdateModel.available(
        currentVersion: currentVersion,
        currentBuild: currentBuild,
        version: parsed.version.isNotEmpty
            ? parsed.version
            : (bestVersionStr.isNotEmpty ? bestVersionStr : currentVersion),
        versionCode: parsed.versionCode > 0
            ? parsed.versionCode
            : (bestVersionCode > 0 ? bestVersionCode : (currentBuild + 1)),
        title: parsed.title,
        changelog: parsed.changelog,
        mandatory: parsed.mandatory || bestUpdatePayload['mandatory'] == true,
        apkUrl: rawApk != null && rawApk.isNotEmpty
            ? rawApk
            : (parsed.apkUrl ?? defaultApkUrl),
        apkName:
            parsed.apkName.isNotEmpty ? parsed.apkName : 'Kirux-Android.apk',
        fileSize: parsed.fileSize,
        sha256: parsed.sha256,
        discordUrl: parsed.discordUrl,
        forcedByAdmin: forceAlert,
        targetRoles: parsed.targetRoles,
      );
    }

    final publishedRelease = UpdateModel.fromJson(
      bestUpdatePayload,
      currentVersion: currentVersion,
      currentBuild: currentBuild,
    );
    final rawServerApk =
        bestUpdatePayload['apk_url'] ?? bestUpdatePayload['apkUrl'];
    final serverApk = rawServerApk?.toString() ??
        publishedRelease.apkUrl ??
        defaultApkUrl;

    return UpdateModel.upToDate(
      currentVersion: currentVersion,
      currentBuild: currentBuild,
      publishedVersion:
          bestVersionStr.isNotEmpty ? bestVersionStr : currentVersion,
      publishedBuild: bestVersionCode > 0 ? bestVersionCode : currentBuild,
      changelog: publishedRelease.changelog,
      apkUrl: serverApk,
      apkName: publishedRelease.apkName,
      fileSize: publishedRelease.fileSize,
      sha256: publishedRelease.sha256,
      publishedAt: publishedRelease.publishedAt,
      targetRoles: publishedRelease.targetRoles,
    );
  }

  static Future<UpdateModel?> checkAndNotifyUpdate(
    BuildContext context, {
    bool silent = false,
    bool notifyPush = true,
    bool ignoreCooldown = false,
  }) async {
    try {
      final update = await checkForUpdate();
      if (!context.mounted) return update;

      if (update.updateAvailable) {
        final prefs = await SharedPreferences.getInstance();
        final lastPopupTime = prefs.getInt(prefKeyLastUpdatePopup) ?? 0;
        final now = DateTime.now().millisecondsSinceEpoch;
        final bool isCooldownActive = !update.mandatory &&
            !ignoreCooldown &&
            (now - lastPopupTime < updatePopupCooldown.inMilliseconds);

        if (isCooldownActive) {
          debugPrint(
              '[UpdateService] Actualización v${update.version} disponible pero omitida por cooldown de avisos (${((now - lastPopupTime) / 60000).toStringAsFixed(0)} min transcurridos).');
          return update;
        }

        await prefs.setInt(prefKeyLastUpdatePopup, now);

        if (notifyPush) {
          await PushNotificationService.showLocalNotification(
            title: '🚀 Kirux — Nueva actualización disponible',
            body: '¡Kirux v${update.version} está lista! Toca para actualizar.',
            payloadData: {
              'type': 'update',
              'version': update.version,
              'version_code': update.versionCode,
              'mandatory': update.mandatory,
            },
          );
        }

        if (!context.mounted) return update;

        showUpdateDialog(context, update, showLater: !update.mandatory);
      }
      return update;
    } catch (e) {
      debugPrint('UpdateService checkAndNotifyUpdate error: $e');
      return null;
    }
  }

  static Timer? _updatePollTimer;

  static void listenRealtimeUpdates(BuildContext context) {
    _updatePollTimer?.cancel();
    _updatePollTimer = Timer.periodic(const Duration(minutes: 5), (_) async {
      debugPrint('[UpdateService] Polling for app updates...');
      if (context.mounted) {
        await checkAndNotifyUpdate(context, silent: false, notifyPush: true);
      } else {
        _updatePollTimer?.cancel();
      }
    });
  }

  static Future<void> markUpdateInstalled(String version, int build) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefKeyInstalledVersion, version);
      await prefs.setInt(prefKeyInstalledBuild, build);
      await prefs.setBool('kirux_update_pending_welcome', true);
    } catch (_) {}
  }

  static Future<List<String>> buildApkCandidates({
    String? primaryUrl,
    String apkName = defaultApkName,
    int versionCode = 0,
  }) async {
    final ordered = apkCandidateUrls(primaryUrl: primaryUrl, apkName: apkName);

    List<Map<String, dynamic>> bad = const [];
    try {
      final prefs = await SharedPreferences.getInstance();

      final remembered = prefs.getString(prefKeyLastGoodApkUrl) ?? '';
      if (remembered.contains('|')) {
        final parts = remembered.split('|');
        final rememberedUrl = normalizeApkUrl(parts.first);
        final rememberedBuild =
            int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
        if (rememberedUrl != null &&
            (versionCode == 0 || rememberedBuild == versionCode)) {
          if (ordered.contains(rememberedUrl)) {
            ordered.remove(rememberedUrl);
            ordered.insert(0, rememberedUrl);
          } else {
            await prefs.remove(prefKeyLastGoodApkUrl);
          }
        }
      }

      bad = await _readBadApkUrls();
    } catch (_) {}

    final filtered =
        ordered.where((url) => !_isMarkedBad(bad, url, versionCode)).toList();
    return filtered;
  }

  static List<String> apkCandidateUrls({
    String? primaryUrl,
    String apkName = defaultApkName,
  }) {
    final requestedName =
        apkName.trim().isEmpty ? defaultApkName : apkName.trim();
    final name = RegExp(r'^[A-Za-z0-9._-]+\.apk$', caseSensitive: false)
            .hasMatch(requestedName)
        ? requestedName
        : defaultApkName;

    final raw = <String?>[
      primaryUrl,
      '${AppConfig.updateDownloadBaseUrl}/releases/$name',
    ];

    final ordered = <String>[];
    for (final url in raw) {
      final clean = normalizeApkUrl(url);
      if (clean == null || ordered.contains(clean)) continue;
      ordered.add(clean);
    }
    return ordered;
  }

  static String? normalizeApkUrl(String? url) {
    if (url == null) return null;
    var clean = url.trim();
    if (clean.isEmpty) return null;
    final base = Uri.parse('${AppConfig.updateDownloadBaseUrl}/');
    if (clean.startsWith('//')) clean = 'https:$clean';
    Uri? parsed;
    if (clean.startsWith('https://')) {
      parsed = Uri.tryParse(clean);
    } else if (clean.startsWith('/')) {
      parsed = base.resolveUri(Uri.parse(clean));
    } else {
      parsed = base.resolve(clean);
    }
    const allowedHosts = {
      'update.kirux.eu',
      'updates.kirux.eu',
    };
    if (parsed == null ||
        parsed.scheme != 'https' ||
        !allowedHosts.contains(parsed.host.toLowerCase()) ||
        (parsed.hasPort && parsed.port != 443) ||
        parsed.userInfo.isNotEmpty ||
        parsed.path != '/kirux/releases/$defaultApkName') {
      return null;
    }
    return parsed.replace(query: null, fragment: null).toString();
  }

  static Future<List<Map<String, dynamic>>> _readBadApkUrls() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefKeyBadApkUrls);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final now = DateTime.now().millisecondsSinceEpoch;
      final result = <Map<String, dynamic>>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final ts = map['ts'] is int
            ? map['ts'] as int
            : int.tryParse('${map['ts']}') ?? 0;
        if (now - ts <= badApkUrlTtl.inMilliseconds) result.add(map);
      }
      return result;
    } catch (_) {
      return [];
    }
  }

  static bool _isMarkedBad(
      List<Map<String, dynamic>> bad, String url, int versionCode) {
    for (final entry in bad) {
      if (entry['url'] != url) continue;
      final build = entry['build'] is int
          ? entry['build'] as int
          : int.tryParse('${entry['build']}') ?? 0;
      if (versionCode == 0 || build == versionCode) return true;
    }
    return false;
  }

  static Future<void> _markBadApkUrl(String url, int versionCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = await _readBadApkUrls();
      list.removeWhere((entry) => entry['url'] == url);
      list.add({
        'url': url,
        'build': versionCode,
        'ts': DateTime.now().millisecondsSinceEpoch,
      });
      await prefs.setString(prefKeyBadApkUrls, jsonEncode(list));
    } catch (_) {}
  }

  static Future<void> _rememberGoodApkUrl(String url, int versionCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefKeyLastGoodApkUrl, '$url|$versionCode');
    } catch (_) {}
  }

  static Future<void> _deleteFileQuietly(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  static String _hostLabel(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.host.isEmpty ? url : uri.host;
    } catch (_) {
      return url;
    }
  }

  static String describeDownloadError(Object error) {
    if (error is ApkDownloadException) return error.message;
    if (error is DioException) {
      if (error.response?.statusCode == 404) {
        return 'El archivo APK no se encontró en el servidor (404).';
      }
      if (error.response?.statusCode == 401 ||
          error.response?.statusCode == 403) {
        return 'Acceso no autorizado en este servidor (${error.response?.statusCode}).';
      }
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.sendTimeout:
          return 'Se agotó el tiempo de conexión con el servidor de descargas.';
        case DioExceptionType.connectionError:
          return 'No se pudo conectar con el servidor de descargas.';
        case DioExceptionType.badResponse:
          return 'El servidor respondió con un error (${error.response?.statusCode ?? 'desconocido'}).';
        case DioExceptionType.cancel:
          return 'Descarga cancelada.';
        default:
          return 'Fallo de red al descargar el APK.';
      }
    }
    return '$error';
  }

  static Future<ApkDownloadResult> downloadAndVerifyApk({
    String? primaryUrl,
    String apkName = defaultApkName,
    int expectedSize = 0,
    String? expectedSha256,
    int versionCode = 0,
    CancelToken? cancelToken,
    Duration receiveTimeout = const Duration(minutes: 10),
    void Function(double fraction, String status)? onProgress,
  }) async {
    final candidates = await buildApkCandidates(
      primaryUrl: primaryUrl,
      apkName: apkName,
      versionCode: versionCode,
    );

    final supportDir = await getApplicationSupportDirectory();
    final updatesDir = Directory('${supportDir.path}/updates');
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }
    try {
      await for (final entity in updatesDir.list()) {
        if (entity is File && entity.path.toLowerCase().endsWith('.apk')) {
          await entity.delete().catchError((_) => entity);
        }
      }
    } catch (_) {}
    final errors = <String>[];

    for (var index = 0; index < candidates.length; index++) {
      final url = candidates[index];
      final suffix = candidates.length > 1
          ? ' (servidor ${index + 1}/${candidates.length})'
          : '';
      final savePath =
          '${updatesDir.path}/kirux_update_${DateTime.now().millisecondsSinceEpoch}_$index.apk';

      try {
        onProgress?.call(0.0, 'Conectando con el servidor$suffix...');

        final dio = Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 25),
          receiveTimeout: receiveTimeout,
        ));

        await dio.download(
          url,
          savePath,
          cancelToken: cancelToken,
          options: Options(
            validateStatus: (status) =>
                status != null && status >= 200 && status < 300,
          ),
          onReceiveProgress: (received, total) {
            if (total > 0) {
              final fraction = (received / total).clamp(0.0, 1.0);
              final mbReceived = (received / (1024 * 1024)).toStringAsFixed(1);
              final mbTotal = (total / (1024 * 1024)).toStringAsFixed(1);
              onProgress?.call(
                fraction,
                '$mbReceived MB / $mbTotal MB (${(fraction * 100).toInt()}%)$suffix',
              );
            } else {
              final mbReceived = (received / (1024 * 1024)).toStringAsFixed(1);
              onProgress?.call(0.0, 'Descargando: $mbReceived MB$suffix');
            }
          },
        );

        onProgress?.call(1.0, 'Verificando integridad del paquete$suffix...');
        final verification = await ApkVerifier.verifyFile(
          savePath,
          expectedSize: expectedSize,
          expectedSha256: expectedSha256,
          onEntry: (verified, total, _) {
            if (total > 0) {
              onProgress?.call(1.0,
                  'Verificando APK: $verified/$total archivos internos...');
            }
          },
        );

        if (verification.isValid) {
          debugPrint(
              '[UpdateService] APK verificado desde ${_hostLabel(url)}: ${verification.message}');
          await _rememberGoodApkUrl(url, versionCode);
          return ApkDownloadResult(
            filePath: savePath,
            sourceUrl: url,
            verification: verification,
          );
        }

        debugPrint(
            '[UpdateService] APK inválido en ${_hostLabel(url)}: ${verification.message}');
        errors.add('${_hostLabel(url)}: ${verification.message}');
        await _markBadApkUrl(url, versionCode);
        await _deleteFileQuietly(savePath);
        onProgress?.call(
          0.0,
          'El servidor ${_hostLabel(url)} entregó un paquete dañado. Probando otro espejo...',
        );
      } catch (e) {
        if (e is DioException && CancelToken.isCancel(e)) rethrow;
        final message = describeDownloadError(e);
        debugPrint(
            '[UpdateService] Error descargando desde ${_hostLabel(url)}: $message');
        errors.add('${_hostLabel(url)}: $message');
        await _deleteFileQuietly(savePath);
      }
    }

    throw ApkDownloadException(
      'No se pudo obtener un APK válido desde ningún servidor. '
      'Se descartaron los paquetes dañados para no romper la instalación.\n'
      '${errors.map((e) => '• $e').join('\n')}',
      details: errors,
    );
  }

  static Future<bool> hasInstallPermission() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      final status = await Permission.requestInstallPackages.status;
      return status.isGranted;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> ensureInstallPermission(
    BuildContext context, {
    bool showSnackBar = true,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      final status = await Permission.requestInstallPackages.status;
      if (status.isGranted) return true;

      final result = await Permission.requestInstallPackages.request();
      if (result.isGranted) return true;

      if (showSnackBar && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Activa "Instalar apps desconocidas" para Kirux y vuelve a intentarlo.',
            ),
            backgroundColor: Colors.orange,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> showVersionBottomSheet(BuildContext context) async {
    if (Platform.isIOS) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const _IosUpdateGuidanceSheet(),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _VersionModalSheet(),
    );
  }

  static void disposeRealtime() {
    _updatePollTimer?.cancel();
    _updatePollTimer = null;
  }
}

class _IosUpdateGuidanceSheet extends StatefulWidget {
  const _IosUpdateGuidanceSheet();

  @override
  State<_IosUpdateGuidanceSheet> createState() =>
      _IosUpdateGuidanceSheetState();
}

class _IosUpdateGuidanceSheetState extends State<_IosUpdateGuidanceSheet> {
  UpdateModel? _update;
  String? _error;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final update = await UpdateService.checkForUpdate();
      if (mounted) setState(() => _update = update);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      decoration: BoxDecoration(
        color: colors.cardElevated,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: colors.border),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                AdaptiveIcon(
                  Icons.system_update_rounded,
                  color: colors.primary,
                  size: 24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Actualizaciones de iOS',
                    style: TextStyle(
                      color: colors.text,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  onPressed: () => Navigator.pop(context),
                  icon: AdaptiveIcon(Icons.close_rounded, color: colors.subtext),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_checking)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_error != null)
              Text(
                'No se pudo comprobar la versión: $_error',
                style: TextStyle(color: colors.error, height: 1.4),
              )
            else ...[
              Text(
                _update?.updateAvailable == true
                    ? 'Hay una versión nueva: ${_update!.version}'
                    : (_update?.title ?? 'Consulta completada'),
                style: TextStyle(
                  color: colors.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (_update?.changelog.isNotEmpty == true) ...[
                const SizedBox(height: 6),
                Text(
                  _update!.changelog.join('\n'),
                  style: TextStyle(color: colors.subtext, height: 1.4),
                ),
              ],
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _checking
                  ? null
                  : () => UrlHelper.openUrl('https://kirux.eu/updates.html'),
              icon: const AdaptiveIcon(Icons.open_in_new_rounded, size: 18),
              label: const Text('Ver y descargar la IPA'),
            ),
            if (!_checking && _error != null)
              TextButton.icon(
                onPressed: _check,
                icon: const AdaptiveIcon(Icons.refresh_rounded, size: 17),
                label: const Text('Volver a comprobar'),
              ),
          ],
        ),
        ),
      ),
    );
  }
}

class UpdateCheckException implements Exception {
  const UpdateCheckException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ApkDownloadResult {
  const ApkDownloadResult({
    required this.filePath,
    required this.sourceUrl,
    required this.verification,
  });

  final String filePath;
  final String sourceUrl;
  final ApkVerificationResult verification;
}

class ApkDownloadException implements Exception {
  const ApkDownloadException(this.message, {this.details = const []});

  final String message;
  final List<String> details;

  @override
  String toString() => message;
}

class _VersionModalSheet extends StatefulWidget {
  const _VersionModalSheet();

  @override
  State<_VersionModalSheet> createState() => _VersionModalSheetState();
}

class _VersionModalSheetState extends State<_VersionModalSheet> {
  bool _checking = true;
  UpdateModel? _updateInfo;
  String _currentVersion = '0.5.18';
  int _currentBuild = 6300;

  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  String _downloadStatus = '';
  String? _downloadedFilePath;
  CancelToken? _cancelToken;
  String? _downloadError;
  String? _checkError;

  @override
  void initState() {
    super.initState();
    UpdateService.getCurrentAppVersion().then((info) {
      if (mounted) {
        setState(() {
          _currentVersion = info['version']?.toString() ?? '0.5.18';
          _currentBuild = (info['build'] as int?) ?? 6300;
        });
      }
    });
    _load();
  }

  @override
  void dispose() {
    _cancelToken?.cancel('Modal cerrado');
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _checking = true;
      _downloadError = null;
      _checkError = null;
      _downloadedFilePath = null;
      _isDownloading = false;
    });
    try {
      final res = await UpdateService.checkForUpdate();
      if (mounted) {
        setState(() {
          _updateInfo = res;
          _checking = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _updateInfo = null;
          _checkError =
              'No se pudo consultar el servidor. Comprueba tu conexión y vuelve a intentarlo.';
          _checking = false;
        });
      }
    }
  }

  Future<void> _requestPermissionsAndDownload() async {
    final apkUrl = _updateInfo?.apkUrl ?? UpdateService.defaultApkUrl;

    if (kIsWeb) {
      UrlHelper.openUrl(apkUrl);
      return;
    }

    setState(() {
      _downloadError = null;
    });

    if (Platform.isAndroid) {
      final granted = await UpdateService.ensureInstallPermission(context);
      if (!granted) return;
    }

    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.0;
      _downloadStatus = 'Conectando al servidor...';
      _cancelToken = CancelToken();
    });

    try {
      final result = await UpdateService.downloadAndVerifyApk(
        primaryUrl: apkUrl,
        apkName: _updateInfo?.apkName ?? UpdateService.defaultApkName,
        expectedSize: _updateInfo?.fileSize ?? 0,
        expectedSha256: _updateInfo?.sha256,
        versionCode: _updateInfo?.versionCode ?? 0,
        cancelToken: _cancelToken,
        onProgress: (fraction, status) {
          if (!mounted) return;
          setState(() {
            _downloadProgress = fraction;
            _downloadStatus = status;
          });
        },
      );

      if (!mounted) return;

      setState(() {
        _isDownloading = false;
        _downloadProgress = 1.0;
        _downloadedFilePath = result.filePath;
        _downloadStatus = '¡Descarga verificada! Abriendo instalador...';
      });

      await _installApk(result.filePath);
    } catch (e) {
      if (!mounted) return;
      if (CancelToken.isCancel(e as dynamic)) {
        setState(() {
          _isDownloading = false;
          _downloadStatus = 'Descarga cancelada';
        });
        return;
      }

      setState(() {
        _isDownloading = false;
        _downloadError = UpdateService.describeDownloadError(e);
      });
    }
  }

  Future<void> _installApk(String filePath) async {
    try {
      final apkFile = File(filePath);
      if (!await apkFile.exists() || await apkFile.length() == 0) {
        if (mounted) {
          setState(() {
            _downloadedFilePath = null;
            _downloadError = null;
          });
        }
        await _requestPermissionsAndDownload();
        return;
      }
      final resolvedPath = apkFile.absolute.path;
      if (Platform.isAndroid) {
        final granted = await UpdateService.ensureInstallPermission(context);
        if (!granted) return;
        try {
          final result =
              await const MethodChannel('kirux/updates').invokeMethod<String>(
            'installApk',
            {'apkPath': resolvedPath, 'path': resolvedPath},
          );
          if (result == 'needs_permission' && mounted) {
            setState(() => _downloadStatus =
                'Concede permiso para instalar aplicaciones a Kirux y vuelve a abrir el archivo descargado.');
          }
          return;
        } catch (channelError) {
          debugPrint('[UpdateService] Native installApk fallback: $channelError');
        }
      }
      final res = await OpenFilex.open(
        resolvedPath,
        type: 'application/vnd.android.package-archive',
      );
      if (res.type != ResultType.done && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Aviso: ${res.message}'),
            backgroundColor: Colors.orange,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al abrir instalador: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _cancelDownload() {
    _cancelToken?.cancel('Cancelado por el usuario');
    setState(() {
      _isDownloading = false;
      _downloadProgress = 0.0;
      _downloadStatus = 'Descarga cancelada';
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final cardBg = colors.cardElevated;
    final textColor = colors.text;
    final subtextColor = colors.subtext;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: colors.border.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 30,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: colors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: colors.glowShadow,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      'assets/images/favicon.png',
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kirux',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                        color: colors.primary,
                        letterSpacing: -0.5,
                      ),
                    ),
                    Text(
                      'Versión actual: v${_updateInfo?.currentVersion ?? _currentVersion} (Build ${_updateInfo?.currentBuild ?? _currentBuild})',
                      style: TextStyle(
                        color: subtextColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 22),
            if (_checking) ...[
              Container(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Verificando actualizaciones...',
                      style: TextStyle(
                        color: subtextColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (_checkError != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(20),
                  border:
                      Border.all(color: Colors.orange.withValues(alpha: 0.4)),
                ),
                child: Column(
                  children: [
                    const AdaptiveIcon(Icons.cloud_off_rounded,
                        color: Colors.orange, size: 34),
                    const SizedBox(height: 10),
                    Text(
                      'No se pudo comprobar',
                      style: TextStyle(
                          color: textColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 15),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _checkError!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: subtextColor, fontSize: 12.5),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _load,
                      icon: const AdaptiveIcon(Icons.refresh_rounded, size: 17),
                      label: const Text('Volver a comprobar'),
                    ),
                  ],
                ),
              ),
            ] else if (_updateInfo != null && _updateInfo!.updateAvailable) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            gradient: colors.primaryGradient,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '¡NUEVA VERSIÓN DISPONIBLE!',
                            style: TextStyle(
                              color: colors.onPrimary,
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _updateInfo!.title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_updateInfo!.changelog.isNotEmpty) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Novedades de esta versión:',
                          style: TextStyle(
                            color: colors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      ...(_updateInfo!.changelog.take(4).map((item) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('• ',
                                    style: TextStyle(
                                        color: colors.primary,
                                        fontWeight: FontWeight.bold)),
                                Expanded(
                                  child: Text(
                                    item,
                                    style: TextStyle(
                                      color: subtextColor,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ))),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (_isDownloading) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: colors.primary.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colors.primary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Descargando actualización...',
                                style: TextStyle(
                                  color: textColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                          GestureDetector(
                            onTap: _cancelDownload,
                            child: const Text(
                              'Cancelar',
                              style: TextStyle(
                                color: Colors.redAccent,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value:
                              _downloadProgress > 0 ? _downloadProgress : null,
                          minHeight: 8,
                          backgroundColor: colors.inputBg,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _downloadStatus,
                        style: TextStyle(
                          color: colors.subtext,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ] else if (_downloadedFilePath != null) ...[
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () => _installApk(_downloadedFilePath!),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const AdaptiveIcon(Icons.install_mobile_rounded, size: 20),
                    label: const Text(
                      'Instalar Actualización APK',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ] else ...[
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _requestPermissionsAndDownload,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const AdaptiveIcon(Icons.download_rounded, size: 20),
                    label: const Text(
                      'Descargar e Instalar Actualización',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (_downloadError != null) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _downloadError!,
                    textAlign: TextAlign.center,
                    style:
                        const TextStyle(color: Colors.redAccent, fontSize: 12),
                  ),
                ),
              ],
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () => UrlHelper.launchDiscord(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF5865F2),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const AdaptiveIcon(Icons.discord, size: 20),
                  label: const Text(
                    'Ver en Discord Oficial',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                ),
              ),
            ] else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.green.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const AdaptiveIcon(
                        Icons.check_circle_rounded,
                        color: Colors.greenAccent,
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Tienes la versión más reciente',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tu aplicación Kirux está totalmente actualizada a la versión ${_updateInfo?.currentVersion ?? _currentVersion} (Build ${_updateInfo?.currentBuild ?? _currentBuild}).',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: subtextColor,
                        fontSize: 13,
                        height: 1.3,
                      ),
                    ),
                    if (_updateInfo != null &&
                        _updateInfo!.changelog.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.inputBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: colors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Novedades del servidor:',
                              style: TextStyle(
                                color: colors.primary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ..._updateInfo!.changelog
                                .take(3)
                                .map((item) => Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text('• ',
                                              style: TextStyle(
                                                  color: colors.primary,
                                                  fontWeight: FontWeight.bold)),
                                          Expanded(
                                            child: Text(
                                              item,
                                              style: TextStyle(
                                                  color: textColor,
                                                  fontSize: 11.5),
                                            ),
                                          ),
                                        ],
                                      ),
                                    )),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (_isDownloading) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: colors.primary.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value:
                              _downloadProgress > 0 ? _downloadProgress : null,
                          minHeight: 8,
                          backgroundColor: colors.inputBg,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _downloadStatus,
                        style: TextStyle(
                            color: colors.subtext,
                            fontSize: 12,
                            fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ] else ...[
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: _requestPermissionsAndDownload,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const AdaptiveIcon(Icons.download_rounded, size: 18),
                    label: const Text(
                      'Descargar APK desde el Servidor',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                width: double.infinity,
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: _load,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.primary,
                    side: BorderSide(
                        color: colors.primary.withValues(alpha: 0.5)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const AdaptiveIcon(Icons.refresh_rounded, size: 18),
                  label: const Text(
                    'Volver a comprobar',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

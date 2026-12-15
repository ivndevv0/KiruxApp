import '../user/user_model.dart';

class UpdateModel {
  final bool updateAvailable;
  final String currentVersion;
  final int currentBuild;
  final String version;
  final int versionCode;
  final String title;
  final List<String> changelog;
  final bool mandatory;
  final String? apkUrl;
  final String apkName;
  final int fileSize;
  final String? sha256;
  final DateTime publishedAt;
  final String discordUrl;
  final bool forcedByAdmin;
  final List<String> targetRoles;

  const UpdateModel({
    required this.updateAvailable,
    this.currentVersion = '0.3.5',
    this.currentBuild = 19,
    required this.version,
    required this.versionCode,
    required this.title,
    required this.changelog,
    required this.mandatory,
    this.apkUrl,
    required this.apkName,
    required this.fileSize,
    this.sha256,
    required this.publishedAt,
    this.discordUrl = 'https://discord.gg/K8FQrFj7mK',
    this.forcedByAdmin = false,
    this.targetRoles = const ['all'],
  });

  bool isRoleAllowed(dynamic user) {
    if (targetRoles.isEmpty || targetRoles.contains('all') || targetRoles.contains('*')) {
      return true;
    }
    if (user == null) return false;

    final allowed = targetRoles.map((r) => r.toLowerCase().trim()).toSet();

    if (user is UserModel) {
      if (user.isCeo || user.isDev || user.isAdmin) return true;
      if (user.isBetaTester && (allowed.contains('betatester') || allowed.contains('beta') || allowed.contains('tester'))) {
        return true;
      }
      if (user.isMod && allowed.contains('mod')) return true;
      final uRole = user.role?.toLowerCase().trim();
      if (uRole != null && allowed.contains(uRole)) return true;
      return false;
    }

    if (user is Map) {
      final isCeo = user['is_ceo'] == true || user['role'] == 'owner' || user['role'] == 'ceo';
      final isDev = user['is_dev'] == true || user['role'] == 'dev';
      final isAdmin = user['is_admin'] == true || user['role'] == 'admin';
      final isBeta = user['is_betatester'] == true || user['role'] == 'betatester' || user['role'] == 'tester';
      final isMod = user['is_mod'] == true || user['role'] == 'mod';
      final uRole = user['role']?.toString().toLowerCase().trim();

      if (isCeo || isDev || isAdmin) return true;
      if (isBeta && (allowed.contains('betatester') || allowed.contains('beta') || allowed.contains('tester'))) {
        return true;
      }
      if (isMod && allowed.contains('mod')) return true;
      if (uRole != null && allowed.contains(uRole)) return true;
      return false;
    }

    return false;
  }

  static int compareSemver(String a, String b) {
    final cleanA = a.replaceFirst(RegExp(r'^v', caseSensitive: false), '').split('+')[0].trim();
    final cleanB = b.replaceFirst(RegExp(r'^v', caseSensitive: false), '').split('+')[0].trim();
    final partsA = cleanA.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final partsB = cleanB.split('.').map((e) => int.tryParse(e) ?? 0).toList();

    while (partsA.length < 3) {
      partsA.add(0);
    }
    while (partsB.length < 3) {
      partsB.add(0);
    }

    for (int i = 0; i < 3; i++) {
      if (partsA[i] > partsB[i]) return 1;
      if (partsA[i] < partsB[i]) return -1;
    }
    return 0;
  }

  static bool isNewerVersion({
    required String currentVersion,
    required int currentBuild,
    required String remoteVersion,
    required int remoteBuild,
  }) {
    if (remoteBuild > 0 && currentBuild > 0) return remoteBuild > currentBuild;
    return compareSemver(remoteVersion, currentVersion) > 0;
  }

  factory UpdateModel.upToDate({
    String currentVersion = '0.3.38',
    int currentBuild = 158,
    String? publishedVersion,
    int? publishedBuild,
    List<String>? changelog,
    String? apkUrl,
    String? apkName,
    String? title,
    int fileSize = 0,
    String? sha256,
    DateTime? publishedAt,
    List<String> targetRoles = const ['all'],
  }) {
    return UpdateModel(
      updateAvailable: false,
      currentVersion: currentVersion,
      currentBuild: currentBuild,
      version: publishedVersion ?? currentVersion,
      versionCode: publishedBuild ?? currentBuild,
      title: title ?? 'Kirux está al día',
      changelog: changelog ?? const ['Tienes la versión más reciente instalada.'],
      mandatory: false,
      apkUrl: apkUrl,
      apkName: apkName ?? 'Kirux-Android.apk',
      fileSize: fileSize,
      sha256: sha256,
      publishedAt: publishedAt ?? DateTime.now(),
      discordUrl: 'https://discord.gg/K8FQrFj7mK',
      targetRoles: targetRoles,
    );
  }

  factory UpdateModel.available({
    required String currentVersion,
    required int currentBuild,
    required String version,
    required int versionCode,
    String? title,
    List<String>? changelog,
    bool mandatory = false,
    String? apkUrl,
    String apkName = '',
    int fileSize = 0,
    String? sha256,
    DateTime? publishedAt,
    String discordUrl = 'https://discord.gg/K8FQrFj7mK',
    bool forcedByAdmin = false,
    List<String> targetRoles = const ['all'],
  }) {
    return UpdateModel(
      updateAvailable: true,
      currentVersion: currentVersion,
      currentBuild: currentBuild,
      version: version,
      versionCode: versionCode,
      title: title ?? 'Kirux v$version',
      changelog: changelog ?? const ['Nueva actualización disponible.'],
      mandatory: mandatory,
      apkUrl: apkUrl,
      apkName: apkName,
      fileSize: fileSize,
      sha256: sha256,
      publishedAt: publishedAt ?? DateTime.now(),
      discordUrl: discordUrl,
      forcedByAdmin: forcedByAdmin,
      targetRoles: targetRoles,
    );
  }

  factory UpdateModel.fromJson(
    Map<String, dynamic> json, {
    String currentVersion = '0.3.5',
    int currentBuild = 17,
  }) {
    final Map<String, dynamic> platformData = (json['android'] is Map<String, dynamic>)
        ? json['android'] as Map<String, dynamic>
        : (json['android'] is Map ? Map<String, dynamic>.from(json['android'] as Map) : json);

    final remoteVer = (platformData['version'] ?? json['androidVersion'] ?? json['version'])?.toString() ?? currentVersion;
    final rawCode = platformData['versionCode'] ?? platformData['version_code'] ?? json['androidVersionCode'] ?? json['android_version_code'] ?? json['versionCode'] ?? json['version_code'];
    final remoteCode = rawCode is int
        ? rawCode
        : (int.tryParse(rawCode?.toString() ?? '') ?? 0);

    List<String> roles = const ['all'];
    final rawRoles = platformData['target_roles'] ?? platformData['targetRoles'] ?? json['target_roles'] ?? json['targetRoles'];
    if (rawRoles is List) {
      roles = rawRoles.map((e) => e.toString().trim().toLowerCase()).where((e) => e.isNotEmpty).toList();
    } else if (rawRoles is String && rawRoles.isNotEmpty) {
      roles = rawRoles.split(',').map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toList();
    }

    final isNewer = isNewerVersion(
      currentVersion: currentVersion,
      currentBuild: currentBuild,
      remoteVersion: remoteVer,
      remoteBuild: remoteCode,
    );

    return UpdateModel(
      updateAvailable: isNewer,
      currentVersion: currentVersion,
      currentBuild: currentBuild,
      version: remoteVer,
      versionCode: remoteCode,
      title: (platformData['title'] ?? json['title'])?.toString() ?? 'Kirux v$remoteVer',
      changelog: (platformData['changelog'] is List ? platformData['changelog'] as List : json['changelog'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          ['Nueva versión disponible.'],
      mandatory: (platformData['mandatory'] == true || json['mandatory'] == true) && isNewer,
      apkUrl: (platformData['apkUrl'] ?? platformData['apk_url'] ?? json['apkUrl'] ?? json['apk_url'])?.toString(),
      apkName: (platformData['apkName'] ?? json['apkName'])?.toString() ?? 'Kirux-Android.apk',
      fileSize: platformData['fileSize'] is int
          ? platformData['fileSize'] as int
          : (json['fileSize'] is int
              ? json['fileSize'] as int
              : (int.tryParse((platformData['fileSize'] ?? json['fileSize'])?.toString() ?? '') ?? 0)),
      sha256: (platformData['sha256'] ?? json['sha256'])?.toString(),
      publishedAt: json['publishedAt'] != null
          ? DateTime.tryParse(json['publishedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      discordUrl: (json['discordUrl'] ?? json['discord_url'])?.toString() ?? 'https://discord.gg/K8FQrFj7mK',
      forcedByAdmin: (platformData['forcedByAdmin'] == true || json['forcedByAdmin'] == true) && isNewer,
      targetRoles: roles,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'updateAvailable': updateAvailable,
      'currentVersion': currentVersion,
      'currentBuild': currentBuild,
      'version': version,
      'versionCode': versionCode,
      'title': title,
      'changelog': changelog,
      'mandatory': mandatory,
      'apkUrl': apkUrl,
      'apkName': apkName,
      'fileSize': fileSize,
      'sha256': sha256,
      'publishedAt': publishedAt.toIso8601String(),
      'discordUrl': discordUrl,
      'forcedByAdmin': forcedByAdmin,
      'target_roles': targetRoles,
      'targetRoles': targetRoles,
    };
  }
}

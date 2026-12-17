import 'dart:convert';
import 'package:flutter/material.dart';
import '../../utils/url_helper.dart';

enum StaffRole {
  none,
  mod,
  admin,
  dev,
  owner,
  betatester;

  String get label {
    switch (this) {
      case StaffRole.owner:
        return 'OWNER';
      case StaffRole.dev:
        return 'DEV';
      case StaffRole.admin:
        return 'ADMIN';
      case StaffRole.mod:
        return 'MOD';
      case StaffRole.betatester:
        return 'BETA';
      case StaffRole.none:
        return 'Usuario';
    }
  }

  String get title {
    switch (this) {
      case StaffRole.owner:
        return 'Owner / Propietario';
      case StaffRole.dev:
        return 'Desarrollador';
      case StaffRole.admin:
        return 'Administrador';
      case StaffRole.mod:
        return 'Moderador';
      case StaffRole.betatester:
        return 'Beta Tester';
      case StaffRole.none:
        return 'Usuario normal';
    }
  }

  Color get color {
    switch (this) {
      case StaffRole.owner:
        return const Color(0xFFFFD700);
      case StaffRole.dev:
        return const Color(0xFFA855F7);
      case StaffRole.admin:
        return const Color(0xFF00C853);
      case StaffRole.mod:
        return const Color(0xFF007AFF);
      case StaffRole.betatester:
        return const Color(0xFF06B6D4);
      case StaffRole.none:
        return Colors.grey;
    }
  }

  IconData get icon {
    switch (this) {
      case StaffRole.owner:
        return Icons.workspace_premium_rounded;
      case StaffRole.dev:
        return Icons.code_rounded;
      case StaffRole.admin:
        return Icons.bolt_rounded;
      case StaffRole.mod:
        return Icons.shield_rounded;
      case StaffRole.betatester:
        return Icons.science_rounded;
      case StaffRole.none:
        return Icons.person_rounded;
    }
  }

  bool get canViewStats => this != StaffRole.none;
  bool get canModeratePosts => this != StaffRole.none;
  bool get canModerateReports => this != StaffRole.none;
  bool get canManageUsers =>
      this == StaffRole.admin ||
      this == StaffRole.dev ||
      this == StaffRole.owner;
  bool get canManageStickers =>
      this == StaffRole.admin ||
      this == StaffRole.dev ||
      this == StaffRole.owner;
  bool get canManageAds =>
      this == StaffRole.admin ||
      this == StaffRole.dev ||
      this == StaffRole.owner;
  bool get canManageBadges =>
      this == StaffRole.admin ||
      this == StaffRole.dev ||
      this == StaffRole.owner;
  bool get canManageConfig =>
      this == StaffRole.admin ||
      this == StaffRole.dev ||
      this == StaffRole.owner;
  bool get canManageRoles =>
      this == StaffRole.admin ||
      this == StaffRole.dev ||
      this == StaffRole.owner;
}

class UserModel {
  final String id;
  final String fullName;
  final String username;
  final String? email;
  final String? phone;
  final String avatarUrl;
  final String? avatarRingColor;
  final String? bannerUrl;
  final String? bio;
  final String? website;
  final bool isMod;
  final bool isAdmin;
  final bool isDev;
  final bool isVerified;
  final bool isCeo;
  final bool isBetaTester;
  final bool isSponsor;
  final String? role;
  final String? equippedBadgeId;
  final List<String> featuredBadgeIds;
  final int activityStreak;
  final bool isFollowing;
  final bool isRequested;
  final int postsCount;
  final int followersCount;
  final int followingCount;
  final DateTime? createdAt;
  final DateTime? bannedUntil;

  final bool notifLikes;
  final bool notifComments;
  final bool notifFollows;
  final bool notifDms;
  final bool notifMentions;
  final bool notifUpdates;
  final bool accountPrivate;
  final String dmPrivacy;
  final bool showOnline;
  final bool showBirthDate;
  final bool allowTagging;
  final String language;
  final String contentFilter;
  final bool isBlockedByMe;
  final bool hasBlockedMe;

  UserModel({
    required this.id,
    required this.fullName,
    required this.username,
    this.email,
    this.phone,
    required this.avatarUrl,
    this.avatarRingColor,
    this.bannerUrl,
    this.bio,
    this.website,
    this.isMod = false,
    this.isAdmin = false,
    this.isDev = false,
    this.isVerified = false,
    this.isCeo = false,
    this.isBetaTester = false,
    this.isSponsor = false,
    this.role,
    this.equippedBadgeId,
    this.featuredBadgeIds = const [],
    this.activityStreak = 0,
    this.isFollowing = false,
    this.isRequested = false,
    this.postsCount = 0,
    this.followersCount = 0,
    this.followingCount = 0,
    this.createdAt,
    this.bannedUntil,
    this.notifLikes = true,
    this.notifComments = true,
    this.notifFollows = true,
    this.notifDms = true,
    this.notifMentions = true,
    this.notifUpdates = true,
    this.accountPrivate = false,
    this.dmPrivacy = 'everyone',
    this.showOnline = true,
    this.showBirthDate = false,
    this.allowTagging = true,
    this.language = 'es',
    this.contentFilter = 'standard',
    this.isBlockedByMe = false,
    this.hasBlockedMe = false,
  });

  StaffRole get staffRole {
    final r = role?.toLowerCase().trim() ?? '';
    if (isCeo ||
        r == 'owner' ||
        r == 'ceo' ||
        r == 'co-ceo' ||
        r == 'co_ceo' ||
        r == 'founder' ||
        r == 'fundador') {
      return StaffRole.owner;
    }
    if (isDev || r == 'dev' || r == 'developer') return StaffRole.dev;
    if (isAdmin || r == 'admin' || r == 'administrator' || r == 'co_admin') {
      return StaffRole.admin;
    }
    if (isMod || r == 'mod' || r == 'moderator') return StaffRole.mod;
    if (isBetaTester ||
        r == 'betatester' ||
        r == 'tester' ||
        r == 'beta' ||
        r == 'beta_tester') {
      return StaffRole.betatester;
    }
    return StaffRole.none;
  }

  bool get isStaff => staffRole != StaffRole.none;

  bool get canBypassMaintenance {
    if (isCeo || isDev || isAdmin || isMod) return true;
    final r = role?.toLowerCase().trim() ?? '';
    return const {
      'founder',
      'fundador',
      'owner',
      'ceo',
      'co-ceo',
      'co_ceo',
      'admin',
      'administrator',
      'co_admin',
      'developer',
      'dev',
      'mod',
      'moderator',
      'staff',
    }.contains(r);
  }

  static int _parseInt(dynamic value, [int defaultValue = 0]) {
    if (value == null) return defaultValue;
    if (value is num) return value.toInt();
    if (value is String) {
      final parsed = int.tryParse(value.trim());
      if (parsed != null) return parsed;
      final doubleParsed = double.tryParse(value.trim());
      if (doubleParsed != null) return doubleParsed.toInt();
    }
    return defaultValue;
  }

  static bool _parseBool(dynamic value, [bool defaultValue = false]) {
    if (value == null) return defaultValue;
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final s = value.trim().toLowerCase();
      if (s == 'true' || s == '1' || s == 't') return true;
      if (s == 'false' || s == '0' || s == 'f') return false;
    }
    return defaultValue;
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String && value.trim().isNotEmpty) {
      return DateTime.tryParse(value.trim());
    }
    return null;
  }

  static List<String> _parseStringList(dynamic value) {
    dynamic parsed = value;
    if (parsed is String && parsed.trim().isNotEmpty) {
      try {
        parsed = jsonDecode(parsed);
      } catch (_) {
        return const [];
      }
    }
    if (parsed is! List) return const [];
    return parsed
        .map((item) => item.toString().trim())
        .where((item) => item.isNotEmpty)
        .take(3)
        .toList(growable: false);
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final counts = json['counts'] as Map? ?? {};
    final r = (json['role'] ?? json['staff_role'])?.toString().trim().toLowerCase();
    final isCeoVal = _parseBool(json['is_ceo']) ||
        _parseBool(json['is_founder']) ||
        r == 'owner' ||
        r == 'ceo' ||
        r == 'co-ceo' ||
        r == 'co_ceo' ||
        r == 'founder' ||
        r == 'fundador';
    final isDevVal =
        _parseBool(json['is_dev']) || r == 'dev' || r == 'developer';
    final isAdminVal = _parseBool(json['is_admin']) ||
        r == 'admin' ||
        r == 'administrator' ||
        r == 'co_admin';
    final isModVal =
        _parseBool(json['is_mod']) || r == 'mod' || r == 'moderator';
    final isBetaVal = _parseBool(json['is_betatester']) ||
        r == 'betatester' ||
        r == 'tester' ||
        r == 'beta' ||
        r == 'beta_tester';

    return UserModel(
      id: json['id']?.toString() ?? '',
      fullName: json['full_name']?.toString() ?? 'Sin nombre',
      username: json['username']?.toString() ?? 'usuario',
      email: json['email']?.toString(),
      phone: json['phone']?.toString() ?? json['two_factor_phone']?.toString(),
      avatarUrl: UrlHelper.fixMediaUrl(json['avatar_url']?.toString() ?? ''),
      avatarRingColor: json['avatar_ring_color']?.toString(),
      bannerUrl:
          json['banner_url'] != null && json['banner_url'].toString().isNotEmpty
              ? UrlHelper.fixMediaUrl(json['banner_url'].toString())
              : null,
      bio: json['bio']?.toString(),
      website: json['website']?.toString(),
      isMod: isModVal,
      isAdmin: isAdminVal,
      isDev: isDevVal,
      isVerified: _parseBool(json['is_verified']),
      isCeo: isCeoVal,
      isBetaTester: isBetaVal,
      isSponsor: _parseBool(json['is_sponsor']),
      role: r,
      equippedBadgeId: json['equipped_badge_id']?.toString(),
      featuredBadgeIds: _parseStringList(json['featured_badge_ids']),
      activityStreak: _parseInt(json['activity_streak']),
      isFollowing: _parseBool(json['isFollowing'] ?? json['is_following']),
      isRequested: _parseBool(
          json['isRequested'] ?? json['followRequestPending'] ?? json['is_requested']),
      postsCount: _parseInt(counts['posts'] ?? json['postsCount']),
      followersCount: _parseInt(counts['followers'] ?? json['followersCount']),
      followingCount: _parseInt(counts['following'] ?? json['followingCount']),
      createdAt: _parseDate(json['created_at']),
      bannedUntil: _parseDate(json['banned_until']),
      notifLikes: _parseBool(json['notif_likes'], true),
      notifComments: _parseBool(json['notif_comments'], true),
      notifFollows: _parseBool(json['notif_follows'], true),
      notifDms: _parseBool(json['notif_dms'], true),
      notifMentions: _parseBool(json['notif_mentions'], true),
      notifUpdates: _parseBool(json['notif_updates'], true),
      accountPrivate: _parseBool(json['account_private']),
      dmPrivacy: json['dm_privacy']?.toString() ?? 'everyone',
      showOnline: _parseBool(json['show_online'], true),
      showBirthDate: _parseBool(json['show_birth_date']),
      allowTagging: _parseBool(json['allow_tagging'], true),
      language: json['language']?.toString() ?? 'es',
      contentFilter: json['content_filter']?.toString() ?? 'standard',
      isBlockedByMe: _parseBool(json['is_blocked_by_me']),
      hasBlockedMe: _parseBool(json['has_blocked_me']),
    );
  }

  UserModel copyWith({
    String? id,
    String? fullName,
    String? username,
    String? email,
    String? phone,
    String? avatarUrl,
    String? avatarRingColor,
    String? bannerUrl,
    String? bio,
    String? website,
    bool? isMod,
    bool? isAdmin,
    bool? isDev,
    bool? isVerified,
    bool? isCeo,
    bool? isBetaTester,
    bool? isSponsor,
    String? role,
    String? equippedBadgeId,
    bool clearEquippedBadge = false,
    List<String>? featuredBadgeIds,
    int? activityStreak,
    bool? isFollowing,
    bool? isRequested,
    int? postsCount,
    int? followersCount,
    int? followingCount,
    DateTime? createdAt,
    DateTime? bannedUntil,
    bool? notifLikes,
    bool? notifComments,
    bool? notifFollows,
    bool? notifDms,
    bool? notifMentions,
    bool? notifUpdates,
    bool? accountPrivate,
    String? dmPrivacy,
    bool? showOnline,
    bool? showBirthDate,
    bool? allowTagging,
    String? language,
    String? contentFilter,
    bool? isBlockedByMe,
    bool? hasBlockedMe,
  }) {
    return UserModel(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      username: username ?? this.username,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      avatarRingColor: avatarRingColor ?? this.avatarRingColor,
      bannerUrl: bannerUrl ?? this.bannerUrl,
      bio: bio ?? this.bio,
      website: website ?? this.website,
      isMod: isMod ?? this.isMod,
      isAdmin: isAdmin ?? this.isAdmin,
      isDev: isDev ?? this.isDev,
      isVerified: isVerified ?? this.isVerified,
      isCeo: isCeo ?? this.isCeo,
      isBetaTester: isBetaTester ?? this.isBetaTester,
      isSponsor: isSponsor ?? this.isSponsor,
      role: role ?? this.role,
      equippedBadgeId:
          clearEquippedBadge ? null : (equippedBadgeId ?? this.equippedBadgeId),
      featuredBadgeIds: featuredBadgeIds ?? this.featuredBadgeIds,
      activityStreak: activityStreak ?? this.activityStreak,
      isFollowing: isFollowing ?? this.isFollowing,
      isRequested: isRequested ?? this.isRequested,
      postsCount: postsCount ?? this.postsCount,
      followersCount: followersCount ?? this.followersCount,
      followingCount: followingCount ?? this.followingCount,
      createdAt: createdAt ?? this.createdAt,
      bannedUntil: bannedUntil ?? this.bannedUntil,
      notifLikes: notifLikes ?? this.notifLikes,
      notifComments: notifComments ?? this.notifComments,
      notifFollows: notifFollows ?? this.notifFollows,
      notifDms: notifDms ?? this.notifDms,
      notifMentions: notifMentions ?? this.notifMentions,
      notifUpdates: notifUpdates ?? this.notifUpdates,
      accountPrivate: accountPrivate ?? this.accountPrivate,
      dmPrivacy: dmPrivacy ?? this.dmPrivacy,
      showOnline: showOnline ?? this.showOnline,
      showBirthDate: showBirthDate ?? this.showBirthDate,
      allowTagging: allowTagging ?? this.allowTagging,
      language: language ?? this.language,
      contentFilter: contentFilter ?? this.contentFilter,
      isBlockedByMe: isBlockedByMe ?? this.isBlockedByMe,
      hasBlockedMe: hasBlockedMe ?? this.hasBlockedMe,
    );
  }
}

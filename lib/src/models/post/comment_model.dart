import 'dart:convert';

import '../../utils/url_helper.dart';

class CommentModel {
  final String id;
  final String userId;
  final String postId;
  final String? parentId;
  final String content;
  final String? stickerUrl;
  final String username;
  final String avatarUrl;
  final bool isVerified;
  final bool isMod;
  final bool isAdmin;
  final bool isDev;
  final bool isCeo;
  final bool isBetatester;
  final bool isSponsor;
  final String? equippedBadgeId;
  final DateTime createdAt;
  final int likeCount;
  final bool userHasLiked;
  final bool isAnonymous;
  final bool isOwnComment;
  final String? replyToUsername;
  final List<CommentModel>? replies;

  CommentModel({
    required this.id,
    required this.userId,
    required this.postId,
    this.parentId,
    required this.content,
    this.stickerUrl,
    required this.username,
    required this.avatarUrl,
    this.isVerified = false,
    this.isMod = false,
    this.isAdmin = false,
    this.isDev = false,
    this.isCeo = false,
    this.isBetatester = false,
    this.isSponsor = false,
    this.equippedBadgeId,
    required this.createdAt,
    this.likeCount = 0,
    this.userHasLiked = false,
    this.isAnonymous = false,
    this.isOwnComment = false,
    this.replyToUsername,
    this.replies,
  });

  static bool _parseBool(dynamic value, [bool fallback = false]) {
    if (value == null) return fallback;
    if (value is bool) return value;
    if (value is num) return value != 0;
    final normalized = value.toString().trim().toLowerCase();
    if (normalized == 'true' || normalized == '1' || normalized == 'yes') {
      return true;
    }
    if (normalized == 'false' || normalized == '0' || normalized == 'no') {
      return false;
    }
    return fallback;
  }

  factory CommentModel.fromJson(Map<String, dynamic> json) {
    final rawProfile = json['profiles'];
    Map<String, dynamic> prof = {};
    if (rawProfile is Map) {
      prof = Map<String, dynamic>.from(rawProfile);
    } else if (rawProfile is String && rawProfile.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawProfile);
        if (decoded is Map) prof = Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    final r = prof['role']?.toString() ?? json['role']?.toString();
    final isCeoVal = _parseBool(prof['is_ceo']) ||
        _parseBool(json['is_ceo']) ||
        r == 'owner' ||
        r == 'ceo';
    final isDevVal =
        _parseBool(prof['is_dev']) || _parseBool(json['is_dev']) || r == 'dev';
    final isAdminVal = _parseBool(prof['is_admin']) ||
        _parseBool(json['is_admin']) ||
        r == 'admin';
    final isModVal =
        _parseBool(prof['is_mod'], _parseBool(json['is_mod'], r == 'mod'));
    final isBetaVal = _parseBool(prof['is_betatester']) ||
        _parseBool(json['is_betatester']) ||
        r == 'betatester' ||
        r == 'tester';

    return CommentModel(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      postId: json['post_id']?.toString() ?? '',
      parentId: json['parent_id']?.toString(),
      content: json['content'] ?? '',
      stickerUrl: json['sticker_url'] != null
          ? UrlHelper.fixMediaUrl(json['sticker_url'].toString())
          : null,
      username: prof['username'] ?? 'usuario',
      avatarUrl: UrlHelper.fixMediaUrl(prof['avatar_url']?.toString() ?? ''),
      isVerified: _parseBool(prof['is_verified']),
      isMod: isModVal,
      isAdmin: isAdminVal,
      isDev: isDevVal,
      isCeo: isCeoVal,
      isBetatester: isBetaVal,
      isSponsor: _parseBool(prof['is_sponsor'] ?? json['is_sponsor']),
      equippedBadgeId: prof['equipped_badge_id']?.toString() ??
          json['equipped_badge_id']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
      likeCount: json['likeCount'] ?? json['like_count'] ?? 0,
      userHasLiked: json['userHasLiked'] ?? json['user_has_liked'] ?? false,
      isAnonymous: _parseBool(json['is_anonymous']),
      isOwnComment: _parseBool(json['is_own']),
      replyToUsername: json['reply_to_username']?.toString() ??
          json['replyToUsername']?.toString(),
      replies: json['replies'] != null
          ? (json['replies'] as List)
              .whereType<Map>()
              .map((r) => CommentModel.fromJson(Map<String, dynamic>.from(r)))
              .toList()
          : null,
    );
  }
}

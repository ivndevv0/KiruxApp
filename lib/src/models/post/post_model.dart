import 'dart:convert';
import '../../utils/url_helper.dart';
import 'poll_model.dart';

class RepostInfo {
  final String? originalPostId;
  final String? originalAuthor;
  final String originalContent;
  final String? commentary;
  final bool isPoll;
  final String? pollQuestion;

  const RepostInfo({
    this.originalPostId,
    this.originalAuthor,
    required this.originalContent,
    this.commentary,
    this.isPoll = false,
    this.pollQuestion,
  });
}

class PostModel {
  final String id;
  final String userId;
  final String username;
  final String avatarUrl;
  final String content;
  final String? imageUrl;
  final List<String> imageUrls;
  final String? videoUrl;
  final DateTime createdAt;
  final int likeCount;
  final int commentCount;
  final int viewCount;
  final bool userHasLiked;
  final bool isAnonymous;
  final bool isOwnPost;
  final bool isEdited;
  final bool isVerified;
  final bool isMod;
  final bool isAdmin;
  final bool isDev;
  final bool isCeo;
  final bool isBetaTester;
  final bool isSponsor;
  final bool isPinned;
  final bool isAnnouncement;
  final String? stickerUrl;
  final String? equippedBadgeId;
  final String? communityId;
  final String? communityName;
  final String? communitySlug;
  final PollModel? pollData;

  String get cleanContent => stripInlineMediaUrls(formatCleanContent(content));
  RepostInfo? get repostInfo => extractRepostInfo(content);
  bool get isRepost => repostInfo != null;

  static String formatCleanContent(String raw) {
    if (raw.isEmpty) return '';
    String res = stripBalancedTag(raw, '[POLL:');

    res = res
        .replaceAll(
            RegExp(r'\[REPOST:[a-zA-Z0-9_-]+\]', caseSensitive: false), '')
        .replaceAll(RegExp(r'\[Repost opinion\]:\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'\[STICKER:.*?\]', caseSensitive: false), '')
        .replaceAll(RegExp(r'\[VIDEO:.*?\]', caseSensitive: false), '')
        .replaceAll(RegExp(r'\[SENTIMIENTO:.*?\]'), '')
        .replaceAll(RegExp(r'\[UBICACION:.*?\]'), '')
        .replaceAll(RegExp(r'\[MUSICA:.*?\]'), '')
        .replaceAll(RegExp(r'\[MUSIC:.*?\]', caseSensitive: false), '')
        .replaceAll(RegExp(r'\[CARD_BG:.*?\]'), '')
        .replaceAll(RegExp(r'\[IMAGES:.*?\]'), '')
        .replaceAll(RegExp(r'\[PINNED\]'), '')
        .replaceAll(RegExp(r'\[GRADIENT:[a-zA-Z0-9_-]+\]'), '')
        .replaceAll(RegExp(r'\[IS_POLL\]', caseSensitive: false), '')
        .replaceAll(
            RegExp(r'^RT\s+@[a-zA-Z0-9_.-]+:\s*',
                caseSensitive: false, multiLine: true),
            '')
        .replaceAll('[ANONYMOUS]', '')
        .replaceAll('[UPDATE]', '');

    res = res.replaceAll(RegExp(r',?\s*"total_votes"\s*:\s*\d+\s*\}?\]?'), '');

    return res.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  }

  static String stripInlineMediaUrls(String text) {
    return text
        .replaceAllMapped(RegExp(r'https?://[^\s<>]+'), (match) {
          var candidate = match.group(0)!;
          while (candidate.isNotEmpty &&
              '.,!?;:)]}'.contains(candidate[candidate.length - 1])) {
            candidate = candidate.substring(0, candidate.length - 1);
          }
          return UrlHelper.isMediaUrl(candidate) ? '' : match.group(0)!;
        })
        .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
        .replaceAll(RegExp(r'\n[ \t]*\n{2,}'), '\n\n')
        .trim();
  }

  static RepostInfo? extractRepostInfo(String raw) {
    if (raw.isEmpty) return null;
    final hasRepostTag = raw.contains('[REPOST:') ||
        raw.contains('[Repost opinion]:') ||
        raw.startsWith('RT @');
    if (!hasRepostTag) return null;

    final bool hasPoll = raw.contains('[IS_POLL]') || raw.contains('[POLL:');
    String? pollQuestion;
    final pollTag = extractTagWithBrackets(raw, '[POLL:');
    if (pollTag != null && pollTag.isNotEmpty) {
      try {
        final decoded = jsonDecode(pollTag);
        if (decoded is Map && decoded['question'] != null) {
          final q = decoded['question'].toString().trim();
          if (q.isNotEmpty) pollQuestion = q;
        }
      } catch (_) {}
    }

    String? originalPostId;
    final repostMatch =
        RegExp(r'\[REPOST:([a-zA-Z0-9_-]+)\]', caseSensitive: false)
            .firstMatch(raw);
    if (repostMatch != null) {
      originalPostId = repostMatch.group(1);
    }

    String rest = stripBalancedTag(raw, '[POLL:')
        .replaceAll(
            RegExp(r'\[REPOST:[a-zA-Z0-9_-]+\]\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'\[IS_POLL\]\s*', caseSensitive: false), '')
        .trim();

    String? commentary;
    final opinionMatch =
        RegExp(r'\[Repost opinion\]:\s*([\s\S]*)', caseSensitive: false)
            .firstMatch(rest);
    if (opinionMatch != null) {
      commentary = opinionMatch.group(1)?.trim();
      rest = rest.substring(0, opinionMatch.start).trim();
    }

    String originalContent = rest;
    final rtMatch =
        RegExp(r'^RT\s*@([a-zA-Z0-9_\.-]+):\s*([\s\S]*)', caseSensitive: false)
            .firstMatch(rest);
    if (rtMatch != null) {
      originalContent = rtMatch.group(2)?.trim() ?? '';
    }

    originalContent = formatCleanContent(originalContent);
    if (hasPoll && originalContent.isEmpty && pollQuestion != null) {
      originalContent = pollQuestion;
    }

    return RepostInfo(
      originalPostId: originalPostId,
      originalAuthor: rtMatch?.group(1),
      originalContent: originalContent,
      commentary:
          commentary != null && commentary.isNotEmpty ? commentary : null,
      isPoll: hasPoll,
      pollQuestion: pollQuestion,
    );
  }

  static String stripBalancedTag(String content, String prefix) {
    int start = content.indexOf(prefix);
    while (start != -1) {
      final bodyStart = start + prefix.length;
      if (bodyStart >= content.length) {
        content = content.substring(0, start);
        break;
      }
      int depth = 0;
      int i = bodyStart;
      int endTag = -1;
      while (i < content.length) {
        final ch = content[i];
        if (ch == '{' || ch == '[') {
          depth++;
        } else if (ch == '}' || ch == ']') {
          if (depth > 0) {
            depth--;
          } else {
            endTag = i;
            break;
          }
        }
        i++;
      }
      if (endTag != -1) {
        content = content.substring(0, start) + content.substring(endTag + 1);
        start = content.indexOf(prefix);
      } else {
        content = content.substring(0, start);
        break;
      }
    }
    return content;
  }

  static String? extractTagWithBrackets(String content, String prefix) {
    final start = content.indexOf(prefix);
    if (start == -1) return null;
    final bodyStart = start + prefix.length;
    if (bodyStart >= content.length) return null;
    int depth = 0;
    int i = bodyStart;
    while (i < content.length) {
      final ch = content[i];
      if (ch == '{' || ch == '[') {
        depth++;
      } else if (ch == '}' || ch == ']') {
        if (depth > 0) {
          depth--;
        } else {
          return content.substring(start, i + 1);
        }
      }
      i++;
    }
    return null;
  }

  static String preserveMetadataTags(String originalContent, String newText) {
    String res = newText.trim();
    final poll = extractTagWithBrackets(originalContent, '[POLL:');
    if (poll != null) {
      res = '$res\n$poll';
    }
    final video = RegExp(r'\[VIDEO:.*?\]', caseSensitive: false)
        .firstMatch(originalContent)
        ?.group(0);
    if (video != null) res = '$res\n$video';

    final sticker = RegExp(r'\[STICKER:.*?\]', caseSensitive: false)
        .firstMatch(originalContent)
        ?.group(0);
    if (sticker != null) res = '$res\n$sticker';

    for (final tag in [
      'CARD_BG',
      'GRADIENT',
      'SENTIMIENTO',
      'UBICACION',
      'MUSICA',
      'MUSIC',
      'IMAGES'
    ]) {
      final m = RegExp('\\[$tag:.*?\\]', caseSensitive: false)
          .firstMatch(originalContent)
          ?.group(0);
      if (m != null) res = '$res\n$m';
    }
    if (originalContent.contains('[PINNED]')) res = '$res\n[PINNED]';

    return res.trim();
  }

  PostModel({
    required this.id,
    required this.userId,
    required this.username,
    required this.avatarUrl,
    required this.content,
    this.imageUrl,
    this.imageUrls = const [],
    this.videoUrl,
    this.stickerUrl,
    required this.createdAt,
    required this.likeCount,
    required this.commentCount,
    this.viewCount = 0,
    required this.userHasLiked,
    required this.isAnonymous,
    required this.isOwnPost,
    this.isEdited = false,
    this.isVerified = false,
    this.isMod = false,
    this.isAdmin = false,
    this.isDev = false,
    this.isCeo = false,
    this.isBetaTester = false,
    this.isSponsor = false,
    this.isPinned = false,
    this.isAnnouncement = false,
    this.equippedBadgeId,
    this.communityId,
    this.communityName,
    this.communitySlug,
    this.pollData,
  });

  factory PostModel.fromJson(Map<String, dynamic> json) {
    final prof = json['profiles'] as Map<String, dynamic>? ?? {};
    final r = prof['role']?.toString() ?? json['role']?.toString();
    final isCeoVal = prof['is_ceo'] == true ||
        json['is_ceo'] == true ||
        r == 'owner' ||
        r == 'ceo';
    final isDevVal =
        prof['is_dev'] == true || json['is_dev'] == true || r == 'dev';
    final isAdminVal =
        prof['is_admin'] == true || json['is_admin'] == true || r == 'admin';
    final isModVal =
        prof['is_mod'] == true || json['is_mod'] == true || r == 'mod';
    final isBetaVal = prof['is_betatester'] == true ||
        json['is_betatester'] == true ||
        r == 'betatester' ||
        r == 'tester';

    int parseInt(dynamic val) {
      if (val is int) return val;
      if (val is num) return val.toInt();
      if (val is String) return int.tryParse(val) ?? 0;
      return 0;
    }

    bool parseBool(dynamic val) {
      if (val is bool) return val;
      if (val is String) {
        return val.toLowerCase() == 'true' || val == '1' || val == 't';
      }
      if (val is num) return val == 1;
      return false;
    }

    DateTime parseDate(dynamic val) {
      if (val == null) return DateTime.now();
      if (val is DateTime) return val;
      return DateTime.tryParse(val.toString()) ?? DateTime.now();
    }

    final contentStr = json['content']?.toString() ?? '';
    dynamic rawPollData = json['poll_data'] ?? json['pollData'];
    if (rawPollData is String && rawPollData.trim().isNotEmpty) {
      try {
        rawPollData = jsonDecode(rawPollData);
      } catch (_) {
        rawPollData = null;
      }
    }
    final parsedPollData = rawPollData is Map
        ? PollModel.fromJson(Map<String, dynamic>.from(rawPollData))
        : null;
    final inlineMediaUrls = RegExp(r'https?://[^\s<>]+')
        .allMatches(contentStr)
        .map((match) {
          var url = match.group(0)!;
          while (url.isNotEmpty && '.,!?;:)]}'.contains(url[url.length - 1])) {
            url = url.substring(0, url.length - 1);
          }
          return url;
        })
        .where(UrlHelper.isMediaUrl)
        .toList();

    final rawImgs = json['image_urls'] ?? json['imageUrls'];
    List<String> parsedImgs = [];
    if (rawImgs is List) {
      parsedImgs = rawImgs
          .map((e) => UrlHelper.fixMediaUrl(e.toString()))
          .where((u) => u.isNotEmpty)
          .toList();
    } else if (rawImgs is String && rawImgs.trim().isNotEmpty) {
      final trimmed = rawImgs.trim();
      if (trimmed.startsWith('[')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is List) {
            parsedImgs = decoded
                .map((e) => UrlHelper.fixMediaUrl(e.toString()))
                .where((u) => u.isNotEmpty)
                .toList();
          }
        } catch (_) {}
      } else if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
        final inner = trimmed.substring(1, trimmed.length - 1).trim();
        if (inner.isNotEmpty) {
          final parts = inner.split(',');
          parsedImgs = parts
              .map((p) => p.trim().replaceAll('"', '').replaceAll("'", ''))
              .where((u) => u.isNotEmpty)
              .map((u) => UrlHelper.fixMediaUrl(u))
              .where((u) => u.isNotEmpty)
              .toList();
        }
      }
    }

    if (parsedImgs.isEmpty) {
      final imgMatch = RegExp(r'\[IMAGES:(.*?)\]').firstMatch(contentStr);
      if (imgMatch != null) {
        final urls = imgMatch.group(1)?.split(',') ?? [];
        parsedImgs = urls
            .map((u) => UrlHelper.fixMediaUrl(u.trim()))
            .where((u) => u.isNotEmpty)
            .toList();
      }
    }

    if (parsedImgs.isEmpty) {
      parsedImgs = inlineMediaUrls
          .where((url) =>
              UrlHelper.isImageUrl(url) &&
              !url.toLowerCase().contains('/stickers/'))
          .toSet()
          .toList();
    }

    final singleImg = json['image_url'] != null &&
            json['image_url'].toString().trim().isNotEmpty
        ? UrlHelper.fixMediaUrl(json['image_url'].toString().trim())
        : null;

    if (parsedImgs.isEmpty &&
        singleImg != null &&
        !UrlHelper.isVideoUrl(singleImg)) {
      parsedImgs = [singleImg];
    }

    String? videoUrl;
    final videoMatch = RegExp(r'\[VIDEO:(.*?)\]').firstMatch(contentStr);
    if (videoMatch != null) {
      videoUrl = UrlHelper.fixMediaUrl(videoMatch.group(1)?.trim());
    } else if (json['video_url'] != null &&
        json['video_url'].toString().trim().isNotEmpty) {
      videoUrl = UrlHelper.fixMediaUrl(json['video_url'].toString().trim());
    } else if (json['videoUrl'] != null &&
        json['videoUrl'].toString().trim().isNotEmpty) {
      videoUrl = UrlHelper.fixMediaUrl(json['videoUrl'].toString().trim());
    } else if (singleImg != null && UrlHelper.isVideoUrl(singleImg)) {
      videoUrl = singleImg;
    }
    final inlineVideos = inlineMediaUrls.where(UrlHelper.isVideoUrl);
    videoUrl ??= inlineVideos.isEmpty ? null : inlineVideos.first;

    final isPinnedVal = parseBool(json['is_pinned'] ?? json['isPinned']) ||
        contentStr.contains('[PINNED]');
    final isAnonVal = parseBool(json['isAnonymous'] ?? json['is_anonymous']) ||
        contentStr.contains('[ANONYMOUS]');

    String? extractedSticker;
    final stickerField =
        json['sticker_url'] ?? json['stickerUrl'] ?? json['sticker'];
    if (stickerField != null && stickerField.toString().trim().isNotEmpty) {
      extractedSticker = UrlHelper.fixMediaUrl(stickerField.toString().trim());
    }
    final stickerMatch = RegExp(r'\[STICKER:(.*?)\]', caseSensitive: false)
        .firstMatch(contentStr);
    if (extractedSticker == null && stickerMatch != null) {
      extractedSticker = UrlHelper.fixMediaUrl(stickerMatch.group(1)?.trim());
    }
    final inlineStickers = inlineMediaUrls
        .where((url) => url.toLowerCase().contains('/stickers/'));
    extractedSticker ??= inlineStickers.isEmpty ? null : inlineStickers.first;

    return PostModel(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      username: prof['username']?.toString() ??
          json['username']?.toString() ??
          'usuario',
      avatarUrl: UrlHelper.fixMediaUrl(prof['avatar_url']?.toString() ??
          json['avatar_url']?.toString() ??
          ''),
      content: contentStr,
      imageUrl: singleImg ?? (parsedImgs.isNotEmpty ? parsedImgs.first : null),
      imageUrls: parsedImgs,
      videoUrl: videoUrl,
      stickerUrl: extractedSticker,
      createdAt: parseDate(json['created_at']),
      likeCount: parseInt(json['likeCount'] ?? json['like_count']),
      commentCount: parseInt(json['commentCount'] ?? json['comment_count']),
      viewCount: parseInt(
          json['viewCount'] ?? json['view_count'] ?? json['views_count']),
      userHasLiked: parseBool(json['userHasLiked'] ?? json['user_has_liked']),
      isAnonymous: isAnonVal,
      isOwnPost: parseBool(json['isOwnPost'] ?? json['is_own_post']),
      isEdited: parseBool(json['is_edited']),
      isVerified: parseBool(prof['is_verified'] ?? json['is_verified']),
      isMod: isModVal,
      isAdmin: isAdminVal,
      isDev: isDevVal,
      isCeo: isCeoVal,
      isBetaTester: isBetaVal,
      isSponsor: parseBool(prof['is_sponsor'] ?? json['is_sponsor']),
      isPinned: isPinnedVal,
      isAnnouncement:
          parseBool(json['is_announcement'] ?? json['isAnnouncement']),
      equippedBadgeId: prof['equipped_badge_id']?.toString() ??
          json['equipped_badge_id']?.toString(),
      communityId: json['community_id']?.toString(),
      communityName: json['community_name']?.toString() ??
          json['communityName']?.toString(),
      communitySlug: json['community_slug']?.toString() ??
          json['communitySlug']?.toString(),
      pollData: parsedPollData,
    );
  }

  PostModel copyWith({
    String? id,
    String? userId,
    String? username,
    String? avatarUrl,
    String? content,
    String? imageUrl,
    List<String>? imageUrls,
    String? videoUrl,
    String? stickerUrl,
    DateTime? createdAt,
    int? likeCount,
    int? commentCount,
    int? viewCount,
    bool? userHasLiked,
    bool? isAnonymous,
    bool? isOwnPost,
    bool? isEdited,
    bool? isVerified,
    bool? isMod,
    bool? isAdmin,
    bool? isDev,
    bool? isCeo,
    bool? isBetaTester,
    bool? isSponsor,
    bool? isPinned,
    bool? isAnnouncement,
    String? equippedBadgeId,
    String? communityId,
    String? communityName,
    String? communitySlug,
    PollModel? pollData,
  }) {
    return PostModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      username: username ?? this.username,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      content: content ?? this.content,
      imageUrl: imageUrl ?? this.imageUrl,
      imageUrls: imageUrls ?? this.imageUrls,
      videoUrl: videoUrl ?? this.videoUrl,
      stickerUrl: stickerUrl ?? this.stickerUrl,
      createdAt: createdAt ?? this.createdAt,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      viewCount: viewCount ?? this.viewCount,
      userHasLiked: userHasLiked ?? this.userHasLiked,
      isAnonymous: isAnonymous ?? this.isAnonymous,
      isOwnPost: isOwnPost ?? this.isOwnPost,
      isEdited: isEdited ?? this.isEdited,
      isVerified: isVerified ?? this.isVerified,
      isMod: isMod ?? this.isMod,
      isAdmin: isAdmin ?? this.isAdmin,
      isDev: isDev ?? this.isDev,
      isCeo: isCeo ?? this.isCeo,
      isBetaTester: isBetaTester ?? this.isBetaTester,
      isSponsor: isSponsor ?? this.isSponsor,
      isPinned: isPinned ?? this.isPinned,
      isAnnouncement: isAnnouncement ?? this.isAnnouncement,
      equippedBadgeId: equippedBadgeId ?? this.equippedBadgeId,
      communityId: communityId ?? this.communityId,
      communityName: communityName ?? this.communityName,
      communitySlug: communitySlug ?? this.communitySlug,
      pollData: pollData ?? this.pollData,
    );
  }
}

import '../../utils/url_helper.dart';

class ConversationModel {
  final String id;
  final String otherUserId;
  final String otherUsername;
  final String otherAvatarUrl;
  final String lastMessage;
  final String status;
  final DateTime updatedAt;
  final bool hasUnread;
  final int unreadCount;
  final bool isOnline;
  final bool isGroup;
  final String? groupName;
  final String? groupAvatar;
  final String? groupDescription;
  final String? adminId;
  final String? pinnedMessageId;
  final List<String> memberIds;
  final int memberCount;
  final bool otherIsBetatester;
  final int streakCount;
  final DateTime? lastMessageAt;
  final bool isPinned;
  final bool isArchived;
  final bool isMuted;

  ConversationModel({
    required this.id,
    required this.otherUserId,
    required this.otherUsername,
    required this.otherAvatarUrl,
    required this.lastMessage,
    required this.status,
    required this.updatedAt,
    this.hasUnread = false,
    this.unreadCount = 0,
    this.isOnline = false,
    this.isGroup = false,
    this.groupName,
    this.groupAvatar,
    this.groupDescription,
    this.adminId,
    this.pinnedMessageId,
    this.memberIds = const [],
    this.memberCount = 1,
    this.otherIsBetatester = false,
    this.streakCount = 0,
    this.lastMessageAt,
    this.isPinned = false,
    this.isArchived = false,
    this.isMuted = false,
  });

  ConversationModel copyWith({
    String? id,
    String? otherUserId,
    String? otherUsername,
    String? otherAvatarUrl,
    String? lastMessage,
    String? status,
    DateTime? updatedAt,
    bool? hasUnread,
    int? unreadCount,
    bool? isOnline,
    bool? isGroup,
    String? groupName,
    String? groupAvatar,
    String? groupDescription,
    String? adminId,
    String? pinnedMessageId,
    List<String>? memberIds,
    int? memberCount,
    bool? otherIsBetatester,
    DateTime? lastMessageAt,
    bool? isPinned,
    bool? isArchived,
    bool? isMuted,
  }) {
    return ConversationModel(
      id: id ?? this.id,
      otherUserId: otherUserId ?? this.otherUserId,
      otherUsername: otherUsername ?? this.otherUsername,
      otherAvatarUrl: otherAvatarUrl ?? this.otherAvatarUrl,
      lastMessage: lastMessage ?? this.lastMessage,
      status: status ?? this.status,
      updatedAt: updatedAt ?? this.updatedAt,
      hasUnread: hasUnread ?? this.hasUnread,
      unreadCount: unreadCount ?? this.unreadCount,
      isOnline: isOnline ?? this.isOnline,
      isGroup: isGroup ?? this.isGroup,
      groupName: groupName ?? this.groupName,
      groupAvatar: groupAvatar ?? this.groupAvatar,
      groupDescription: groupDescription ?? this.groupDescription,
      adminId: adminId ?? this.adminId,
      pinnedMessageId: pinnedMessageId ?? this.pinnedMessageId,
      memberIds: memberIds ?? this.memberIds,
      memberCount: memberCount ?? this.memberCount,
      otherIsBetatester: otherIsBetatester ?? this.otherIsBetatester,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      isPinned: isPinned ?? this.isPinned,
      isArchived: isArchived ?? this.isArchived,
      isMuted: isMuted ?? this.isMuted,
    );
  }

  factory ConversationModel.fromJson(
      Map<String, dynamic> json, String currentUserId) {
    final other = json['otherProfile'] as Map? ?? {};
    final rawIsGroup = json['is_group'];
    final groupName = json['group_name']?.toString();
    final isGroup = rawIsGroup == true ||
        rawIsGroup == 'true' ||
        rawIsGroup == 't' ||
        rawIsGroup == 1 ||
        (groupName != null && groupName.trim().isNotEmpty);
    final groupAvatar = json['group_avatar']?.toString();
    final groupDescription = json['group_description']?.toString();
    final adminId = json['admin_id']?.toString() ??
        (isGroup ? json['user1_id']?.toString() : null);
    final pinnedMessageId = json['pinned_message_id']?.toString();
    final memberIdsList =
        (json['member_ids'] as List?)?.map((e) => e.toString()).toList() ?? [];

    final curUidLower = currentUserId.trim().toLowerCase();
    final otherProfId = other['id']?.toString();
    final u1 = json['user1_id']?.toString() ?? '';
    final u2 = json['user2_id']?.toString() ?? '';
    final otherUserId = (otherProfId != null &&
            otherProfId.isNotEmpty &&
            otherProfId.toLowerCase() != curUidLower)
        ? otherProfId
        : ((u1.toLowerCase() == curUidLower)
            ? u2
            : ((u2.toLowerCase() == curUidLower)
                ? u1
                : (json['receiver_id']?.toString() ??
                    (u1.isNotEmpty ? u1 : u2))));
    final lastMsg = json['lastMessage'] as Map? ?? {};

    DateTime parseDate(dynamic val) {
      if (val == null) return DateTime.now();
      if (val is DateTime) return val.toLocal();
      final dt = DateTime.tryParse(val.toString());
      return dt != null ? dt.toLocal() : DateTime.now();
    }

    bool parseBool(dynamic value) =>
        value == true ||
        value == 1 ||
        value == '1' ||
        value == 'true' ||
        value == 't';

    final unreadCount = json['unreadCount'] is num
        ? (json['unreadCount'] as num).toInt()
        : int.tryParse(json['unreadCount']?.toString() ?? '') ?? 0;
    final lastMessageAt =
        lastMsg['created_at'] == null ? null : parseDate(lastMsg['created_at']);

    final convId = json['id']?.toString() ?? '';
    String finalUsername =
        other['username']?.toString() ?? other['full_name']?.toString() ?? '';
    if (isGroup) {
      if (groupName != null && groupName.trim().isNotEmpty) {
        finalUsername = groupName.trim();
      } else if (finalUsername.isEmpty) {
        finalUsername = 'Grupo';
      }
    } else if (finalUsername.isEmpty) {
      finalUsername = otherUserId.isNotEmpty ? 'Usuario' : 'Chat';
    }

    String finalAvatar = other['avatar_url']?.toString() ?? '';
    if (isGroup && groupAvatar != null && groupAvatar.trim().isNotEmpty) {
      finalAvatar = groupAvatar.trim();
    }

    final otherRole = other['role']?.toString();
    final otherIsBeta = other['is_betatester'] == true ||
        otherRole == 'betatester' ||
        otherRole == 'tester';

    final resolvedOtherId = isGroup
        ? convId
        : (otherUserId.isNotEmpty
            ? otherUserId
            : (other['id']?.toString() ?? ''));

    return ConversationModel(
      id: convId,
      otherUserId: resolvedOtherId,
      otherUsername: finalUsername,
      otherAvatarUrl: UrlHelper.fixMediaUrl(finalAvatar),
      lastMessage: lastMsg['content']?.toString() ?? '',
      status: json['status']?.toString() ?? 'active',
      updatedAt: parseDate(json['updated_at']),
      hasUnread: unreadCount > 0,
      unreadCount: unreadCount,
      isOnline: isGroup ? false : other['is_online'] == true,
      isGroup: isGroup,
      groupName: groupName,
      groupAvatar: groupAvatar != null && groupAvatar.isNotEmpty
          ? UrlHelper.fixMediaUrl(groupAvatar)
          : null,
      groupDescription: groupDescription,
      adminId: adminId,
      pinnedMessageId: pinnedMessageId,
      memberIds: memberIdsList,
      memberCount:
          memberIdsList.isNotEmpty ? memberIdsList.length : (isGroup ? 2 : 1),
      otherIsBetatester: otherIsBeta,
      streakCount: int.tryParse(json['streak_count']?.toString() ?? '') ?? 0,
      lastMessageAt: lastMessageAt,
      isPinned: parseBool(json['is_pinned']),
      isArchived: parseBool(json['is_archived']),
      isMuted: parseBool(json['is_muted']),
    );
  }
}

class MessageModel {
  final String id;
  final String conversationId;
  final String senderId;
  final String content;
  final bool isRead;
  final DateTime createdAt;
  final bool isSticker;
  final String? stickerUrl;
  final String? stickerType;
  final String? senderUsername;
  final String? senderAvatar;
  final bool isVoice;
  final String? voiceUrl;
  final int voiceDuration;
  final String? mediaUrl;
  final String? mediaType;
  final String? replyToId;
  final String? replyContent;
  final String? replySenderUsername;
  final bool isEdited;
  final Map<String, List<String>> reactions;
  final bool senderIsBetatester;
  final bool senderIsSponsor;

  MessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.content,
    required this.isRead,
    required this.createdAt,
    this.isSticker = false,
    this.stickerUrl,
    this.stickerType,
    this.senderUsername,
    this.senderAvatar,
    this.isVoice = false,
    this.voiceUrl,
    this.voiceDuration = 0,
    this.mediaUrl,
    this.mediaType,
    this.replyToId,
    this.replyContent,
    this.replySenderUsername,
    this.isEdited = false,
    this.reactions = const {},
    this.senderIsBetatester = false,
    this.senderIsSponsor = false,
  });

  MessageModel copyWith({
    String? id,
    String? conversationId,
    String? senderId,
    String? content,
    bool? isRead,
    DateTime? createdAt,
    bool? isSticker,
    String? stickerUrl,
    String? stickerType,
    String? senderUsername,
    String? senderAvatar,
    bool? isVoice,
    String? voiceUrl,
    int? voiceDuration,
    String? mediaUrl,
    String? mediaType,
    String? replyToId,
    String? replyContent,
    String? replySenderUsername,
    bool? isEdited,
    Map<String, List<String>>? reactions,
    bool? senderIsBetatester,
    bool? senderIsSponsor,
  }) {
    return MessageModel(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      senderId: senderId ?? this.senderId,
      content: content ?? this.content,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
      isSticker: isSticker ?? this.isSticker,
      stickerUrl: stickerUrl ?? this.stickerUrl,
      stickerType: stickerType ?? this.stickerType,
      senderUsername: senderUsername ?? this.senderUsername,
      senderAvatar: senderAvatar ?? this.senderAvatar,
      isVoice: isVoice ?? this.isVoice,
      voiceUrl: voiceUrl ?? this.voiceUrl,
      voiceDuration: voiceDuration ?? this.voiceDuration,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      mediaType: mediaType ?? this.mediaType,
      replyToId: replyToId ?? this.replyToId,
      replyContent: replyContent ?? this.replyContent,
      replySenderUsername: replySenderUsername ?? this.replySenderUsername,
      isEdited: isEdited ?? this.isEdited,
      reactions: reactions ?? this.reactions,
      senderIsBetatester: senderIsBetatester ?? this.senderIsBetatester,
      senderIsSponsor: senderIsSponsor ?? this.senderIsSponsor,
    );
  }

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    final rawContent = json['content']?.toString() ?? '';
    String parsedContent = rawContent;
    String? stickerUrl = json['sticker_url']?.toString();
    bool isSticker = json['is_sticker'] == true ||
        (stickerUrl != null && stickerUrl.isNotEmpty);

    if (rawContent.startsWith('[STICKER:') && rawContent.endsWith(']')) {
      isSticker = true;
      stickerUrl = rawContent.substring(9, rawContent.length - 1);
      parsedContent = '';
    }

    String? mediaUrl = json['media_url']?.toString();
    String? mediaType = json['media_type']?.toString();
    int mediaDuration = (json['media_duration'] is num)
        ? (json['media_duration'] as num).toInt()
        : int.tryParse(json['media_duration']?.toString() ?? '0') ?? 0;
    bool isVoice = mediaType == 'voice' ||
        (mediaUrl != null &&
            (mediaUrl.endsWith('.m4a') ||
                mediaUrl.endsWith('.mp3') ||
                mediaUrl.endsWith('.wav') ||
                mediaUrl.endsWith('.ogg')));
    String? voiceUrl = isVoice ? mediaUrl : null;

    if (rawContent.startsWith('[VOICE:') && rawContent.endsWith(']')) {
      isVoice = true;
      voiceUrl = rawContent.substring(7, rawContent.length - 1);
      parsedContent = '';
    }

    DateTime parseDate(dynamic val) {
      if (val == null) return DateTime.now();
      if (val is DateTime) return val.toLocal();
      final dt = DateTime.tryParse(val.toString());
      return dt != null ? dt.toLocal() : DateTime.now();
    }

    final profiles = json['profiles'] as Map? ?? {};
    final senderUsername = profiles['username']?.toString();
    final senderAvatar = profiles['avatar_url']?.toString();
    final profRole = profiles['role']?.toString();
    final senderIsBeta = profiles['is_betatester'] == true ||
        json['is_betatester'] == true ||
        profRole == 'betatester' ||
        profRole == 'tester';
    final senderIsSponsor = profiles['is_sponsor'] == true ||
        profiles['is_sponsor'] == 1 ||
        profiles['is_sponsor']?.toString().toLowerCase() == 'true';

    final Map<String, List<String>> parsedReactions = {};
    if (json['reactions'] is Map) {
      final rMap = json['reactions'] as Map;
      rMap.forEach((emojiKey, usersVal) {
        if (usersVal is List) {
          parsedReactions[emojiKey.toString()] =
              usersVal.map((e) => e.toString()).toList();
        }
      });
    }

    return MessageModel(
      id: json['id']?.toString() ?? '',
      conversationId: json['conversation_id']?.toString() ?? '',
      senderId: json['sender_id']?.toString() ?? '',
      content: parsedContent,
      isRead: json['is_read'] == true,
      createdAt: parseDate(json['created_at']),
      isSticker: isSticker,
      stickerUrl: stickerUrl != null && stickerUrl.isNotEmpty
          ? UrlHelper.fixMediaUrl(stickerUrl)
          : null,
      stickerType: json['sticker_type']?.toString(),
      senderUsername: senderUsername,
      senderAvatar: senderAvatar != null && senderAvatar.isNotEmpty
          ? UrlHelper.fixMediaUrl(senderAvatar)
          : null,
      isVoice: isVoice,
      voiceUrl: voiceUrl != null && voiceUrl.isNotEmpty
          ? UrlHelper.fixMediaUrl(voiceUrl)
          : null,
      voiceDuration: mediaDuration,
      mediaUrl: mediaUrl != null && mediaUrl.isNotEmpty
          ? UrlHelper.fixMediaUrl(mediaUrl)
          : null,
      mediaType: mediaType,
      replyToId:
          json['reply_to_id']?.toString() ?? json['replyToId']?.toString(),
      replyContent: json['reply_content']?.toString() ??
          json['replyContent']?.toString() ??
          json['replyToText']?.toString(),
      replySenderUsername: json['reply_sender_username']?.toString() ??
          json['replySenderUsername']?.toString(),
      isEdited: json['is_edited'] == true,
      reactions: parsedReactions,
      senderIsBetatester: senderIsBeta,
      senderIsSponsor: senderIsSponsor,
    );
  }
}

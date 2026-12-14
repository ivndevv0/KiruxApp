import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../models/chat/conversation_model.dart';
import '../auth/auth_service.dart';
import '../auth/secure_storage_service.dart';
import 'api_client.dart';

class ChatApi {
  static const String _prefDmsCachePrefix = 'kirux_cached_dms_';
  static const String _prefMessagesCachePrefix = 'kirux_cached_msgs_';

  static Future<String> _messagesCacheKey(String conversationId) async {
    final userId = await ApiClient.currentUserId;
    return '$_prefMessagesCachePrefix${userId ?? 'guest'}_$conversationId';
  }

  static Future<void> saveDmsToCache(String userId, List rawList) async {
    try {
      await SecureStorageService.writeProtectedValue(
          '$_prefDmsCachePrefix$userId', jsonEncode(rawList));
    } catch (_) {}
  }

  static Future<List<ConversationModel>> getCachedConversations(
      String userId) async {
    try {
      final cached = await SecureStorageService.readProtectedValue(
          '$_prefDmsCachePrefix$userId');
      if (cached != null) {
        final decoded = jsonDecode(cached) as List;
        return decoded.map((j) {
          final m = Map<String, dynamic>.from(j as Map);
          if (m['otherProfile'] is Map) {
            final prof = Map<String, dynamic>.from(m['otherProfile'] as Map);
            prof['avatar_url'] =
                ApiClient.fixMediaUrl(prof['avatar_url'] as String?);
            m['otherProfile'] = prof;
          }
          return ConversationModel.fromJson(m, userId);
        }).toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<void> saveMessagesToCache(
      String conversationId, List rawList) async {
    try {
      final key = await _messagesCacheKey(conversationId);
      await SecureStorageService.writeProtectedValue(key, jsonEncode(rawList));
    } catch (_) {}
  }

  static Future<List<MessageModel>> getCachedMessages(
      String conversationId) async {
    try {
      final cached = await SecureStorageService.readProtectedValue(
          await _messagesCacheKey(conversationId));
      if (cached != null) {
        final decoded = jsonDecode(cached) as List;
        return decoded
            .map((j) =>
                MessageModel.fromJson(Map<String, dynamic>.from(j as Map)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<List<ConversationModel>> getConversations(String userId) async {
    return ApiClient.retry(() => _getConversationsImpl(userId));
  }

  static Future<String> getGroupInvitePrivacy() async {
    final response = await ApiClient.authenticatedRequest(
      (headers) => http
          .get(
            Uri.parse('${ApiClient.baseUrl}/api/dms/preferences'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 10)),
      json: false,
    );
    ApiClient.checkUnauthorized(response);
    if (response.statusCode != 200) return 'everyone';
    final data = _tryDecodeMap(response.body);
    return data?['group_invite_privacy']?.toString() ?? 'everyone';
  }

  static Future<void> setGroupInvitePrivacy(String privacy) async {
    final response = await ApiClient.authenticatedRequest(
      (headers) => http
          .patch(
            Uri.parse('${ApiClient.baseUrl}/api/dms/preferences'),
            headers: headers,
            body: jsonEncode({'groupInvitePrivacy': privacy}),
          )
          .timeout(const Duration(seconds: 10)),
    );
    ApiClient.checkUnauthorized(response);
    if (response.statusCode != 200) {
      final error = _tryDecodeMap(response.body);
      throw Exception(
          error?['error'] ?? 'No se pudo guardar la privacidad de grupos');
    }
  }

  static Future<void> updateConversationPreferences(
    String conversationId, {
    bool? isPinned,
    bool? isArchived,
    bool? isMuted,
  }) async {
    final response = await ApiClient.authenticatedRequest(
      (headers) => http
          .put(
            Uri.parse(
                '${ApiClient.baseUrl}/api/dms/conversations/$conversationId/preferences'),
            headers: headers,
            body: jsonEncode({
              if (isPinned != null) 'isPinned': isPinned,
              if (isArchived != null) 'isArchived': isArchived,
              if (isMuted != null) 'isMuted': isMuted,
            }),
          )
          .timeout(const Duration(seconds: 10)),
    );
    ApiClient.checkUnauthorized(response);
    if (response.statusCode != 200) {
      final error = _tryDecodeMap(response.body);
      throw Exception(
          error?['error'] ?? 'No se pudo guardar la configuración del chat');
    }
  }

  static Future<List<ConversationModel>> _getConversationsImpl(
      String userId) async {
    try {
      final headers = await ApiClient.authHeaders(json: false);
      if (userId.isNotEmpty) {
        headers['x-user-id'] = userId;
      }
      final uri =
          Uri.parse('${ApiClient.baseUrl}/api/dms/conversations').replace(
        queryParameters: userId.isNotEmpty ? {'userId': userId} : null,
      );
      final resp = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
      ApiClient.checkUnauthorized(resp);
      if (resp.statusCode != 200) {
        if (kDebugMode) {
          debugPrint('getConversations HTTP ${resp.statusCode}');
        }
        final cached = await getCachedConversations(userId);
        if (cached.isNotEmpty) return cached;
        return [];
      }
      final decoded = jsonDecode(resp.body);
      List rawList = [];
      if (decoded is List) {
        rawList = decoded;
      } else if (decoded is Map) {
        final candidate = decoded['conversations'] ?? decoded['data'];
        if (candidate is List) rawList = candidate;
      }
      final items = <ConversationModel>[];
      for (final j in rawList) {
        if (j is! Map) continue;
        try {
          final m = Map<String, dynamic>.from(j);
          if (m['otherProfile'] is Map) {
            final prof = Map<String, dynamic>.from(m['otherProfile'] as Map);
            prof['avatar_url'] =
                ApiClient.fixMediaUrl(prof['avatar_url'] as String?);
            m['otherProfile'] = prof;
          }
          items.add(ConversationModel.fromJson(m, userId));
        } catch (e) {
          debugPrint('Error parsing conversation item: $e');
        }
      }
      // Empty is an authoritative server response too: clear deleted DMs from
      // the cache so a later offline fallback cannot resurrect them.
      unawaited(saveDmsToCache(userId, rawList));
      return items;
    } catch (e) {
      debugPrint('getConversations error: $e');
      final cached = await getCachedConversations(userId);
      if (cached.isNotEmpty) return cached;
      return [];
    }
  }

  static Future<ConversationModel?> getOrCreateConversation({
    required String user1Id,
    required String user2Id,
  }) async {
    try {
      final headers = await ApiClient.authHeaders();
      final resp = await http
          .post(
            Uri.parse('${ApiClient.baseUrl}/api/dms/conversations'),
            headers: headers,
            body: jsonEncode({'otherUserId': user2Id}),
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200 && resp.statusCode != 201) return null;
      final m = Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
      if (m['otherProfile'] is Map) {
        final prof = Map<String, dynamic>.from(m['otherProfile'] as Map);
        prof['avatar_url'] =
            ApiClient.fixMediaUrl(prof['avatar_url'] as String?);
        m['otherProfile'] = prof;
      }
      return ConversationModel.fromJson(m, user1Id);
    } catch (e) {
      debugPrint('getOrCreateConversation error: $e');
      rethrow;
    }
  }

  static Future<ConversationModel> startConversation(
      String targetUserId, String currentUserId) async {
    final conv = await getOrCreateConversation(
        user1Id: currentUserId, user2Id: targetUserId);
    if (conv == null) throw Exception('No se pudo iniciar la conversación');
    return conv;
  }

  static Future<ConversationModel?> createGroupConversation({
    required String name,
    required List<String> memberIds,
    String? avatarUrl,
  }) async {
    try {
      final headers = await ApiClient.authHeaders();
      final myId = await AuthService.getCurrentUserId() ?? '';
      final resp = await http
          .post(
            Uri.parse('${ApiClient.baseUrl}/api/dms/groups'),
            headers: headers,
            body: jsonEncode({
              'name': name,
              'memberIds': memberIds,
              'avatarUrl': avatarUrl,
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200 && resp.statusCode != 201) {
        debugPrint(
            'createGroupConversation HTTP ${resp.statusCode}: ${resp.body}');
        return null;
      }
      final m = Map<String, dynamic>.from(jsonDecode(resp.body) as Map);
      return ConversationModel.fromJson(m, myId);
    } catch (e) {
      debugPrint('createGroupConversation error: $e');
      rethrow;
    }
  }

  static Future<void> reportConversation({
    required String conversationId,
    required String reportedUserId,
    required String reason,
    String? details,
  }) async {
    final headers = await ApiClient.authHeaders();
    final response = await http
        .post(
          Uri.parse('${ApiClient.baseUrl}/api/reports'),
          headers: headers,
          body: jsonEncode({
            'conversationId': conversationId,
            'reportedUserId': reportedUserId,
            'reason': reason,
            'description': details ?? reason,
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('No se pudo enviar el reporte (${response.statusCode})');
    }
  }

  static Future<List<MessageModel>> getMessages(String conversationId) async {
    return ApiClient.retry(() => _getMessagesImpl(conversationId));
  }

  static Future<List<MessageModel>> _getMessagesImpl(
      String conversationId) async {
    final owner = await ApiClient.currentUserId;
    if (owner == null || owner.isEmpty) {
      throw StateError('Debes iniciar sesión para cargar los mensajes.');
    }
    try {
      Future<http.Response> send(Uri uri, Map<String, String> headers) => http
          .get(
            uri,
            headers: headers,
          )
          .timeout(const Duration(seconds: 10));
      var resp = await ApiClient.authenticatedRequest(
        (headers) => send(
          Uri.parse('${ApiClient.baseUrl}/api/dms/messages/$conversationId'),
          headers,
        ),
        json: false,
      );
      ApiClient.checkUnauthorized(resp);
      if (resp.statusCode != 200) {
        resp = await ApiClient.authenticatedRequest(
          (headers) => send(
            Uri.parse('${ApiClient.baseUrl}/api/dms/poll/$conversationId'),
            headers,
          ),
          json: false,
        );
        ApiClient.checkUnauthorized(resp);
      }
      if (resp.statusCode != 200) {
        throw Exception(
            'No se pudieron cargar los mensajes (${resp.statusCode})');
      }
      if (owner != await ApiClient.currentUserId) {
        throw StateError(
            'La cuenta ha cambiado mientras cargaban los mensajes.');
      }
      final decoded = jsonDecode(resp.body);
      List rawList = [];
      if (decoded is List) {
        rawList = decoded;
      } else if (decoded is Map) {
        final candidate = decoded['messages'] ?? decoded['data'];
        if (candidate is List) rawList = candidate;
      }
      unawaited(saveMessagesToCache(conversationId, rawList));
      final items = <MessageModel>[];
      for (final j in rawList) {
        if (j is! Map) continue;
        try {
          items.add(MessageModel.fromJson(Map<String, dynamic>.from(j)));
        } catch (e) {
          debugPrint('Error parsing message: $e');
        }
      }
      return items;
    } catch (e) {
      debugPrint('getMessages error: $e');
      rethrow;
    }
  }

  static Future<List<MessageModel>> getReportedChatMessages(
      String conversationId,
      {int limit = 8}) async {
    return getMessages(conversationId);
  }

  static Future<Map<String, dynamic>> getConversationBundle(
      String conversationId,
      {String? before,
      String? beforeId}) async {
    final owner = await ApiClient.currentUserId;
    if (owner == null || owner.isEmpty) {
      throw StateError('Debes iniciar sesión para cargar la conversación.');
    }
    try {
      final uri =
          Uri.parse('${ApiClient.baseUrl}/api/dms/messages/$conversationId')
              .replace(queryParameters: {
        'limit': '100',
        if (before != null) 'before': before,
        if (beforeId != null) 'beforeId': beforeId,
      });
      var resp = await ApiClient.authenticatedRequest(
        (headers) => http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 10)),
        json: false,
      );
      ApiClient.checkUnauthorized(resp);
      if (resp.statusCode != 200) {
        resp = await ApiClient.authenticatedRequest(
          (headers) => http
              .get(
                Uri.parse('${ApiClient.baseUrl}/api/dms/poll/$conversationId'),
                headers: headers,
              )
              .timeout(const Duration(seconds: 10)),
          json: false,
        );
        ApiClient.checkUnauthorized(resp);
      }
      if (resp.statusCode != 200) {
        throw Exception('No se pudo actualizar el chat (${resp.statusCode})');
      }
      if (owner != await ApiClient.currentUserId) {
        throw StateError('La cuenta ha cambiado mientras cargaba el chat.');
      }
      final decoded = jsonDecode(resp.body);
      List rawList = [];
      MessageModel? pinned;
      if (decoded is Map) {
        final candidate = decoded['messages'] ?? decoded['data'];
        if (candidate is List) rawList = candidate;
        if (decoded['pinnedMessage'] is Map) {
          try {
            pinned = MessageModel.fromJson(
                Map<String, dynamic>.from(decoded['pinnedMessage'] as Map));
          } catch (_) {}
        }
      } else if (decoded is List) {
        rawList = decoded;
      }
      if (before == null) {
        unawaited(saveMessagesToCache(conversationId, rawList));
      }
      final msgs = <MessageModel>[];
      for (final j in rawList) {
        if (j is! Map) continue;
        try {
          msgs.add(MessageModel.fromJson(Map<String, dynamic>.from(j)));
        } catch (_) {}
      }
      return {
        'messages': msgs,
        'pinnedMessage': pinned,
        'authoritative': true,
        'hasMore': decoded is Map && decoded['hasMore'] == true
      };
    } on SocketException catch (e) {
      debugPrint('getConversationBundle network error: $e');
      return {
        'messages': before == null
            ? await getCachedMessages(conversationId)
            : <MessageModel>[],
        'pinnedMessage': null,
        'authoritative': false,
      };
    } on TimeoutException catch (e) {
      debugPrint('getConversationBundle timeout: $e');
      return {
        'messages': before == null
            ? await getCachedMessages(conversationId)
            : <MessageModel>[],
        'pinnedMessage': null,
        'authoritative': false,
      };
    } on http.ClientException catch (e) {
      debugPrint('getConversationBundle client error: $e');
      return {
        'messages': before == null
            ? await getCachedMessages(conversationId)
            : <MessageModel>[],
        'pinnedMessage': null,
        'authoritative': false,
      };
    } catch (e) {
      debugPrint('getConversationBundle error: $e');
      rethrow;
    }
  }

  static Future<void> sendMessage(
    String conversationId,
    String content, {
    String? stickerUrl,
    String? stickerType,
    String? mediaUrl,
    String? mediaType,
    int? mediaDuration,
    String? replyToId,
    String? replyToAuthor,
    String? replyToSnippet,
  }) async {
    final myId = await AuthService.getCurrentUserId();
    String cleanContent = content.trim();
    if (cleanContent.isEmpty) {
      if (stickerUrl != null && stickerUrl.isNotEmpty) {
        cleanContent = '[STICKER:$stickerUrl]';
      } else if (mediaType == 'voice' && mediaUrl != null) {
        cleanContent = '[VOICE:$mediaUrl]';
      } else {
        cleanContent = ' ';
      }
    }
    final uri = Uri.parse('${ApiClient.baseUrl}/api/dms/send');
    final body = jsonEncode({
      'conversationId': conversationId,
      'content': cleanContent,
      if (myId != null && myId.isNotEmpty) 'senderId': myId,
      if (stickerUrl != null) 'stickerUrl': stickerUrl,
      if (stickerType != null) 'stickerType': stickerType,
      if (mediaUrl != null) 'mediaUrl': mediaUrl,
      if (mediaType != null) 'mediaType': mediaType,
      if (mediaDuration != null) 'mediaDuration': mediaDuration,
      if (replyToId != null) 'replyToId': replyToId,
      if (replyToSnippet != null) 'replyToText': replyToSnippet,
      if (replyToAuthor != null) 'replyToAuthor': replyToAuthor,
    });
    final resp = await ApiClient.authenticatedRequest((headers) {
      if (myId != null && myId.isNotEmpty) headers['x-user-id'] = myId;
      return http
          .post(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 10));
    });
    ApiClient.checkUnauthorized(resp);
    if (resp.statusCode != 200 && resp.statusCode != 201) {
      String? message;
      try {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map) message = decoded['error']?.toString();
      } catch (_) {}
      throw Exception(
          message ?? 'Error al enviar mensaje (${resp.statusCode})');
    }
  }

  static Future<void> toggleMessageReaction(
      String messageId, String emoji) async {
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http
          .post(
            Uri.parse('${ApiClient.baseUrl}/api/dms/messages/$messageId/react'),
            headers: headers,
            body: jsonEncode({'emoji': emoji}),
          )
          .timeout(const Duration(seconds: 10)),
    );
    ApiClient.checkUnauthorized(resp);
    if (resp.statusCode != 200 && resp.statusCode != 201) {
      throw Exception('No se pudo guardar la reacción (${resp.statusCode})');
    }
  }

  static Future<void> pinMessage(
      String conversationId, String? messageId) async {
    final headers = await ApiClient.authHeaders();
    final resp = await http
        .post(
          Uri.parse(
              '${ApiClient.baseUrl}/api/dms/conversations/$conversationId/pin'),
          headers: headers,
          body: jsonEncode({'messageId': messageId}),
        )
        .timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) {
      final err = jsonDecode(resp.body) as Map?;
      throw Exception(err?['error'] ?? 'Error al fijar mensaje');
    }
  }

  static Future<void> editMessage(String messageId, String content) async {
    final headers = await ApiClient.authHeaders();
    final resp = await http
        .put(
          Uri.parse('${ApiClient.baseUrl}/api/dms/messages/$messageId'),
          headers: headers,
          body: jsonEncode({'content': content}),
        )
        .timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) {
      final err = jsonDecode(resp.body) as Map?;
      throw Exception(err?['error'] ?? 'Error al editar mensaje');
    }
  }

  static Future<void> updateGroupInfo(
    String conversationId, {
    String? name,
    String? avatarUrl,
    String? description,
  }) async {
    final headers = await ApiClient.authHeaders();
    final resp = await http
        .put(
          Uri.parse('${ApiClient.baseUrl}/api/dms/groups/$conversationId'),
          headers: headers,
          body: jsonEncode({
            if (name != null) 'name': name,
            if (avatarUrl != null) 'avatarUrl': avatarUrl,
            if (description != null) 'description': description,
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) {
      final err = jsonDecode(resp.body) as Map?;
      throw Exception(err?['error'] ?? 'Error al actualizar espacio');
    }
  }

  static Future<void> transferGroupAdmin(
      String conversationId, String memberId) async {
    final response = await ApiClient.authenticatedRequest(
      (headers) => http
          .put(
            Uri.parse(
                '${ApiClient.baseUrl}/api/dms/groups/$conversationId/admin'),
            headers: headers,
            body: jsonEncode({'memberId': memberId}),
          )
          .timeout(const Duration(seconds: 10)),
    );
    ApiClient.checkUnauthorized(response);
    if (response.statusCode != 200) {
      final error = _tryDecodeMap(response.body);
      throw Exception(error?['error'] ?? 'No se pudo cambiar el administrador');
    }
  }

  static Future<void> addGroupMembers(
      String conversationId, List<String> memberIds) async {
    final headers = await ApiClient.authHeaders();
    final resp = await http
        .post(
          Uri.parse(
              '${ApiClient.baseUrl}/api/dms/groups/$conversationId/members'),
          headers: headers,
          body: jsonEncode({'memberIds': memberIds}),
        )
        .timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) {
      final err = jsonDecode(resp.body) as Map?;
      throw Exception(err?['error'] ?? 'Error al añadir miembros');
    }
  }

  static Future<void> removeGroupMember(
      String conversationId, String targetUserId) async {
    final headers = await ApiClient.authHeaders();
    final resp = await http
        .delete(
          Uri.parse(
              '${ApiClient.baseUrl}/api/dms/groups/$conversationId/members/$targetUserId'),
          headers: headers,
        )
        .timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) {
      final err = jsonDecode(resp.body) as Map?;
      throw Exception(err?['error'] ?? 'Error al expulsar miembro');
    }
  }

  static Future<void> leaveGroup(String conversationId) async {
    final headers = await ApiClient.authHeaders();
    final resp = await http
        .post(
          Uri.parse(
              '${ApiClient.baseUrl}/api/dms/groups/$conversationId/leave'),
          headers: headers,
        )
        .timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) {
      final err = jsonDecode(resp.body) as Map?;
      throw Exception(err?['error'] ?? 'Error al salir del espacio');
    }
  }

  static Future<void> markConversationAsRead(String conversationId) async {
    final resp = await ApiClient.authenticatedRequest(
      (headers) => http
          .post(
            Uri.parse('${ApiClient.baseUrl}/api/dms/read'),
            headers: headers,
            body: jsonEncode({'conversationId': conversationId}),
          )
          .timeout(const Duration(seconds: 10)),
    );
    ApiClient.checkUnauthorized(resp);
    if (resp.statusCode != 200) {
      throw Exception(
          'No se pudo marcar la conversación como leída (${resp.statusCode})');
    }
  }

  /// Acepta una solicitud de mensaje directo pendiente.
  /// POST /api/dms/accept { conversationId }
  static Future<bool> acceptDmRequest(String conversationId) async {
    final headers = await ApiClient.authHeaders();
    final resp = await http
        .post(
          Uri.parse('${ApiClient.baseUrl}/api/dms/accept'),
          headers: headers,
          body: jsonEncode({'conversationId': conversationId}),
        )
        .timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) {
      final err = _tryDecodeMap(resp.body);
      throw Exception(err?['error'] ?? 'Error al aceptar la solicitud');
    }
    return true;
  }

  /// Rechaza una solicitud de mensaje directo pendiente.
  /// POST /api/dms/reject { conversationId }
  static Future<bool> rejectDmRequest(String conversationId) async {
    final headers = await ApiClient.authHeaders();
    final resp = await http
        .post(
          Uri.parse('${ApiClient.baseUrl}/api/dms/reject'),
          headers: headers,
          body: jsonEncode({'conversationId': conversationId}),
        )
        .timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) {
      final err = _tryDecodeMap(resp.body);
      throw Exception(err?['error'] ?? 'Error al rechazar la solicitud');
    }
    return true;
  }

  static Map<String, dynamic>? _tryDecodeMap(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }
}

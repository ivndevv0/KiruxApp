import '../../utils/url_helper.dart';

class NotificationModel {
  final String id;
  final String userId;
  final String actorId;
  final String type;
  final String? postId;
  final String? commentId;
  final String? conversationId;
  final String? messageId;
  final String? content;
  final String? title;
  final String actorUsername;
  final String actorAvatarUrl;
  final DateTime createdAt;
  final bool isRead;

  NotificationModel({
    required this.id,
    required this.userId,
    required this.actorId,
    required this.type,
    this.postId,
    this.commentId,
    this.conversationId,
    this.messageId,
    this.content,
    this.title,
    required this.actorUsername,
    required this.actorAvatarUrl,
    required this.createdAt,
    this.isRead = false,
  });

  bool get isSystemNotification =>
      type == 'update' ||
      type == 'app_update' ||
      type == 'maintenance' ||
      type == 'announcement' ||
      type == 'broadcast' ||
      type == 'system' ||
      type == 'achievement' ||
      type == 'badge';

  static bool _parseBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    final normalized = value?.toString().trim().toLowerCase();
    return normalized == 'true' || normalized == '1' || normalized == 'yes';
  }

  String get category {
    if (isSystemNotification) return 'system';
    if (type == 'dm' || type == 'dm_accepted' || type == 'message') {
      return 'messages';
    }
    return 'social';
  }

  String get text {
    if (content != null && content!.trim().isNotEmpty) {
      return content!.trim();
    }
    switch (type) {
      case 'like':
        return 'le dio me gusta a tu publicación';
      case 'comment':
        return 'comentó tu publicación';
      case 'reply':
        return 'respondió a tu comentario';
      case 'follow':
        return 'comenzó a seguirte';
      case 'mention':
        return 'te mencionó en una publicación';
      case 'mention_comment':
        return 'te mencionó en un comentario';
      case 'repost':
        return 'respondió a tu publicación';
      case 'dm':
        return 'te envió un mensaje directo';
      case 'dm_accepted':
        return 'aceptó tu solicitud de chat directo';
      case 'new_post':
      case 'post':
        return 'publicó una nueva publicación';
      case 'maintenance':
        return 'Kirux tiene un aviso de mantenimiento técnico programado';
      case 'update':
      case 'app_update':
        return '¡Hay una nueva actualización disponible de Kirux!';
      case 'announcement':
      case 'broadcast':
        return 'Nuevo comunicado oficial de la administración de Kirux';
      case 'achievement':
        return '¡Felicidades! Has alcanzado un nuevo logro en Kirux';
      case 'badge':
        return 'Has desbloqueado o recibido una insignia';
      case 'system':
        return 'Notificación importante del sistema Kirux';
      default:
        return 'ha interactuado contigo';
    }
  }

  String get defaultTitle {
    if (title != null && title!.trim().isNotEmpty) {
      return title!.trim();
    }
    switch (type) {
      case 'like':
        return 'Nuevo me gusta';
      case 'comment':
        return 'Nuevo comentario';
      case 'reply':
        return 'Nueva respuesta';
      case 'follow':
        return 'Nuevo seguidor';
      case 'mention':
      case 'mention_comment':
        return 'Mención';
      case 'repost':
        return 'Respuesta';
      case 'dm':
        return 'Mensaje directo';
      case 'dm_accepted':
        return 'Chat aceptado';
      case 'new_post':
      case 'post':
        return 'Nueva publicación';
      case 'maintenance':
        return 'Mantenimiento de Kirux';
      case 'update':
      case 'app_update':
        return 'Nueva Actualización';
      case 'announcement':
      case 'broadcast':
        return 'Comunicado Oficial';
      case 'achievement':
        return 'Logro Desbloqueado';
      case 'badge':
        return 'Insignia de Kirux';
      default:
        return 'Kirux';
    }
  }

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    final rawActor = json['actor'];
    final actor = (rawActor is Map && rawActor['id'] != null) ? rawActor : null;
    final type = json['type']?.toString() ?? 'like';
    final isSystem = type == 'update' ||
        type == 'app_update' ||
        type == 'maintenance' ||
        type == 'announcement' ||
        type == 'broadcast' ||
        type == 'system' ||
        type == 'achievement' ||
        type == 'badge';

    return NotificationModel(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      actorId: json['actor_id']?.toString() ?? actor?['id']?.toString() ?? '',
      type: type,
      postId: json['post_id']?.toString(),
      commentId: json['comment_id']?.toString(),
      conversationId: json['conversation_id']?.toString() ??
          (type == 'dm' ? json['post_id']?.toString() : null),
      messageId: json['message_id']?.toString(),
      content: json['content']?.toString() ??
          json['message']?.toString() ??
          json['body']?.toString(),
      title: json['title']?.toString(),
      actorUsername: actor?['username']?.toString() ??
          json['actor_username']?.toString() ??
          (isSystem ? 'Kirux' : 'usuario'),
      actorAvatarUrl: UrlHelper.fixMediaUrl(actor?['avatar_url']?.toString() ??
          json['actor_avatar_url']?.toString() ??
          ''),
      createdAt: json['created_at'] != null
          ? (DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now())
          : DateTime.now(),
      isRead: _parseBool(json['is_read']),
    );
  }
}

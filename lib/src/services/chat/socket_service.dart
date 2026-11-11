import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../config/app_config.dart';
import '../auth/auth_service.dart';

class SocketMessageEvent {
  final String conversationId;
  final Map<String, dynamic> message;
  SocketMessageEvent({required this.conversationId, required this.message});
}

class SocketTypingEvent {
  final String conversationId;
  final String userId;
  final bool isTyping;
  SocketTypingEvent({
    required this.conversationId,
    required this.userId,
    required this.isTyping,
  });
}

class SocketPresenceEvent {
  final String userId;
  final bool isOnline;
  SocketPresenceEvent({required this.userId, required this.isOnline});
}

class SocketReadEvent {
  final String conversationId;
  final String readerId;
  SocketReadEvent({required this.conversationId, required this.readerId});
}

class SocketReactionEvent {
  final String conversationId;
  final String messageId;
  final Map<String, List<String>> reactions;
  SocketReactionEvent({
    required this.conversationId,
    required this.messageId,
    required this.reactions,
  });
}

class SocketPinnedEvent {
  final String conversationId;
  final Map<String, dynamic>? pinnedMessage;
  SocketPinnedEvent({required this.conversationId, this.pinnedMessage});
}

class SocketEditedEvent {
  final String conversationId;
  final Map<String, dynamic> message;
  SocketEditedEvent({required this.conversationId, required this.message});
}

class SocketSpaceUpdatedEvent {
  final String conversationId;
  final Map<String, dynamic> space;
  SocketSpaceUpdatedEvent({required this.conversationId, required this.space});
}

class SocketService {
  static final SocketService _instance = SocketService._internal();
  factory SocketService() => _instance;
  SocketService._internal() {
    AuthService.registerRealtimeDisconnect(disconnect);
  }

  WebSocketChannel? _channel;
  bool _isConnected = false;
  bool _isConnecting = false;
  bool _explicitDisconnect = false;
  Completer<void>? _authAck;
  Timer? _reconnectTimer;
  Timer? _pingTimer;

  final _messageCtrl = StreamController<SocketMessageEvent>.broadcast();
  final _typingCtrl = StreamController<SocketTypingEvent>.broadcast();
  final _presenceCtrl = StreamController<SocketPresenceEvent>.broadcast();
  final _readCtrl = StreamController<SocketReadEvent>.broadcast();
  final _reactionCtrl = StreamController<SocketReactionEvent>.broadcast();
  final _pinnedCtrl = StreamController<SocketPinnedEvent>.broadcast();
  final _editedCtrl = StreamController<SocketEditedEvent>.broadcast();
  final _spaceCtrl = StreamController<SocketSpaceUpdatedEvent>.broadcast();

  Stream<SocketMessageEvent> get onMessageReceived => _messageCtrl.stream;
  Stream<SocketTypingEvent> get onUserTyping => _typingCtrl.stream;
  Stream<SocketPresenceEvent> get onPresenceChanged => _presenceCtrl.stream;
  Stream<SocketReadEvent> get onMessagesRead => _readCtrl.stream;
  Stream<SocketReactionEvent> get onMessageReaction => _reactionCtrl.stream;
  Stream<SocketPinnedEvent> get onMessagePinned => _pinnedCtrl.stream;
  Stream<SocketEditedEvent> get onMessageEdited => _editedCtrl.stream;
  Stream<SocketSpaceUpdatedEvent> get onSpaceUpdated => _spaceCtrl.stream;

  bool get isConnected => _isConnected;

  String _getWsUrl() {
    final base = AppConfig.backendUrl;
    final wsBase = base.startsWith('https://')
        ? base.replaceFirst('https://', 'wss://')
        : base.replaceFirst('http://', 'ws://');
    return '$wsBase/ws';
  }

  Future<void> connect() async {
    if (_isConnected || _isConnecting) return;
    _isConnecting = true;
    _explicitDisconnect = false;

    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) {
        _isConnecting = false;
        return;
      }

      final uri = Uri.parse(_getWsUrl());
      final channel = WebSocketChannel.connect(uri);
      _channel = channel;
      final authAck = Completer<void>();
      _authAck = authAck;

      channel.stream.listen(
        (data) {
          if (identical(_channel, channel)) _onData(data);
        },
        onError: (err) {
          if (!identical(_channel, channel)) return;
          debugPrint('[WS] Error: $err');
          _handleDisconnect();
        },
        onDone: () {
          if (!identical(_channel, channel)) return;
          debugPrint('[WS] Connection closed');
          _handleDisconnect();
        },
      );

      await channel.ready.timeout(const Duration(seconds: 10));
      channel.sink.add(jsonEncode({'type': 'auth', 'token': token}));
      await authAck.future.timeout(const Duration(seconds: 10));
      debugPrint('[WS] Connected to ${_getWsUrl()}');
    } catch (e) {
      debugPrint('[WS] Connect failed: $e');
      final authRejected = e is StateError &&
          e.message.toString().contains('WebSocket authentication rejected');
      if (authRejected) _explicitDisconnect = true;
      final failedChannel = _channel;
      _channel = null;
      _authAck = null;
      if (failedChannel != null) unawaited(failedChannel.sink.close());
      _handleDisconnect();
    }
  }

  void _onData(dynamic raw) {
    try {
      final data = jsonDecode(raw.toString());
      final type = data['type']?.toString();

      if (type == 'auth_ok') {
        _isConnected = true;
        _isConnecting = false;
        _startPing();
        final ack = _authAck;
        if (ack != null && !ack.isCompleted) ack.complete();
      } else if (type == 'auth_error') {
        final ack = _authAck;
        if (ack != null && !ack.isCompleted) {
          ack.completeError(StateError('WebSocket authentication rejected'));
        }
        _explicitDisconnect = true;
        _isConnected = false;
        _isConnecting = false;
        unawaited(_channel?.sink.close(1008, 'Authentication failed'));
      } else if (type == 'new_message') {
        final convId = data['conversationId']?.toString() ?? '';
        final msg = data['message'] as Map<String, dynamic>? ?? {};
        _messageCtrl.add(SocketMessageEvent(conversationId: convId, message: msg));
      } else if (type == 'user_typing') {
        final convId = data['conversationId']?.toString() ?? '';
        final uid = data['userId']?.toString() ?? '';
        final isTyping = data['isTyping'] == true;
        _typingCtrl.add(SocketTypingEvent(conversationId: convId, userId: uid, isTyping: isTyping));
      } else if (type == 'presence_changed' || type == 'presence_status') {
        final uid = data['userId']?.toString() ?? '';
        final isOnline = data['isOnline'] == true;
        _presenceCtrl.add(SocketPresenceEvent(userId: uid, isOnline: isOnline));
      } else if (type == 'messages_read') {
        final convId = data['conversationId']?.toString() ?? '';
        final readerId = data['readerId']?.toString() ?? '';
        _readCtrl.add(SocketReadEvent(conversationId: convId, readerId: readerId));
      } else if (type == 'message_reaction') {
        final convId = data['conversationId']?.toString() ?? '';
        final msgId = data['messageId']?.toString() ?? '';
        final rawReactions = data['reactions'] as Map? ?? {};
        final Map<String, List<String>> reactions = {};
        rawReactions.forEach((k, v) {
          if (v is List) reactions[k.toString()] = v.map((e) => e.toString()).toList();
        });
        _reactionCtrl.add(SocketReactionEvent(conversationId: convId, messageId: msgId, reactions: reactions));
      } else if (type == 'message_pinned') {
        final convId = data['conversationId']?.toString() ?? '';
        final pinnedMsg = data['pinnedMessage'] as Map<String, dynamic>?;
        _pinnedCtrl.add(SocketPinnedEvent(conversationId: convId, pinnedMessage: pinnedMsg));
      } else if (type == 'message_edited') {
        final convId = data['conversationId']?.toString() ?? '';
        final msg = data['message'] as Map<String, dynamic>? ?? {};
        _editedCtrl.add(SocketEditedEvent(conversationId: convId, message: msg));
      } else if (type == 'space_updated') {
        final convId = data['conversationId']?.toString() ?? '';
        final space = data['space'] as Map<String, dynamic>? ?? {};
        _spaceCtrl.add(SocketSpaceUpdatedEvent(conversationId: convId, space: space));
      }
    } catch (e) {
      debugPrint('[WS parse error]: $e');
    }
  }

  void _sendRaw(Map<String, dynamic> data) {
    if (_channel != null && _isConnected) {
      try {
        _channel!.sink.add(jsonEncode(data));
      } catch (e) {
        debugPrint('[WS send error]: $e');
      }
    }
  }

  void sendTyping(String conversationId, String recipientId, bool isTyping) {
    _sendRaw({
      'type': 'typing',
      'conversationId': conversationId,
      'recipientId': recipientId,
      'isTyping': isTyping,
    });
  }

  void sendMarkRead(String conversationId, String recipientId) {
    _sendRaw({
      'type': 'mark_read',
      'conversationId': conversationId,
      'recipientId': recipientId,
    });
  }

  void checkPresence(String userId) {
    _sendRaw({
      'type': 'check_presence',
      'userId': userId,
    });
  }

  void _startPing() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (_isConnected) {
        _sendRaw({'type': 'ping'});
      }
    });
  }

  void _handleDisconnect() {
    _isConnected = false;
    _isConnecting = false;
    final ack = _authAck;
    if (ack != null && !ack.isCompleted) {
      ack.completeError(StateError('WebSocket closed before authentication.'));
    }
    _pingTimer?.cancel();
    _reconnectTimer?.cancel();
    if (!_explicitDisconnect) {
      _reconnectTimer = Timer(const Duration(seconds: 4), connect);
    }
  }

  void disconnect() {
    _explicitDisconnect = true;
    _reconnectTimer?.cancel();
    _pingTimer?.cancel();
    _isConnected = false;
    _isConnecting = false;
    final ack = _authAck;
    _authAck = null;
    if (ack != null && !ack.isCompleted) {
      ack.completeError(StateError('WebSocket disconnected.'));
    }
    final channel = _channel;
    _channel = null;
    try {
      channel?.sink.close();
    } catch (_) {}
  }
}

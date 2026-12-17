import '../../widgets/chat/kirux_shared_message_card.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:kirux/src/widgets/common/liquid_glass.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/auth/auth_service.dart';
import '../../services/api/api_service.dart';
import '../../services/chat/socket_service.dart';
import '../../models/chat/conversation_model.dart';
import '../../models/user/user_model.dart';
import '../../config/app_config.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/voice_message_player.dart';
import '../../widgets/common/sponsor_role_mark.dart';
import '../../widgets/post/post_video_player.dart';
import '../../utils/url_helper.dart';
import 'chat_themes.dart';
import '../stickers/sticker_creator_screen.dart';
import '../stickers/sticker_library_picker.dart';
import '../profile/profile_screen.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/system/app_refresh_service.dart';

class ChatScreen extends StatefulWidget {
  final ConversationModel conversation;
  final bool isEmbedded;
  final VoidCallback? onBack;

  const ChatScreen({
    super.key,
    required this.conversation,
    this.isEmbedded = false,
    this.onBack,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final _controller = TextEditingController();
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();
  List<MessageModel> _messages = [];
  bool _isLoading = true;
  bool _loadingMessages = false;
  bool _hasOlderMessages = false;
  bool _isSending = false;
  String? _currentUserId;
  String? _mediaAuthToken;
  Timer? _pollTimer;
  bool _showStickers = false;
  bool _stickersExpanded = false;
  double? _stickerPanelDragStartY;
  bool _isSearching = false;
  bool _showSharedMediaOnly = false;

  MessageModel? _replyingTo;
  MessageModel? _editingMessage;
  MessageModel? _pinnedMessage;
  ChatTheme _activeTheme = ChatTheme.defaultTheme;

  bool _otherIsTyping = false;
  late bool _otherIsOnline;
  Timer? _stopTypingTimer;
  Timer? _localTypingDebounce;
  bool _isLocalTyping = false;
  StreamSubscription<SocketMessageEvent>? _msgSub;
  StreamSubscription<SocketTypingEvent>? _typingSub;
  StreamSubscription<SocketPresenceEvent>? _presenceSub;
  StreamSubscription<SocketReadEvent>? _readSub;
  StreamSubscription<SocketReactionEvent>? _reactionSub;
  StreamSubscription<SocketPinnedEvent>? _pinnedSub;
  StreamSubscription<SocketEditedEvent>? _editedSub;
  StreamSubscription<SocketSpaceUpdatedEvent>? _spaceSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _otherIsOnline = widget.conversation.isOnline;
    final auth = Provider.of<AuthService>(context, listen: false);
    AuthService.getToken().then((token) {
      if (mounted && token != null) setState(() => _mediaAuthToken = token);
    });
    _currentUserId = auth.user?['id']?.toString() ?? auth.currentUserId;
    if (_currentUserId == null || _currentUserId!.isEmpty) {
      AuthService.getCurrentUserId().then((uid) {
        if (uid != null && mounted) {
          setState(() => _currentUserId = uid);
        }
      });
    }
    _loadPersistedTheme();
    _loadMessages();
    _startMessagePolling();
    _initSocket();
    _controller.addListener(_onTextChanged);
    AppRefreshService.instance
        .registerListener('chat_${widget.conversation.id}', () async {
      if (mounted) await _loadMessages(silent: true);
    });
  }

  void _startMessagePolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          !SocketService().isConnected &&
          (state == null || state == AppLifecycleState.resumed)) {
        _loadMessages(silent: true);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startMessagePolling();
      _loadMessages(silent: true);
    } else {
      _pollTimer?.cancel();
      _pollTimer = null;
    }
  }

  void _initSocket() {
    final socket = SocketService();
    socket.connect();
    socket.checkPresence(widget.conversation.otherUserId);

    _msgSub = socket.onMessageReceived.listen((event) {
      if (!mounted) return;
      if (event.conversationId == widget.conversation.id) {
        final newMsg = MessageModel.fromJson(event.message);
        if (!_messages.any((m) => m.id == newMsg.id)) {
          setState(() {
            _messages.add(newMsg);
          });
          _scrollToBottom();
          ApiService.markConversationAsRead(widget.conversation.id);
          SocketService().sendMarkRead(
              widget.conversation.id, widget.conversation.otherUserId);
        }
      }
    });

    _readSub = socket.onMessagesRead.listen((event) {
      if (!mounted) return;
      if (event.conversationId == widget.conversation.id) {
        setState(() {
          _messages = _messages.map((m) {
            if (m.senderId != event.readerId) {
              return m.copyWith(isRead: true);
            }
            return m;
          }).toList();
        });
      }
    });

    _typingSub = socket.onUserTyping.listen((event) {
      if (!mounted) return;
      if (event.conversationId == widget.conversation.id &&
          event.userId == widget.conversation.otherUserId) {
        setState(() {
          _otherIsTyping = event.isTyping;
        });
        if (event.isTyping) {
          _stopTypingTimer?.cancel();
          _stopTypingTimer = Timer(const Duration(seconds: 4), () {
            if (mounted) setState(() => _otherIsTyping = false);
          });
        }
      }
    });

    _presenceSub = socket.onPresenceChanged.listen((event) {
      if (!mounted) return;
      if (event.userId == widget.conversation.otherUserId) {
        setState(() {
          _otherIsOnline = event.isOnline;
        });
      }
    });

    _reactionSub = socket.onMessageReaction.listen((event) {
      if (!mounted || event.conversationId != widget.conversation.id) return;
      setState(() {
        _messages = _messages.map((m) {
          if (m.id == event.messageId) {
            return m.copyWith(reactions: event.reactions);
          }
          return m;
        }).toList();
      });
    });

    _pinnedSub = socket.onMessagePinned.listen((event) {
      if (!mounted || event.conversationId != widget.conversation.id) return;
      setState(() {
        if (event.pinnedMessage != null) {
          _pinnedMessage = MessageModel.fromJson(event.pinnedMessage!);
        } else {
          _pinnedMessage = null;
        }
      });
    });

    _editedSub = socket.onMessageEdited.listen((event) {
      if (!mounted || event.conversationId != widget.conversation.id) return;
      final updatedMsg = MessageModel.fromJson(event.message);
      setState(() {
        _messages = _messages
            .map((m) => m.id == updatedMsg.id ? updatedMsg : m)
            .toList();
      });
    });

    _spaceSub = socket.onSpaceUpdated.listen((event) {
      if (!mounted || event.conversationId != widget.conversation.id) return;
      _loadMessages(silent: true);
    });
  }

  void _onTextChanged() {
    final text = _controller.text;
    if (text.isNotEmpty) {
      _setLocalTyping(true);
      _localTypingDebounce?.cancel();
      _localTypingDebounce = Timer(const Duration(milliseconds: 2500), () {
        _setLocalTyping(false);
      });
    } else {
      _localTypingDebounce?.cancel();
      _setLocalTyping(false);
    }
  }

  void _setLocalTyping(bool isTyping) {
    if (_isLocalTyping == isTyping) return;
    _isLocalTyping = isTyping;
    SocketService().sendTyping(
        widget.conversation.id, widget.conversation.otherUserId, isTyping);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppRefreshService.instance
        .unregisterListener('chat_${widget.conversation.id}');
    _pollTimer?.cancel();
    _stopTypingTimer?.cancel();
    _localTypingDebounce?.cancel();
    _msgSub?.cancel();
    _typingSub?.cancel();
    _presenceSub?.cancel();
    _readSub?.cancel();
    _reactionSub?.cancel();
    _pinnedSub?.cancel();
    _editedSub?.cancel();
    _spaceSub?.cancel();
    _setLocalTyping(false);
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadPersistedTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'chat_theme_${widget.conversation.id}';
      final savedId =
          prefs.getString(key) ?? prefs.getString('default_chat_theme');
      if (savedId != null && mounted) {
        setState(() {
          _activeTheme = ChatTheme.getThemeById(savedId);
        });
      }
    } catch (_) {}
  }

  Future<void> _saveTheme(ChatTheme theme, {bool saveAsGlobal = false}) async {
    setState(() {
      _activeTheme = theme;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('chat_theme_${widget.conversation.id}', theme.id);
      if (saveAsGlobal) {
        await prefs.setString('default_chat_theme', theme.id);
      }
    } catch (_) {}
  }

  Future<void> _loadMessages({bool silent = false, bool older = false}) async {
    if (_loadingMessages || !mounted) return;
    final existingIdsAtRequestStart =
        _messages.map((message) => message.id).toSet();
    _loadingMessages = true;
    if (!silent && mounted) setState(() => _isLoading = true);
    try {
      final bundle = await ApiService.getConversationBundle(
          widget.conversation.id,
          before: older && _messages.isNotEmpty
              ? _messages.first.createdAt.toIso8601String()
              : null,
          beforeId: older && _messages.isNotEmpty ? _messages.first.id : null);
      final rawMsgs = bundle['messages'];
      final List<MessageModel> msgs = (rawMsgs is List)
          ? rawMsgs.whereType<MessageModel>().toList()
          : <MessageModel>[];
      final MessageModel? pinned = bundle['pinnedMessage'] is MessageModel
          ? bundle['pinnedMessage'] as MessageModel
          : null;

      List<MessageModel> finalMsgs = msgs;
      if (finalMsgs.isEmpty && bundle['authoritative'] != true && !older) {
        final direct = await ApiService.getMessages(widget.conversation.id);
        if (direct.isNotEmpty) {
          finalMsgs = direct;
        }
      }

      finalMsgs.sort((a, b) => a.createdAt.compareTo(b.createdAt));

      if (mounted) {
        setState(() {
          if (finalMsgs.isNotEmpty ||
              _messages.isEmpty ||
              bundle['authoritative'] == true) {
            if (older) {
              final all = {
                for (final m in _messages) m.id: m,
                for (final m in finalMsgs) m.id: m
              };
              _messages = all.values.toList()
                ..sort((a, b) => a.createdAt.compareTo(b.createdAt) != 0
                    ? a.createdAt.compareTo(b.createdAt)
                    : a.id.compareTo(b.id));
            } else if (finalMsgs.isNotEmpty && _messages.isNotEmpty) {
              final cutoff = finalMsgs.first;
              final previous = _messages.where((m) =>
                  m.createdAt.isBefore(cutoff.createdAt) ||
                  (m.createdAt == cutoff.createdAt &&
                      m.id.compareTo(cutoff.id) < 0));
              final responseIds =
                  finalMsgs.map((message) => message.id).toSet();
              final arrivedDuringRefresh = _messages.where((message) =>
                  !existingIdsAtRequestStart.contains(message.id) &&
                  !responseIds.contains(message.id));
              final merged = <String, MessageModel>{
                for (final message in previous) message.id: message,
                for (final message in finalMsgs) message.id: message,
                for (final message in arrivedDuringRefresh) message.id: message,
              };
              _messages = merged.values.toList()
                ..sort((a, b) => a.createdAt.compareTo(b.createdAt) != 0
                    ? a.createdAt.compareTo(b.createdAt)
                    : a.id.compareTo(b.id));
            } else if (bundle['authoritative'] == true) {
              _messages = finalMsgs;
            }
            if (older || !silent) _hasOlderMessages = bundle['hasMore'] == true;
          }
          if (bundle['authoritative'] == true) _pinnedMessage = pinned;
        });
      }
      if (!silent && !older) _scrollToBottom();
      ApiService.markConversationAsRead(widget.conversation.id);
      if (widget.conversation.otherUserId.isNotEmpty) {
        SocketService().sendMarkRead(
            widget.conversation.id, widget.conversation.otherUserId);
      }
    } catch (e) {
      debugPrint('ChatScreen _loadMessages error: $e');
    } finally {
      _loadingMessages = false;
      if (mounted) {
        setState(() {
          if (!silent) _isLoading = false;
        });
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final position = _scrollController.position;
      if (!position.hasContentDimensions) return;
      _scrollController.animateTo(
        position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
      Future<void>.delayed(const Duration(milliseconds: 180), () {
        if (!mounted || !_scrollController.hasClients) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_scrollController.hasClients) return;
          final latest = _scrollController.position;
          if (latest.hasContentDimensions &&
              latest.maxScrollExtent - latest.pixels > 2) {
            _scrollController.animateTo(
              latest.maxScrollExtent,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
            );
          }
        });
      });
    });
  }

  void _scrollToMessage(String messageId) {
    final idx = _messages.indexWhere((m) => m.id == messageId);
    if (idx != -1 && _scrollController.hasClients) {
      final total = _messages.length;
      final maxScroll = _scrollController.position.maxScrollExtent;
      final targetOffset = (idx / math.max(1, total)) * maxScroll;
      _scrollController.animateTo(
        targetOffset.clamp(0.0, maxScroll),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
      HapticFeedback.selectionClick();
    }
  }

  void _startReplying(MessageModel msg) {
    HapticFeedback.mediumImpact();
    setState(() {
      _editingMessage = null;
      _replyingTo = msg;
    });
    _focusNode.requestFocus();
  }

  void _startEditing(MessageModel msg) {
    HapticFeedback.mediumImpact();
    setState(() {
      _replyingTo = null;
      _editingMessage = msg;
      _controller.text = msg.content;
    });
    _focusNode.requestFocus();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    if (_editingMessage != null) {
      final editTarget = _editingMessage!;
      setState(() {
        _isSending = true;
      });
      try {
        await ApiService.editMessage(editTarget.id, text);
        if (mounted) {
          setState(() {
            _messages = _messages
                .map((m) => m.id == editTarget.id
                    ? m.copyWith(content: text, isEdited: true)
                    : m)
                .toList();
            _editingMessage = null;
            _controller.clear();
          });
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text('Error al editar: $e'),
                backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) setState(() => _isSending = false);
      }
      return;
    }

    final replyId = _replyingTo?.id;
    final replyTarget = _replyingTo;
    final replyAuthor = replyTarget?.senderUsername ??
        (replyTarget?.senderId == _currentUserId ? 'Tú' : 'Usuario');
    final replySnippet = replyTarget != null
        ? (replyTarget.content.trim().isNotEmpty
            ? replyTarget.content.trim()
            : (replyTarget.isVoice
                ? '🎤 Nota de voz'
                : (replyTarget.isSticker ? '📷 Sticker' : 'Archivo adjunto')))
        : null;

    setState(() {
      _isSending = true;
      _replyingTo = null;
    });
    _controller.clear();

    try {
      await ApiService.sendMessage(
        widget.conversation.id,
        text,
        replyToId: replyId,
        replyToAuthor: replyAuthor,
        replyToSnippet: replySnippet,
      );
      await _loadMessages(silent: true);
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        _controller.text = text;
        final cleanMsg = e.toString().replaceAll('Exception:', '').trim();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              cleanMsg.isNotEmpty ? cleanMsg : 'No se pudo enviar el mensaje',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'Reintentar',
              textColor: Colors.white,
              onPressed: () => _send(),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _pickAndSendMedia() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickMedia();
      if (picked == null) return;
      setState(() => _isSending = true);
      final lowerName = picked.name.toLowerCase();
      final type = (picked.mimeType ?? '').toLowerCase();
      final isVideo = type.startsWith('video/') ||
          const ['.mp4', '.m4v', '.mov', '.webm'].any(lowerName.endsWith);
      final mediaType = isVideo ? 'video' : 'image';
      final url = await ApiService.uploadToKiruxStorage(picked,
          bucket: AppConfig.bucketDms);
      if (url != null && url.isNotEmpty) {
        await ApiService.sendMessage(
          widget.conversation.id,
          '',
          mediaUrl: url,
          mediaType: mediaType,
        );
        await _loadMessages(silent: true);
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error al enviar el archivo: $e'),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _sendSticker(String stickerUrl) async {
    if (stickerUrl.isEmpty) return;
    setState(() {
      _showStickers = false;
      _stickersExpanded = false;
      _isSending = true;
      _replyingTo = null;
    });
    try {
      await ApiService.sendMessage(
        widget.conversation.id,
        '',
        stickerUrl: stickerUrl,
        stickerType: 'drawing',
      );
      await _loadMessages(silent: true);
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error al enviar sticker: $e'),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  String _formatTime(DateTime date) {
    final local = date.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  String _formatMessageDate(DateTime date) {
    final local = date.toLocal();
    final today = DateTime.now();
    if (DateUtils.isSameDay(local, today)) return 'Hoy';
    if (DateUtils.isSameDay(local, today.subtract(const Duration(days: 1)))) {
      return 'Ayer';
    }
    if (today.difference(local) < const Duration(days: 7)) {
      const weekdays = [
        'lunes',
        'martes',
        'miércoles',
        'jueves',
        'viernes',
        'sábado',
        'domingo'
      ];
      return weekdays[local.weekday - 1];
    }
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  bool _continuesMessageGroup(MessageModel previous, MessageModel next) {
    final previousTime = previous.createdAt.toLocal();
    final nextTime = next.createdAt.toLocal();
    final gap = nextTime.difference(previousTime);
    return previous.senderId == next.senderId &&
        DateUtils.isSameDay(previousTime, nextTime) &&
        !gap.isNegative &&
        gap <= const Duration(minutes: 5);
  }

  Widget _buildMessageDateDivider(DateTime date, ChatTheme theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: theme.appBarBg
                    .withValues(alpha: theme.isLight ? 0.85 : 0.72),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: theme.inputBorder.withValues(alpha: 0.7),
                  width: 0.8,
                ),
              ),
              child: Text(
                _formatMessageDate(date),
                style: TextStyle(
                  color: theme.timeOtherColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMessageSkeleton(ChatTheme theme) {
    final width = MediaQuery.sizeOf(context).width;
    final bubbleColor = theme.bubbleOther.withValues(alpha: 0.7);
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 86, 16, 20),
      itemCount: 7,
      itemBuilder: (_, index) {
        final isMine = index.isOdd;
        final bubbleWidth = width * (index % 3 == 0 ? 0.54 : 0.66);
        return Align(
          alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 5),
            width: bubbleWidth.clamp(120.0, 300.0).toDouble(),
            height: index % 3 == 0 ? 54 : 42,
            decoration: BoxDecoration(
              color: isMine
                  ? theme.bubbleMine.withValues(alpha: 0.35)
                  : bubbleColor,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyMessages(ChatTheme theme, {required bool filtered}) {
    final title = filtered
        ? 'No se encontraron mensajes'
        : widget.conversation.isGroup
            ? 'Empieza la conversación'
            : 'Saluda a @${widget.conversation.otherUsername}';
    final detail = filtered
        ? 'Prueba otra búsqueda o vuelve a ver todos los mensajes.'
        : widget.conversation.isGroup
            ? 'Envía el primer mensaje al grupo.'
            : 'Envía el primer mensaje cuando quieras.';

    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 72, 28, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: theme.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: theme.primary.withValues(alpha: 0.24),
                ),
              ),
              child: AdaptiveIcon(
                filtered
                    ? Icons.search_off_rounded
                    : widget.conversation.isGroup
                        ? Icons.groups_rounded
                        : Icons.waving_hand_rounded,
                size: 30,
                color: theme.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.textOther,
                fontWeight: FontWeight.w800,
                fontSize: 17,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.timeOtherColor,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            if (filtered) ...[
              const SizedBox(height: 14),
              TextButton.icon(
                onPressed: () => setState(() {
                  _searchController.clear();
                  _showSharedMediaOnly = false;
                }),
                icon: const AdaptiveIcon(Icons.forum_rounded, size: 17),
                label: const Text('Ver todos los mensajes'),
                style: TextButton.styleFrom(foregroundColor: theme.primary),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _toggleReaction(String messageId, String emoji) async {
    HapticFeedback.lightImpact();
    final myId = _currentUserId ?? '';
    final index = _messages.indexWhere((message) => message.id == messageId);
    if (index < 0) return;
    final original = _messages[index];
    setState(() {
      _messages = _messages.map((m) {
        if (m.id == messageId) {
          final copy = Map<String, List<String>>.from(m.reactions);
          final currentList = List<String>.from(copy[emoji] ?? []);
          if (currentList.contains(myId)) {
            currentList.remove(myId);
            if (currentList.isEmpty) {
              copy.remove(emoji);
            } else {
              copy[emoji] = currentList;
            }
          } else {
            currentList.add(myId);
            copy[emoji] = currentList;
          }
          return m.copyWith(reactions: copy);
        }
        return m;
      }).toList();
    });

    try {
      await ApiService.toggleMessageReaction(messageId, emoji);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        final currentIndex =
            _messages.indexWhere((message) => message.id == messageId);
        if (currentIndex >= 0) _messages[currentIndex] = original;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('No se pudo guardar la reacción: $error'),
        backgroundColor: Colors.red,
      ));
    }
  }

  Future<void> _togglePin(MessageModel msg) async {
    final isPinned = _pinnedMessage?.id == msg.id;
    try {
      if (isPinned) {
        setState(() => _pinnedMessage = null);
        await ApiService.pinMessage(widget.conversation.id, null);
      } else {
        setState(() => _pinnedMessage = msg);
        await ApiService.pinMessage(widget.conversation.id, msg.id);
      }
    } catch (e) {
      debugPrint('togglePin error: $e');
    }
  }

  void _showDesktopContextMenu(Offset globalPosition, MessageModel msg) async {
    final isMine = msg.senderId == _currentUserId;
    final theme = _activeTheme;

    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        globalPosition.dx,
        globalPosition.dy,
        globalPosition.dx + 1,
        globalPosition.dy + 1,
      ),
      color: theme.appBarBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.inputBorder),
      ),
      items: [
        PopupMenuItem(
          value: 'reply',
          child: Row(
            children: [
              AdaptiveIcon(Icons.reply_rounded, color: theme.primary, size: 18),
              const SizedBox(width: 8),
              const Text('Responder',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        if (msg.content.isNotEmpty)
          PopupMenuItem(
            value: 'copy',
            child: Row(
              children: [
                AdaptiveIcon(Icons.copy_rounded,
                    color: theme.primary, size: 18),
                const SizedBox(width: 8),
                const Text('Copiar texto',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        PopupMenuItem(
          value: 'pin',
          child: Row(
            children: [
              AdaptiveIcon(Icons.push_pin_rounded,
                  color: theme.primary, size: 18),
              const SizedBox(width: 8),
              Text(
                _pinnedMessage?.id == msg.id
                    ? 'Desfijar mensaje'
                    : 'Fijar mensaje',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        if (isMine && msg.content.isNotEmpty && !msg.isVoice && !msg.isSticker)
          PopupMenuItem(
            value: 'edit',
            child: Row(
              children: [
                AdaptiveIcon(Icons.edit_rounded,
                    color: theme.primary, size: 18),
                const SizedBox(width: 8),
                const Text('Editar mensaje',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        if (isMine)
          const PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                AdaptiveIcon(Icons.delete_outline_rounded,
                    color: Colors.redAccent, size: 18),
                SizedBox(width: 8),
                Text('Eliminar mensaje',
                    style: TextStyle(
                        color: Colors.redAccent,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
      ],
    );

    if (selected == null) return;
    if (selected == 'reply') {
      _startReplying(msg);
    } else if (selected == 'copy') {
      Clipboard.setData(ClipboardData(text: msg.content));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Mensaje copiado al portapapeles'),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 1)),
        );
      }
    } else if (selected == 'pin') {
      _togglePin(msg);
    } else if (selected == 'edit') {
      _startEditing(msg);
    } else if (selected == 'delete') {
      _deleteMessage(msg);
    }
  }

  Future<void> _deleteMessage(MessageModel msg) async {
    try {
      await ApiService.deleteMessage(msg.id);
      if (mounted) setState(() => _messages.removeWhere((m) => m.id == msg.id));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e'), backgroundColor: Colors.red));
      }
    }
  }

  void _showMessageOptions(MessageModel msg) {
    HapticFeedback.heavyImpact();
    final isMine = msg.senderId == _currentUserId;
    final theme = _activeTheme;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: theme.appBarBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: theme.inputBorder),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.inputBg,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: theme.inputBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children:
                    ['❤️', '👍', '🔥', '😂', '😮', '😢', '🎉'].map((emoji) {
                  final isSelected =
                      (msg.reactions[emoji] ?? []).contains(_currentUserId);
                  return GestureDetector(
                    onTap: () {
                      Navigator.pop(ctx);
                      _toggleReaction(msg.id, emoji);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? theme.primary.withValues(alpha: 0.25)
                            : Colors.transparent,
                        shape: BoxShape.circle,
                      ),
                      child: Text(emoji,
                          style: TextStyle(fontSize: isSelected ? 26 : 22)),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 18),
            _buildOptionTile(
              icon: Icons.reply_rounded,
              title: 'Responder',
              onTap: () {
                Navigator.pop(ctx);
                _startReplying(msg);
              },
              theme: theme,
            ),
            if (msg.content.isNotEmpty)
              _buildOptionTile(
                icon: Icons.copy_rounded,
                title: 'Copiar texto',
                onTap: () {
                  Navigator.pop(ctx);
                  Clipboard.setData(ClipboardData(text: msg.content));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Mensaje copiado al portapapeles'),
                        behavior: SnackBarBehavior.floating,
                        duration: Duration(seconds: 1)),
                  );
                },
                theme: theme,
              ),
            _buildOptionTile(
              icon: Icons.push_pin_rounded,
              title: _pinnedMessage?.id == msg.id
                  ? 'Desfijar mensaje'
                  : 'Fijar mensaje en el chat',
              onTap: () {
                Navigator.pop(ctx);
                _togglePin(msg);
              },
              theme: theme,
            ),
            if (isMine &&
                msg.content.isNotEmpty &&
                !msg.isVoice &&
                !msg.isSticker)
              _buildOptionTile(
                icon: Icons.edit_rounded,
                title: 'Editar mensaje',
                onTap: () {
                  Navigator.pop(ctx);
                  _startEditing(msg);
                },
                theme: theme,
              ),
            if (msg.stickerUrl != null && msg.stickerUrl!.isNotEmpty)
              _buildOptionTile(
                icon: Icons.fullscreen_rounded,
                title: 'Ver sticker en grande',
                onTap: () {
                  Navigator.pop(ctx);
                  _openMediaViewer(msg.stickerUrl!);
                },
                theme: theme,
              ),
            if (isMine)
              _buildOptionTile(
                icon: Icons.delete_outline_rounded,
                title: 'Eliminar mensaje',
                color: Colors.redAccent,
                onTap: () {
                  Navigator.pop(ctx);
                  _deleteMessage(msg);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Mensaje eliminado'),
                        behavior: SnackBarBehavior.floating),
                  );
                },
                theme: theme,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildOptionTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    required ChatTheme theme,
    Color? color,
  }) {
    final defaultFg = theme.isLight ? const Color(0xFF0F172A) : Colors.white;
    return ListTile(
      dense: true,
      leading: AdaptiveIcon(icon, color: color ?? theme.primary, size: 20),
      title: Text(
        title,
        style: TextStyle(
          color: color ?? defaultFg,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onTap: onTap,
    );
  }

  void _openMediaViewer(String url, {Map<String, String>? headers}) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black87,
        insetPadding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                icon: const AdaptiveIcon(Icons.close_rounded,
                    color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: CachedNetworkImage(
                  imageUrl: url,
                  httpHeaders: headers,
                  fit: BoxFit.contain,
                  placeholder: (_, __) => const SizedBox(
                    width: 80,
                    height: 80,
                    child: Center(
                      child: CircularProgressIndicator(color: Colors.white70),
                    ),
                  ),
                  errorWidget: (_, __, ___) => const AdaptiveIcon(
                    Icons.broken_image_rounded,
                    color: Colors.white38,
                    size: 48,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmBlockUser() async {
    final colors = AppColors.of(context);
    final otherName = widget.conversation.isGroup
        ? (widget.conversation.groupName ?? 'Grupo')
        : widget.conversation.otherUsername;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.cardElevated,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFF3D71).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const AdaptiveIcon(Icons.block_rounded,
                  color: Color(0xFFFF3D71), size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Bloquear a @$otherName',
                style: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w800,
                    fontSize: 16),
              ),
            ),
          ],
        ),
        content: Text(
          'Al bloquear a este usuario:\n\n'
          '• No podrá enviarte mensajes directos\n'
          '• Dejará de aparecer en tus sugerencias\n'
          '• No verá tus publicaciones si tu cuenta es privada\n\n'
          'Puedes desbloquearlo en cualquier momento desde Configuración > Privacidad.',
          style: TextStyle(color: colors.subtext, fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancelar', style: TextStyle(color: colors.subtext)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF3D71),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Bloquear',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        await ApiService.blockUser(widget.conversation.otherUserId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('@$otherName bloqueado correctamente'),
              backgroundColor: const Color(0xFF00C853),
              behavior: SnackBarBehavior.floating,
            ),
          );
          Navigator.of(context).pop();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al bloquear usuario: $e'),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  void _openOtherProfile(BuildContext context) {
    if (widget.conversation.otherUserId.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileScreen(
          userId: widget.conversation.otherUserId,
        ),
      ),
    );
  }

  void _showChatSettings(BuildContext context) {
    final parentColors = AppColors.of(context);
    bool setAsDefault = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final sheetBg = parentColors.cardElevated;
          final textColor = parentColors.text;
          final subColor = parentColors.subtext;

          return Container(
            decoration: BoxDecoration(
              color: sheetBg,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                        color: parentColors.border,
                        borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const AdaptiveIcon(Icons.palette_rounded,
                        color: Color(0xFF00C853), size: 22),
                    const SizedBox(width: 8),
                    Text(
                      'Temas de Chat Personalizados',
                      style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                          color: textColor),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Elige un diseño (WhatsApp, Instagram o Neón). Tu elección se guarda para este chat.',
                  style: TextStyle(color: subColor, fontSize: 12),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 224,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: ChatTheme.allThemes.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (_, i) {
                      final t = ChatTheme.allThemes[i];
                      final isSelected = _activeTheme.id == t.id;
                      final previewLabelColor =
                          t.isLight ? const Color(0xFF0F172A) : Colors.white;

                      return GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setDialogState(() {});
                          _saveTheme(t, saveAsGlobal: setAsDefault);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 144,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: t.background,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isSelected
                                  ? parentColors.primary
                                  : parentColors.border.withValues(alpha: 0.6),
                              width: isSelected ? 2 : 1,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: parentColors.primary
                                          .withValues(alpha: 0.25),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                height: 26,
                                decoration: BoxDecoration(
                                  color: t.appBarBg,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: t.inputBorder.withValues(alpha: 0.6),
                                    width: 0.6,
                                  ),
                                ),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 7),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 5,
                                      backgroundColor: t.primary,
                                    ),
                                    const Spacer(),
                                    if (isSelected)
                                      AdaptiveIcon(
                                        Icons.check_circle_rounded,
                                        color: parentColors.primary,
                                        size: 14,
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: t.bubbleOther,
                                    borderRadius: BorderRadius.circular(12),
                                    border: t.isLight
                                        ? Border.all(
                                            color: t.inputBorder,
                                            width: 0.6,
                                          )
                                        : null,
                                  ),
                                  child: Text(
                                    'Hola 👋',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: t.textOther,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 7),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: t.bubbleMineGradient == null
                                        ? t.bubbleMine
                                        : null,
                                    gradient: t.bubbleMineGradient,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '¡Genial!',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: t.textMine,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                t.name,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: isSelected
                                      ? parentColors.primary
                                      : previewLabelColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Aplicar a todos mis chats por defecto',
                      style: TextStyle(
                          color: textColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w600),
                    ),
                    Switch(
                      value: setAsDefault,
                      activeThumbColor: const Color(0xFF00C853),
                      onChanged: (v) {
                        setDialogState(() => setAsDefault = v);
                        _saveTheme(_activeTheme, saveAsGlobal: v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00C853),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Guardar Tema',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showSpaceInfoSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _SpaceManagementSheet(
        conversation: widget.conversation,
        currentUserId: _currentUserId ?? '',
        onUpdated: () => _loadMessages(silent: true),
        onLeft: () {
          if (widget.isEmbedded) {
            widget.onBack?.call();
          } else {
            Navigator.pop(context);
          }
        },
      ),
    );
  }

  Future<void> _showReportDialog() async {
    final reasons = [
      'Acoso o amenazas',
      'Spam o estafa',
      'Contenido explícito o inapropiado',
      'Incitación al odio o discriminación',
      'Suplantación de identidad',
      'Otro motivo',
    ];
    String selectedReason = reasons.first;
    final detailsCtrl = TextEditingController();
    bool isSubmitting = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: const Color(0xFF131B2A),
          title: const Row(
            children: [
              AdaptiveIcon(Icons.flag_rounded,
                  color: Colors.redAccent, size: 22),
              SizedBox(width: 10),
              Text(
                'Reportar Chat',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border:
                        Border.all(color: Colors.amber.withValues(alpha: 0.3)),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AdaptiveIcon(Icons.info_outline_rounded,
                          color: Colors.amber, size: 16),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Por privacidad, el equipo de moderación únicamente podrá consultar los últimos 8 mensajes de esta conversación para evaluar el reporte.',
                          style: TextStyle(
                              color: Colors.amber,
                              fontSize: 11,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Motivo del reporte:',
                  style: TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF26354A)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: selectedReason,
                      isExpanded: true,
                      dropdownColor: const Color(0xFF131B2A),
                      icon: const AdaptiveIcon(Icons.arrow_drop_down,
                          color: AppTheme.primaryColor),
                      items: reasons
                          .map((r) => DropdownMenuItem(
                                value: r,
                                child: Text(r,
                                    style: const TextStyle(
                                        color: Colors.white, fontSize: 13)),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedReason = val);
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Detalles adicionales (opcional):',
                  style: TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: detailsCtrl,
                  maxLines: 3,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Explica qué sucedió...',
                    hintStyle:
                        const TextStyle(color: Colors.white38, fontSize: 12),
                    filled: true,
                    fillColor: Colors.black.withValues(alpha: 0.3),
                    contentPadding: const EdgeInsets.all(12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF26354A)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF26354A)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide:
                          const BorderSide(color: AppTheme.primaryColor),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting ? null : () => Navigator.pop(dialogCtx),
              child: const Text('Cancelar',
                  style: TextStyle(color: Color(0xFF94A3B8))),
            ),
            ElevatedButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final nav = Navigator.of(dialogCtx);
                      setDialogState(() => isSubmitting = true);
                      try {
                        await ApiService.reportConversation(
                          conversationId: widget.conversation.id,
                          reportedUserId: widget.conversation.otherUserId,
                          reason: selectedReason,
                          details: detailsCtrl.text.trim(),
                        );
                        if (!mounted) return;
                        nav.pop();
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                                'Reporte enviado correctamente a moderación.'),
                            backgroundColor: Color(0xFF00C853),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      } catch (e) {
                        if (mounted) {
                          setDialogState(() => isSubmitting = false);
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text('Error al enviar reporte: $e'),
                              backgroundColor: Colors.red,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Enviar Reporte',
                      style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = _activeTheme;
    final headerFg = theme.isLight ? const Color(0xFF0F172A) : Colors.white;
    final headerSub = theme.isLight ? const Color(0xFF52605A) : Colors.white70;
    final topPadding = MediaQuery.paddingOf(context).top;
    const headerHeight = 62.0;

    final searchQuery = _searchController.text.trim().toLowerCase();
    final displayedMessages = _messages.where((message) {
      final matchesSearch = searchQuery.isEmpty ||
          message.content.toLowerCase().contains(searchQuery);
      final hasSharedContent = message.isVoice ||
          message.isSticker ||
          (message.mediaUrl?.isNotEmpty ?? false) ||
          (message.stickerUrl?.isNotEmpty ?? false);
      return matchesSearch && (!_showSharedMediaOnly || hasSharedContent);
    }).toList();

    return Scaffold(
      backgroundColor: theme.background,
      body: Stack(
        children: [
          if (theme.showDoodle)
            Positioned.fill(
              child: CustomPaint(
                painter: ChatDoodlePainter(color: theme.doodleColor),
              ),
            ),
          Column(
            children: [
              Expanded(
                child: _isLoading
                    ? _buildMessageSkeleton(theme)
                    : displayedMessages.isEmpty
                        ? _buildEmptyMessages(
                            theme,
                            filtered: _messages.isNotEmpty &&
                                (searchQuery.isNotEmpty ||
                                    _showSharedMediaOnly),
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            physics: const BouncingScrollPhysics(
                              parent: AlwaysScrollableScrollPhysics(),
                            ),
                            padding: EdgeInsets.fromLTRB(
                              12,
                              topPadding +
                                  headerHeight +
                                  (_pinnedMessage != null ? 62 : 12),
                              12,
                              14,
                            ),
                            itemCount: displayedMessages.length +
                                (_hasOlderMessages ? 1 : 0),
                            itemBuilder: (context, row) {
                              if (_hasOlderMessages && row == 0) {
                                return Center(
                                  child: TextButton(
                                    onPressed: _loadingMessages
                                        ? null
                                        : () => _loadMessages(
                                            silent: true, older: true),
                                    style: TextButton.styleFrom(
                                      foregroundColor: theme.primary,
                                    ),
                                    child: const Text(
                                      'Cargar mensajes anteriores',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                );
                              }
                              final i = row - (_hasOlderMessages ? 1 : 0);
                              final msg = displayedMessages[i];
                              final isMine = msg.senderId == _currentUserId;
                              final previous =
                                  i > 0 ? displayedMessages[i - 1] : null;
                              final next = i < displayedMessages.length - 1
                                  ? displayedMessages[i + 1]
                                  : null;
                              final isFirstInGroup = previous == null ||
                                  !_continuesMessageGroup(previous, msg);
                              final isLastInGroup = next == null ||
                                  !_continuesMessageGroup(msg, next);
                              final showDateDivider = previous == null ||
                                  !DateUtils.isSameDay(
                                    previous.createdAt.toLocal(),
                                    msg.createdAt.toLocal(),
                                  );

                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (showDateDivider)
                                    _buildMessageDateDivider(
                                        msg.createdAt, theme),
                                  _MessageBubble(
                                    message: msg,
                                    isMine: isMine,
                                    isGroup: widget.conversation.isGroup,
                                    isFirstInGroup: isFirstInGroup,
                                    isLastInGroup: isLastInGroup,
                                    formatTime: _formatTime,
                                    theme: theme,
                                    currentUserId: _currentUserId ?? '',
                                    mediaToken: _mediaAuthToken,
                                    onDoubleTap: () =>
                                        _toggleReaction(msg.id, '❤️'),
                                    onLongPress: () => _showMessageOptions(msg),
                                    onSecondaryTap: (pos) =>
                                        _showDesktopContextMenu(pos, msg),
                                    onSwipeReply: () => _startReplying(msg),
                                    onReactionTap: (emoji) =>
                                        _toggleReaction(msg.id, emoji),
                                    onStickerTap: msg.stickerUrl != null
                                        ? () =>
                                            _openMediaViewer(msg.stickerUrl!)
                                        : null,
                                    onMediaTap: (msg.mediaUrl != null &&
                                            msg.mediaUrl!.isNotEmpty)
                                        ? () {
                                            final headers = _mediaAuthToken ==
                                                        null ||
                                                    _mediaAuthToken!.isEmpty ||
                                                    !UrlHelper
                                                        .isPrivateDmMediaUrl(
                                                            msg.mediaUrl)
                                                ? null
                                                : <String, String>{
                                                    'Authorization':
                                                        'Bearer $_mediaAuthToken',
                                                  };
                                            _openMediaViewer(
                                              msg.mediaUrl!,
                                              headers: headers,
                                            );
                                          }
                                        : null,
                                    contextMessages: _messages,
                                    onScrollToMessage: _scrollToMessage,
                                  ),
                                ],
                              );
                            },
                          ),
              ),
              if (_showStickers) ...[
                Builder(builder: (context) {
                  final media = MediaQuery.of(context);
                  final expandedStickerHeight = (media.size.height * 0.54 -
                          media.viewInsets.bottom * 0.35)
                      .clamp(280.0, 500.0)
                      .toDouble();
                  return Listener(
                    onPointerDown: (event) {
                      _stickerPanelDragStartY = event.position.dy;
                    },
                    onPointerUp: (event) {
                      final startY = _stickerPanelDragStartY;
                      _stickerPanelDragStartY = null;
                      if (startY == null) return;
                      final dragDistance = event.position.dy - startY;
                      if (dragDistance < -32 && !_stickersExpanded) {
                        setState(() => _stickersExpanded = true);
                      } else if (dragDistance > 40 && _stickersExpanded) {
                        setState(() => _stickersExpanded = false);
                      }
                    },
                    onPointerCancel: (_) => _stickerPanelDragStartY = null,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      height: _stickersExpanded ? expandedStickerHeight : 230,
                      decoration: BoxDecoration(
                        color: theme.appBarBg,
                        border: Border(
                          top: BorderSide(color: theme.inputBorder, width: 0.8),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      child: Column(
                        children: [
                          Semantics(
                            label: 'Desliza hacia arriba para ampliar stickers',
                            child: Container(
                              width: 34,
                              height: 4,
                              margin: const EdgeInsets.only(bottom: 5),
                              decoration: BoxDecoration(
                                color: headerSub.withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              AdaptiveIcon(Icons.sticky_note_2_rounded,
                                  size: 16, color: theme.primary),
                              const SizedBox(width: 6),
                              Text(
                                'Stickers de Kirux',
                                style: TextStyle(
                                  color: theme.primary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                              const Spacer(),
                              GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const StickerCreatorScreen(),
                                    ),
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color:
                                        theme.primary.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color:
                                          theme.primary.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AdaptiveIcon(Icons.brush_rounded,
                                          size: 13, color: theme.primary),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Crear',
                                        style: TextStyle(
                                          color: theme.primary,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                icon: AdaptiveIcon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: headerSub,
                                ),
                                onPressed: () => setState(() {
                                  _showStickers = false;
                                  _stickersExpanded = false;
                                }),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Expanded(
                            child: StickerLibraryPicker(
                              onSelected: (sticker) => _sendSticker(
                                sticker['url']?.toString() ?? '',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
              _buildFloatingComposer(theme, headerFg, headerSub),
            ],
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildGlassHeader(
                  theme,
                  topPadding: topPadding,
                  headerHeight: headerHeight,
                  headerFg: headerFg,
                  headerSub: headerSub,
                ),
                if (_pinnedMessage != null)
                  _buildPinnedBanner(theme, headerFg, headerSub),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassHeader(
    ChatTheme theme, {
    required double topPadding,
    required double headerHeight,
    required Color headerFg,
    required Color headerSub,
  }) {
    final glassTint =
        theme.appBarBg.withValues(alpha: theme.isLight ? 0.84 : 0.76);
    final hairline = theme.isLight
        ? Colors.black.withValues(alpha: 0.06)
        : Colors.white.withValues(alpha: 0.07);

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          height: topPadding + headerHeight,
          padding: EdgeInsets.fromLTRB(4, topPadding, 6, 0),
          decoration: BoxDecoration(
            color: glassTint,
            border: Border(bottom: BorderSide(color: hairline, width: 0.8)),
          ),
          child: Row(
            children: [
              if (widget.isEmbedded) ...[
                if (widget.onBack != null)
                  IconButton(
                    icon: AdaptiveIcon(Icons.close_rounded, color: headerFg),
                    tooltip: 'Cerrar panel',
                    onPressed: widget.onBack,
                  )
                else
                  const SizedBox(width: 12),
              ] else
                IconButton(
                  icon: AdaptiveIcon(
                    Icons.arrow_back_ios_new_rounded,
                    color: headerFg,
                    size: 20,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              Expanded(
                child: _isSearching
                    ? TextField(
                        controller: _searchController,
                        autofocus: true,
                        style: TextStyle(color: headerFg, fontSize: 15),
                        decoration: InputDecoration(
                          hintText: 'Buscar en la conversación...',
                          hintStyle: TextStyle(
                            color: headerSub.withValues(alpha: 0.7),
                          ),
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                        onChanged: (_) => setState(() {}),
                      )
                    : InkWell(
                        onTap: widget.conversation.isGroup
                            ? () => _showSpaceInfoSheet(context)
                            : () => _openOtherProfile(context),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 6,
                            horizontal: 4,
                          ),
                          child: Row(
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  CircleAvatar(
                                    radius: 19,
                                    backgroundColor:
                                        theme.primary.withValues(alpha: 0.16),
                                    backgroundImage: widget.conversation
                                            .otherAvatarUrl.isNotEmpty
                                        ? CachedNetworkImageProvider(
                                            widget.conversation.otherAvatarUrl)
                                        : null,
                                    onBackgroundImageError: (_, __) {},
                                    child: widget
                                            .conversation.otherAvatarUrl.isEmpty
                                        ? (widget.conversation.isGroup
                                            ? AdaptiveIcon(
                                                Icons.groups_rounded,
                                                color: theme.primary,
                                                size: 20,
                                              )
                                            : Text(
                                                widget
                                                        .conversation
                                                        .otherUsername
                                                        .isNotEmpty
                                                    ? widget.conversation
                                                        .otherUsername[0]
                                                        .toUpperCase()
                                                    : '?',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  color: theme.primary,
                                                ),
                                              ))
                                        : null,
                                  ),
                                  if (!widget.conversation.isGroup &&
                                      _otherIsOnline)
                                    Positioned(
                                      right: -1,
                                      bottom: -1,
                                      child: Container(
                                        width: 11,
                                        height: 11,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF10D466),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: theme.appBarBg,
                                            width: 2,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            widget.conversation.otherUsername,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 15.5,
                                              color: headerFg,
                                              letterSpacing: -0.25,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (widget.conversation
                                            .otherIsBetatester) ...[
                                          const SizedBox(width: 4),
                                          const Tooltip(
                                            message: 'Betatester Oficial',
                                            child: AdaptiveIcon(
                                              Icons.science_rounded,
                                              size: 14,
                                              color: Color(0xFF06B6D4),
                                            ),
                                          ),
                                        ],
                                        if (widget.conversation.streakCount >
                                            0) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 1.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFE87520)
                                                  .withValues(alpha: 0.18),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              '🔥 ${widget.conversation.streakCount}',
                                              style: const TextStyle(
                                                color: Color(0xFFFF8A3D),
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 1),
                                    if (widget.conversation.isGroup)
                                      Text(
                                        '${widget.conversation.memberCount} miembros',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: headerSub,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      )
                                    else if (_otherIsTyping)
                                      Text(
                                        'Escribiendo...',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: theme.primary,
                                        ),
                                      )
                                    else
                                      Text(
                                        _otherIsOnline
                                            ? 'En línea'
                                            : 'Desconectado',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                          color: _otherIsOnline
                                              ? const Color(0xFF10D466)
                                              : headerSub,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
              IconButton(
                icon: AdaptiveIcon(
                  _isSearching ? Icons.close_rounded : Icons.search_rounded,
                  color: headerFg.withValues(alpha: 0.85),
                  size: 21,
                ),
                tooltip: 'Buscar mensajes',
                onPressed: () {
                  setState(() {
                    if (_isSearching) _searchController.clear();
                    _isSearching = !_isSearching;
                  });
                },
              ),
              PopupMenuButton<String>(
                icon: AdaptiveIcon(
                  Icons.more_horiz_rounded,
                  color: headerFg.withValues(alpha: 0.85),
                  size: 22,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                color: theme.isLight ? Colors.white : const Color(0xFF182026),
                onSelected: (val) async {
                  if (val == 'theme') {
                    _showChatSettings(context);
                  } else if (val == 'report') {
                    _showReportDialog();
                  } else if (val == 'space_info') {
                    _showSpaceInfoSheet(context);
                  } else if (val == 'block_user') {
                    await _confirmBlockUser();
                  } else if (val == 'view_profile') {
                    _openOtherProfile(context);
                  } else if (val == 'shared_media') {
                    setState(
                        () => _showSharedMediaOnly = !_showSharedMediaOnly);
                  }
                },
                itemBuilder: (_) {
                  final menuText =
                      theme.isLight ? const Color(0xFF0F172A) : Colors.white;
                  final menuIcon =
                      theme.isLight ? const Color(0xFF475569) : Colors.white70;
                  return [
                    if (!widget.conversation.isGroup)
                      PopupMenuItem(
                        value: 'view_profile',
                        child: Row(
                          children: [
                            AdaptiveIcon(Icons.person_rounded,
                                color: menuIcon, size: 18),
                            const SizedBox(width: 10),
                            Text('Ver perfil',
                                style: TextStyle(color: menuText)),
                          ],
                        ),
                      ),
                    if (widget.conversation.isGroup)
                      PopupMenuItem(
                        value: 'space_info',
                        child: Row(
                          children: [
                            AdaptiveIcon(Icons.groups_rounded,
                                color: menuIcon, size: 18),
                            const SizedBox(width: 10),
                            Text('Gestionar grupo',
                                style: TextStyle(color: menuText)),
                          ],
                        ),
                      ),
                    PopupMenuItem(
                      value: 'shared_media',
                      child: Row(
                        children: [
                          AdaptiveIcon(
                            _showSharedMediaOnly
                                ? Icons.forum_rounded
                                : Icons.perm_media_rounded,
                            color: menuIcon,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            _showSharedMediaOnly
                                ? 'Ver todos los mensajes'
                                : 'Archivos compartidos',
                            style: TextStyle(color: menuText),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'theme',
                      child: Row(
                        children: [
                          AdaptiveIcon(Icons.palette_rounded,
                              color: theme.primary, size: 18),
                          const SizedBox(width: 10),
                          Text('Tema del chat',
                              style: TextStyle(color: menuText)),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'report',
                      child: Row(
                        children: [
                          AdaptiveIcon(Icons.flag_rounded,
                              color: Colors.redAccent, size: 18),
                          SizedBox(width: 10),
                          Text(
                            'Reportar chat',
                            style: TextStyle(
                              color: Colors.redAccent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!widget.conversation.isGroup)
                      const PopupMenuItem(
                        value: 'block_user',
                        child: Row(
                          children: [
                            AdaptiveIcon(Icons.block_rounded,
                                color: Color(0xFFFF3D71), size: 18),
                            SizedBox(width: 10),
                            Text(
                              'Bloquear usuario',
                              style: TextStyle(
                                color: Color(0xFFFF3D71),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ];
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPinnedBanner(
    ChatTheme theme,
    Color headerFg,
    Color headerSub,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: LiquidGlassSurface(
        borderRadius: 16,
        useNativeGlass: false,
        tintColor: theme.appBarBg.withValues(alpha: theme.isLight ? 0.9 : 0.84),
        borderColor: theme.primary.withValues(alpha: 0.28),
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        child: Row(
          children: [
            AdaptiveIcon(Icons.push_pin_rounded,
                color: theme.primary, size: 15),
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: () => _scrollToMessage(_pinnedMessage!.id),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mensaje fijado',
                      style: TextStyle(
                        color: theme.primary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      _pinnedMessage!.content.isNotEmpty
                          ? _pinnedMessage!.content
                          : '📷 Sticker',
                      style: TextStyle(color: headerFg, fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              icon:
                  AdaptiveIcon(Icons.close_rounded, color: headerSub, size: 16),
              tooltip: 'Desfijar',
              visualDensity: VisualDensity.compact,
              onPressed: () => _togglePin(_pinnedMessage!),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingComposer(
    ChatTheme theme,
    Color headerFg,
    Color headerSub,
  ) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_replyingTo != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: LiquidGlassSurface(
                  borderRadius: 16,
                  useNativeGlass: false,
                  tintColor: theme.appBarBg
                      .withValues(alpha: theme.isLight ? 0.92 : 0.86),
                  borderColor: theme.primary.withValues(alpha: 0.3),
                  padding: const EdgeInsets.fromLTRB(12, 7, 4, 7),
                  child: Row(
                    children: [
                      AdaptiveIcon(Icons.reply_rounded,
                          color: theme.primary, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Respondiendo a ${_replyingTo!.senderUsername ?? (_replyingTo!.senderId == _currentUserId ? 'ti mismo' : 'usuario')}',
                              style: TextStyle(
                                color: theme.primary,
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                              ),
                            ),
                            Text(
                              _replyingTo!.content.isNotEmpty
                                  ? _replyingTo!.content
                                  : (_replyingTo!.isVoice
                                      ? '🎤 Nota de voz'
                                      : '📷 Sticker'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: theme.textOther.withValues(alpha: 0.85),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: AdaptiveIcon(Icons.close_rounded,
                            size: 16, color: headerSub),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => _replyingTo = null),
                      ),
                    ],
                  ),
                ),
              ),
            if (_editingMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: LiquidGlassSurface(
                  borderRadius: 16,
                  useNativeGlass: false,
                  tintColor: theme.primary.withValues(alpha: 0.14),
                  borderColor: theme.primary.withValues(alpha: 0.35),
                  padding: const EdgeInsets.fromLTRB(12, 7, 4, 7),
                  child: Row(
                    children: [
                      AdaptiveIcon(Icons.edit_rounded,
                          color: theme.primary, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Editando mensaje',
                              style: TextStyle(
                                color: theme.primary,
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                              ),
                            ),
                            Text(
                              _editingMessage!.content,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: theme.textOther.withValues(alpha: 0.85),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: AdaptiveIcon(Icons.close_rounded,
                            size: 16, color: headerSub),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          setState(() {
                            _editingMessage = null;
                            _controller.clear();
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
            LiquidGlassSurface(
              borderRadius: 28,
              useNativeGlass: false,
              tintColor:
                  theme.inputBg.withValues(alpha: theme.isLight ? 0.94 : 0.86),
              borderColor: theme.inputBorder.withValues(alpha: 0.85),
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withValues(alpha: theme.isLight ? 0.07 : 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    icon: AdaptiveIcon(
                      _showStickers
                          ? Icons.keyboard_rounded
                          : Icons.sticky_note_2_rounded,
                      color: _showStickers ? theme.primary : headerSub,
                      size: 21,
                    ),
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Stickers',
                    onPressed: () {
                      final showStickers = !_showStickers;
                      if (showStickers) _focusNode.unfocus();
                      setState(() {
                        _showStickers = showStickers;
                        if (!showStickers) _stickersExpanded = false;
                      });
                    },
                  ),
                  IconButton(
                    icon: AdaptiveIcon(
                      Icons.add_photo_alternate_outlined,
                      color: headerSub,
                      size: 21,
                    ),
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Enviar foto o vídeo',
                    onPressed: _pickAndSendMedia,
                  ),
                  Expanded(
                    child: Focus(
                      onKeyEvent: (node, event) {
                        if (event is KeyDownEvent) {
                          if (event.logicalKey == LogicalKeyboardKey.enter &&
                              !HardwareKeyboard.instance.isShiftPressed) {
                            _send();
                            return KeyEventResult.handled;
                          }
                          if (event.logicalKey == LogicalKeyboardKey.escape) {
                            if (_editingMessage != null) {
                              setState(() {
                                _editingMessage = null;
                                _controller.clear();
                              });
                              return KeyEventResult.handled;
                            }
                            if (_replyingTo != null) {
                              setState(() => _replyingTo = null);
                              return KeyEventResult.handled;
                            }
                          }
                        }
                        return KeyEventResult.ignored;
                      },
                      child: TextField(
                        controller: _controller,
                        focusNode: _focusNode,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        maxLines: 4,
                        minLines: 1,
                        style: TextStyle(
                          fontSize: 15,
                          color: theme.textOther,
                          height: 1.35,
                        ),
                        decoration: InputDecoration(
                          hintText: _editingMessage != null
                              ? 'Edita tu mensaje...'
                              : 'Mensaje...',
                          hintStyle: TextStyle(
                            color: theme.timeOtherColor,
                            fontSize: 15,
                          ),
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _controller,
                    builder: (context, value, _) {
                      final hasContent = value.text.trim().isNotEmpty;
                      final active = hasContent && !_isSending;
                      return Tooltip(
                        message: _editingMessage != null
                            ? 'Guardar cambios'
                            : 'Enviar mensaje',
                        child: Semantics(
                          button: true,
                          label: _editingMessage != null
                              ? 'Guardar cambios'
                              : 'Enviar mensaje',
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.easeOutCubic,
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: active
                                    ? theme.primary
                                    : headerSub.withValues(alpha: 0.16),
                                shape: BoxShape.circle,
                                boxShadow: active
                                    ? [
                                        BoxShadow(
                                          color: theme.primary
                                              .withValues(alpha: 0.34),
                                          blurRadius: 12,
                                          offset: const Offset(0, 3),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: _isSending ? null : _send,
                                  customBorder: const CircleBorder(),
                                  child: Center(
                                    child: _isSending
                                        ? SizedBox(
                                            width: 17,
                                            height: 17,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: theme.textMine,
                                            ),
                                          )
                                        : AdaptiveIcon(
                                            _editingMessage != null
                                                ? Icons.check_rounded
                                                : Icons.arrow_upward_rounded,
                                            color: active
                                                ? theme.textMine
                                                : headerSub.withValues(
                                                    alpha: 0.55),
                                            size: 20,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ParsedMessageContent {
  final String? replyAuthor;
  final String? replySnippet;
  final String mainBody;

  _ParsedMessageContent(
      {this.replyAuthor, this.replySnippet, required this.mainBody});

  static _ParsedMessageContent parse(
    MessageModel message, {
    List<MessageModel>? contextMessages,
    String? currentUserId,
  }) {
    if ((message.replyToId != null && message.replyToId!.isNotEmpty) ||
        (message.replyContent != null && message.replyContent!.isNotEmpty)) {
      String? author = message.replySenderUsername;
      String? snippet = message.replyContent;

      if ((author == null ||
              author.isEmpty ||
              snippet == null ||
              snippet.isEmpty) &&
          contextMessages != null) {
        final original = contextMessages.cast<MessageModel?>().firstWhere(
              (m) => m?.id == message.replyToId,
              orElse: () => null,
            );
        if (original != null) {
          if (author == null || author.isEmpty) {
            author = original.senderUsername ??
                (original.senderId == currentUserId ? 'Tú' : 'Usuario');
          }
          if (snippet == null || snippet.isEmpty) {
            if (original.content.trim().isNotEmpty) {
              snippet = original.content.trim();
            } else if (original.isVoice) {
              snippet = '🎤 Nota de voz';
            } else if (original.isSticker) {
              snippet = '📷 Sticker';
            } else {
              snippet = '📎 Archivo adjunto';
            }
          }
        }
      }

      return _ParsedMessageContent(
        replyAuthor:
            (author != null && author.isNotEmpty) ? author : 'Mensaje citado',
        replySnippet: (snippet != null && snippet.isNotEmpty)
            ? snippet
            : 'Respuesta a mensaje',
        mainBody: message.content,
      );
    }

    final raw = message.content;
    if (raw.startsWith('↪️ Respondiendo a ') ||
        raw.startsWith('↪ Respondiendo a ')) {
      final firstLineEnd = raw.indexOf('\n');
      if (firstLineEnd != -1) {
        final header = raw.substring(0, firstLineEnd);
        final body = raw.substring(firstLineEnd + 1);
        final match = RegExp(r'^(?:↪️|↪)\s*Respondiendo a\s+(.*?):\s*"(.*?)"$')
            .firstMatch(header);
        if (match != null) {
          return _ParsedMessageContent(
            replyAuthor: match.group(1),
            replySnippet: match.group(2),
            mainBody: body,
          );
        } else {
          final authorPart = header
              .replaceFirst(RegExp(r'^(?:↪️|↪)\s*Respondiendo a\s+'), '')
              .split(':')[0]
              .trim();
          return _ParsedMessageContent(
            replyAuthor: authorPart.isNotEmpty ? authorPart : 'Usuario',
            replySnippet: '',
            mainBody: body,
          );
        }
      }
    }
    return _ParsedMessageContent(mainBody: raw);
  }
}

class _QuotedReplyCard extends StatelessWidget {
  final String author;
  final String snippet;
  final bool isMine;
  final ChatTheme theme;
  final VoidCallback? onTap;

  const _QuotedReplyCard({
    required this.author,
    required this.snippet,
    required this.isMine,
    required this.theme,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isMine
        ? Colors.black.withValues(alpha: theme.isLight ? 0.10 : 0.18)
        : (theme.isLight
            ? Colors.black.withValues(alpha: 0.045)
            : Colors.white.withValues(alpha: 0.06));
    final accentBar =
        isMine ? theme.textMine.withValues(alpha: 0.6) : theme.primary;
    final authorColor = isMine ? theme.textMine : theme.primary;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(11),
          border: Border(
            left: BorderSide(
              color: accentBar,
              width: 3,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: authorColor,
                fontWeight: FontWeight.w800,
                fontSize: 11.5,
              ),
            ),
            if (snippet.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                snippet,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isMine
                      ? theme.textMine.withValues(alpha: 0.78)
                      : theme.textOther.withValues(alpha: 0.76),
                  fontSize: 11.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SmoothSwipeToReply extends StatefulWidget {
  final Widget child;
  final VoidCallback onSwipeReply;
  final ChatTheme theme;

  const _SmoothSwipeToReply({
    super.key,
    required this.child,
    required this.onSwipeReply,
    required this.theme,
  });

  @override
  State<_SmoothSwipeToReply> createState() => _SmoothSwipeToReplyState();
}

class _SmoothSwipeToReplyState extends State<_SmoothSwipeToReply>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _animation;
  double _dragOffset = 0.0;
  bool _hasTriggeredHaptic = false;
  static const double _replyThreshold = 46.0;
  static const double _maxDragOffset = 72.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _animation = Tween<double>(begin: 0.0, end: 0.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    )..addListener(() {
        setState(() {
          _dragOffset = _animation.value;
        });
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (details.primaryDelta == null) return;
    final newOffset = _dragOffset + details.primaryDelta! * 0.55;
    if (newOffset < 0) {
      _dragOffset = 0;
      return;
    }
    _dragOffset = math.min(newOffset, _maxDragOffset);

    if (_dragOffset >= _replyThreshold && !_hasTriggeredHaptic) {
      HapticFeedback.lightImpact();
      _hasTriggeredHaptic = true;
    } else if (_dragOffset < _replyThreshold && _hasTriggeredHaptic) {
      _hasTriggeredHaptic = false;
    }
    setState(() {});
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    if (_dragOffset >= _replyThreshold) {
      widget.onSwipeReply();
    }
    _animateBack();
  }

  void _onHorizontalDragCancel() {
    _animateBack();
  }

  void _animateBack() {
    _hasTriggeredHaptic = false;
    _animation = Tween<double>(begin: _dragOffset, end: 0.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _controller.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_dragOffset / _replyThreshold).clamp(0.0, 1.0);
    final theme = widget.theme;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: _onHorizontalDragUpdate,
      onHorizontalDragEnd: _onHorizontalDragEnd,
      onHorizontalDragCancel: _onHorizontalDragCancel,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.centerLeft,
        children: [
          if (_dragOffset > 2.0)
            Positioned(
              left: math.max(6.0, (_dragOffset * 0.42) - 14.0),
              child: Opacity(
                opacity: progress,
                child: Transform.scale(
                  scale: 0.5 + (0.55 * progress),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: progress >= 1.0
                          ? theme.primary
                          : theme.primary.withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                      boxShadow: progress >= 1.0
                          ? [
                              BoxShadow(
                                color: theme.primary.withValues(alpha: 0.4),
                                blurRadius: 8,
                                spreadRadius: 1,
                              ),
                            ]
                          : null,
                    ),
                    child: AdaptiveIcon(
                      Icons.reply_rounded,
                      color: progress >= 1.0 ? Colors.black : theme.primary,
                      size: 18,
                    ),
                  ),
                ),
              ),
            ),
          Transform.translate(
            offset: Offset(_dragOffset, 0),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final MessageModel message;
  final bool isMine;
  final bool isGroup;
  final bool isFirstInGroup;
  final bool isLastInGroup;
  final String Function(DateTime) formatTime;
  final ChatTheme theme;
  final String currentUserId;
  final String? mediaToken;
  final VoidCallback onDoubleTap;
  final VoidCallback onLongPress;
  final Function(Offset)? onSecondaryTap;
  final VoidCallback? onSwipeReply;
  final Function(String emoji)? onReactionTap;
  final VoidCallback? onStickerTap;
  final VoidCallback? onMediaTap;
  final List<MessageModel>? contextMessages;
  final Function(String messageId)? onScrollToMessage;

  const _MessageBubble({
    required this.message,
    required this.isMine,
    this.isGroup = false,
    required this.isFirstInGroup,
    required this.isLastInGroup,
    required this.formatTime,
    required this.theme,
    required this.currentUserId,
    this.mediaToken,
    required this.onDoubleTap,
    required this.onLongPress,
    this.onSecondaryTap,
    this.onSwipeReply,
    this.onReactionTap,
    this.onStickerTap,
    this.onMediaTap,
    this.contextMessages,
    this.onScrollToMessage,
  });

  @override
  Widget build(BuildContext context) {
    final mediaHeaders = mediaToken == null ||
            mediaToken!.isEmpty ||
            !UrlHelper.isPrivateDmMediaUrl(message.mediaUrl)
        ? null
        : <String, String>{'Authorization': 'Bearer $mediaToken'};
    final isWhatsapp = theme.style == ChatStyle.whatsapp;
    final parsed = _ParsedMessageContent.parse(
      message,
      contextMessages: contextMessages,
      currentUserId: currentUserId,
    );

    final double tight = isWhatsapp ? 4.0 : 6.0;
    const double full = 20.0;
    final BorderRadius borderRadius = isMine
        ? BorderRadius.only(
            topLeft: const Radius.circular(full),
            topRight: Radius.circular(isFirstInGroup ? full : tight),
            bottomLeft: const Radius.circular(full),
            bottomRight: Radius.circular(isLastInGroup ? 6.0 : tight),
          )
        : BorderRadius.only(
            topLeft: Radius.circular(isFirstInGroup ? full : tight),
            topRight: const Radius.circular(full),
            bottomLeft: Radius.circular(isLastInGroup ? 6.0 : tight),
            bottomRight: const Radius.circular(full),
          );

    final isPureSticker =
        (message.stickerUrl != null && message.stickerUrl!.isNotEmpty) &&
            parsed.mainBody.trim().isEmpty &&
            parsed.replyAuthor == null;

    final bubbleWidget = GestureDetector(
      onDoubleTap: onDoubleTap,
      onLongPress: onLongPress,
      onSecondaryTapUp: onSecondaryTap != null
          ? (d) => onSecondaryTap!(d.globalPosition)
          : null,
      child: Padding(
        padding: EdgeInsets.only(
          top: isFirstInGroup ? 10 : 2.5,
          bottom: isLastInGroup ? 3 : 1,
        ),
        child: Column(
          crossAxisAlignment:
              isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment:
                  isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (!isMine) ...[
                  if (isLastInGroup)
                    Padding(
                      padding: const EdgeInsets.only(right: 7, bottom: 2),
                      child: CircleAvatar(
                        radius: 13.5,
                        backgroundColor: theme.primary.withValues(alpha: 0.15),
                        backgroundImage: (message.senderAvatar != null &&
                                message.senderAvatar!.isNotEmpty)
                            ? CachedNetworkImageProvider(message.senderAvatar!)
                            : null,
                        child: (message.senderAvatar == null ||
                                message.senderAvatar!.isEmpty)
                            ? Text(
                                message.senderUsername?.isNotEmpty == true
                                    ? message.senderUsername![0].toUpperCase()
                                    : (message.senderId.isNotEmpty
                                        ? message.senderId[0].toUpperCase()
                                        : '?'),
                                style: TextStyle(
                                  color: theme.primary,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              )
                            : null,
                      ),
                    )
                  else
                    const SizedBox(width: 34),
                ],
                Column(
                  crossAxisAlignment: isMine
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  children: [
                    Container(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * 0.74,
                      ),
                      padding: isPureSticker
                          ? const EdgeInsets.all(4)
                          : const EdgeInsets.fromLTRB(14, 10, 14, 8),
                      decoration: BoxDecoration(
                        color: isPureSticker
                            ? Colors.transparent
                            : (isMine
                                ? (theme.bubbleMineGradient == null
                                    ? theme.bubbleMine
                                    : null)
                                : theme.bubbleOther),
                        gradient: (!isPureSticker && isMine)
                            ? theme.bubbleMineGradient
                            : null,
                        borderRadius: borderRadius,
                        border: (!isPureSticker && !isMine)
                            ? Border.all(
                                color: theme.inputBorder.withValues(
                                  alpha: theme.isLight ? 0.85 : 0.45,
                                ),
                                width: 0.7,
                              )
                            : null,
                        boxShadow: isPureSticker
                            ? null
                            : [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: theme.isLight ? 0.05 : 0.14,
                                  ),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (isGroup &&
                              !isMine &&
                              isFirstInGroup &&
                              message.senderUsername != null) ...[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  message.senderUsername!,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11.5,
                                    color: theme.primary,
                                  ),
                                ),
                                if (message.senderIsBetatester) ...[
                                  const SizedBox(width: 4),
                                  const AdaptiveIcon(Icons.science_rounded,
                                      size: 12, color: Color(0xFF06B6D4)),
                                ],
                                if (message.senderIsSponsor) ...[
                                  const SizedBox(width: 4),
                                  const SponsorRoleMark(size: 9),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                          ],
                          if (parsed.replyAuthor != null)
                            _QuotedReplyCard(
                              author: parsed.replyAuthor!,
                              snippet: parsed.replySnippet ?? '',
                              isMine: isMine,
                              theme: theme,
                              onTap: (message.replyToId != null &&
                                      onScrollToMessage != null)
                                  ? () => onScrollToMessage!(message.replyToId!)
                                  : null,
                            ),
                          if (message.stickerUrl != null &&
                              message.stickerUrl!.isNotEmpty)
                            GestureDetector(
                              onTap: onStickerTap,
                              child: Container(
                                constraints: const BoxConstraints(
                                    maxHeight: 146, maxWidth: 146),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: CachedNetworkImage(
                                  imageUrl: message.stickerUrl!,
                                  fit: BoxFit.contain,
                                  placeholder: (_, __) => const SizedBox(
                                    width: 40,
                                    height: 40,
                                    child: Center(
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    ),
                                  ),
                                  errorWidget: (_, __, ___) =>
                                      const AdaptiveIcon(
                                    Icons.broken_image_rounded,
                                    color: Colors.white24,
                                    size: 36,
                                  ),
                                ),
                              ),
                            ),
                          if (message.isVoice && message.voiceUrl != null)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: VoiceMessagePlayer(
                                audioUrl: message.voiceUrl!,
                                httpHeaders: mediaHeaders,
                                durationSeconds: message.voiceDuration,
                                isMine: isMine,
                                primaryColor:
                                    isMine ? theme.textMine : theme.primary,
                                textColor:
                                    isMine ? theme.textMine : theme.textOther,
                              ),
                            ),
                          if (message.mediaUrl != null &&
                              message.mediaUrl!.isNotEmpty &&
                              !message.isVoice &&
                              !message.isSticker &&
                              (message.mediaType == 'image' ||
                                  UrlHelper.isImageUrl(message.mediaUrl)))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: GestureDetector(
                                onTap: onMediaTap,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: CachedNetworkImage(
                                    imageUrl: message.mediaUrl!,
                                    httpHeaders: mediaHeaders,
                                    width: 240,
                                    fit: BoxFit.cover,
                                    placeholder: (_, __) => Container(
                                      width: 240,
                                      height: 160,
                                      color: theme.inputBorder
                                          .withValues(alpha: 0.25),
                                      child: const Center(
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2),
                                      ),
                                    ),
                                    errorWidget: (_, __, ___) => const SizedBox(
                                      width: 180,
                                      height: 100,
                                      child: Center(
                                        child: AdaptiveIcon(
                                          Icons.broken_image_rounded,
                                          color: Colors.white54,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (message.mediaUrl != null &&
                              message.mediaUrl!.isNotEmpty &&
                              !message.isVoice &&
                              (message.mediaType == 'video' ||
                                  UrlHelper.isVideoUrl(message.mediaUrl)))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: SizedBox(
                                  width: 260,
                                  child: PostVideoPlayer(
                                    videoUrl: message.mediaUrl!,
                                    httpHeaders: mediaHeaders,
                                  ),
                                ),
                              ),
                            ),
                          if (KiruxSharedMessageCard.recognizes(
                              parsed.mainBody))
                            KiruxSharedMessageCard(
                                content: parsed.mainBody,
                                color:
                                    isMine ? theme.textMine : theme.textOther)
                          else if (parsed.mainBody.trim().isNotEmpty)
                            Text(
                              parsed.mainBody,
                              style: TextStyle(
                                color:
                                    isMine ? theme.textMine : theme.textOther,
                                fontSize: 15,
                                height: 1.38,
                                letterSpacing: -0.1,
                              ),
                            ),
                          if (!isPureSticker)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  if (message.isEdited) ...[
                                    Text(
                                      'editado · ',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontStyle: FontStyle.italic,
                                        color: isMine
                                            ? theme.timeMineColor
                                                .withValues(alpha: 0.85)
                                            : theme.timeOtherColor
                                                .withValues(alpha: 0.85),
                                      ),
                                    ),
                                  ],
                                  Text(
                                    formatTime(message.createdAt),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w500,
                                      color: isMine
                                          ? theme.timeMineColor
                                          : theme.timeOtherColor,
                                    ),
                                  ),
                                  if (isMine) ...[
                                    const SizedBox(width: 4),
                                    AdaptiveIcon(
                                      message.isRead
                                          ? Icons.done_all_rounded
                                          : Icons.done_rounded,
                                      size: 13.5,
                                      color: message.isRead
                                          ? theme.checkColor
                                          : theme.timeMineColor,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (message.reactions.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: message.reactions.entries.map((entry) {
                            final hasMine = entry.value.contains(currentUserId);
                            return GestureDetector(
                              onTap: () => onReactionTap?.call(entry.key),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 3),
                                decoration: BoxDecoration(
                                  color: hasMine
                                      ? theme.primary.withValues(alpha: 0.2)
                                      : theme.appBarBg.withValues(alpha: 0.92),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: hasMine
                                        ? theme.primary.withValues(alpha: 0.7)
                                        : theme.inputBorder,
                                    width: 0.9,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(entry.key,
                                        style: const TextStyle(fontSize: 11.5)),
                                    if (entry.value.length > 1) ...[
                                      const SizedBox(width: 3),
                                      Text(
                                        '${entry.value.length}',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: hasMine
                                              ? theme.primary
                                              : theme.textOther
                                                  .withValues(alpha: 0.8),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (onSwipeReply == null) return bubbleWidget;

    return _SmoothSwipeToReply(
      key: ValueKey(
          'msg_swipe_${message.id}_${message.createdAt.millisecondsSinceEpoch}'),
      onSwipeReply: onSwipeReply!,
      theme: theme,
      child: bubbleWidget,
    );
  }
}

class _SpaceManagementSheet extends StatefulWidget {
  final ConversationModel conversation;
  final String currentUserId;
  final VoidCallback onUpdated;
  final VoidCallback onLeft;

  const _SpaceManagementSheet({
    required this.conversation,
    required this.currentUserId,
    required this.onUpdated,
    required this.onLeft,
  });

  @override
  State<_SpaceManagementSheet> createState() => _SpaceManagementSheetState();
}

class _SpaceManagementSheetState extends State<_SpaceManagementSheet> {
  bool _isLoading = true;
  List<UserModel> _members = [];
  bool _isAdmin = false;
  String _adminId = '';

  @override
  void initState() {
    super.initState();
    _adminId = widget.conversation.adminId ?? '';
    _isAdmin = _adminId.toLowerCase() == widget.currentUserId.toLowerCase();
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    setState(() => _isLoading = true);
    try {
      final userIds = widget.conversation.memberIds;
      if (userIds.isNotEmpty) {
        final users = <UserModel>[];
        for (final id in userIds) {
          try {
            final u = await ApiService.getProfile(id);
            users.add(u);
          } catch (_) {}
        }
        if (mounted) setState(() => _members = users);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showEditInfoDialog() {
    final nameCtrl = TextEditingController(
        text:
            widget.conversation.groupName ?? widget.conversation.otherUsername);
    final descCtrl =
        TextEditingController(text: widget.conversation.groupDescription ?? '');
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dCtx, setDState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: const Color(0xFF1E293B),
          title: const Text('Editar Grupo',
              style:
                  TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Nombre del Grupo',
                  labelStyle: TextStyle(color: Color(0xFF94A3B8)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Descripción (opcional)',
                  labelStyle: TextStyle(color: Color(0xFF94A3B8)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(dCtx),
              child: const Text('Cancelar',
                  style: TextStyle(color: Color(0xFF94A3B8))),
            ),
            ElevatedButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      final newName = nameCtrl.text.trim();
                      if (newName.isEmpty) return;
                      setDState(() => isSaving = true);
                      try {
                        await ApiService.updateGroupInfo(
                          widget.conversation.id,
                          name: newName,
                          description: descCtrl.text.trim(),
                        );
                        if (!mounted) return;
                        if (dCtx.mounted) Navigator.pop(dCtx);
                        widget.onUpdated();
                        if (mounted) Navigator.pop(context);
                      } catch (e) {
                        setDState(() => isSaving = false);
                      }
                    },
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  foregroundColor: Colors.white),
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddMembersDialog() {
    final searchCtrl = TextEditingController();
    List<UserModel> candidates = [];
    final List<String> selectedToAdd = [];
    bool isSearching = false;
    bool isSubmitting = false;
    String? searchError;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dCtx, setDState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: const Color(0xFF1E293B),
          title: const Text('Añadir Miembros',
              style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16)),
          content: SizedBox(
            width: 320,
            height: 380,
            child: Column(
              children: [
                TextField(
                  controller: searchCtrl,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Buscar usuario...',
                    hintStyle:
                        const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                    prefixIcon: const AdaptiveIcon(Icons.search_rounded,
                        color: Color(0xFF94A3B8), size: 18),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onChanged: (q) async {
                    if (q.trim().isEmpty) {
                      setDState(() {
                        candidates = [];
                        searchError = null;
                        isSearching = false;
                      });
                      return;
                    }
                    setDState(() {
                      isSearching = true;
                      searchError = null;
                    });
                    try {
                      final results = await ApiService.searchUsers(q.trim());
                      final currentIds = widget.conversation.memberIds.toSet();
                      if (!dCtx.mounted) return;
                      setDState(() {
                        candidates = results
                            .where((u) => !currentIds.contains(u.id))
                            .toList();
                      });
                    } catch (_) {
                      if (!dCtx.mounted) return;
                      setDState(() {
                        candidates = [];
                        searchError =
                            'No se pudo buscar. Comprueba la conexión y reintenta.';
                      });
                    } finally {
                      if (dCtx.mounted) {
                        setDState(() => isSearching = false);
                      }
                    }
                  },
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: isSearching
                      ? const Center(
                          child: CircularProgressIndicator(
                              color: Color(0xFF6366F1)))
                      : candidates.isEmpty
                          ? Center(
                              child: Text(
                                searchError ?? 'Busca usuarios para invitarlos',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    color: Color(0xFF94A3B8), fontSize: 12),
                              ),
                            )
                          : ListView.builder(
                              itemCount: candidates.length,
                              itemBuilder: (_, idx) {
                                final u = candidates[idx];
                                final isSel = selectedToAdd.contains(u.id);
                                return ListTile(
                                  dense: true,
                                  leading: CircleAvatar(
                                    radius: 16,
                                    backgroundImage: u.avatarUrl.isNotEmpty
                                        ? CachedNetworkImageProvider(
                                            u.avatarUrl)
                                        : null,
                                    child: u.avatarUrl.isEmpty
                                        ? Text(u.username.isNotEmpty
                                            ? u.username[0].toUpperCase()
                                            : '?')
                                        : null,
                                  ),
                                  title: Text(u.username,
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold)),
                                  trailing: AdaptiveIcon(
                                    isSel
                                        ? Icons.check_circle_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    color: isSel
                                        ? const Color(0xFF6366F1)
                                        : const Color(0xFF94A3B8),
                                    size: 20,
                                  ),
                                  onTap: () {
                                    setDState(() {
                                      if (isSel) {
                                        selectedToAdd.remove(u.id);
                                      } else {
                                        selectedToAdd.add(u.id);
                                      }
                                    });
                                  },
                                );
                              },
                            ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('Cancelar',
                  style: TextStyle(color: Color(0xFF94A3B8))),
            ),
            ElevatedButton(
              onPressed: (selectedToAdd.isEmpty || isSubmitting)
                  ? null
                  : () async {
                      setDState(() => isSubmitting = true);
                      try {
                        await ApiService.addGroupMembers(
                            widget.conversation.id, selectedToAdd);
                        if (!mounted) return;
                        if (dCtx.mounted) Navigator.pop(dCtx);
                        widget.onUpdated();
                        _loadMembers();
                      } catch (_) {
                        setDState(() => isSubmitting = false);
                      }
                    },
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  foregroundColor: Colors.white),
              child: isSubmitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : Text('Añadir (${selectedToAdd.length})'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _transferAdmin(UserModel user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Transferir administración',
            style: TextStyle(color: Colors.white)),
        content: Text(
          '¿Quieres que @${user.username} pase a administrar este grupo? Dejarás de ser administrador.',
          style: const TextStyle(color: Color(0xFFCBD5E1)),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Transferir')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ApiService.transferGroupAdmin(widget.conversation.id, user.id);
      if (!mounted) return;
      setState(() {
        _adminId = user.id;
        _isAdmin = false;
      });
      widget.onUpdated();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('@${user.username} ahora administra el grupo')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('No se pudo transferir: $error'),
            backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _kickMember(UserModel user) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Expulsar Miembro',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Text('¿Deseas expulsar a @${user.username} de este grupo?',
            style: const TextStyle(color: Color(0xFF94A3B8))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar',
                  style: TextStyle(color: Color(0xFF94A3B8)))),
          ElevatedButton(
            onPressed: () => Navigator.pop(c, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white),
            child: const Text('Expulsar'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ApiService.removeGroupMember(widget.conversation.id, user.id);
      widget.onUpdated();
      _loadMembers();
    } catch (_) {}
  }

  Future<void> _leaveSpace() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Salir del Grupo',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: const Text('¿Estás seguro de que deseas salir de este grupo?',
            style: TextStyle(color: Color(0xFF94A3B8))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar',
                  style: TextStyle(color: Color(0xFF94A3B8)))),
          ElevatedButton(
            onPressed: () => Navigator.pop(c, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white),
            child: const Text('Salir'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ApiService.leaveGroup(widget.conversation.id);
      if (mounted) {
        Navigator.pop(context);
        widget.onLeft();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error al salir: $e'), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      decoration: const BoxDecoration(
        color: Color(0xFF131B2A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: const Color(0xFF6366F1).withValues(alpha: 0.2),
                backgroundImage: widget.conversation.otherAvatarUrl.isNotEmpty
                    ? CachedNetworkImageProvider(
                        widget.conversation.otherAvatarUrl)
                    : null,
                child: widget.conversation.otherAvatarUrl.isEmpty
                    ? const AdaptiveIcon(Icons.groups_rounded,
                        color: Color(0xFF818CF8), size: 28)
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.conversation.groupName ??
                          widget.conversation.otherUsername,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${widget.conversation.memberIds.length} miembros',
                      style: const TextStyle(
                          color: Color(0xFF94A3B8), fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (_isAdmin)
                IconButton(
                  icon: const AdaptiveIcon(Icons.edit_rounded,
                      color: Color(0xFF818CF8)),
                  tooltip: 'Editar grupo',
                  onPressed: _showEditInfoDialog,
                ),
            ],
          ),
          if (widget.conversation.groupDescription != null &&
              widget.conversation.groupDescription!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                widget.conversation.groupDescription!,
                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Miembros',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14)),
              TextButton.icon(
                onPressed: _showAddMembersDialog,
                icon: const AdaptiveIcon(Icons.person_add_rounded,
                    size: 16, color: Color(0xFF818CF8)),
                label: const Text('Añadir',
                    style: TextStyle(
                        color: Color(0xFF818CF8),
                        fontSize: 13,
                        fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF6366F1)))
                : ListView.separated(
                    itemCount: _members.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, color: Colors.white12),
                    itemBuilder: (_, idx) {
                      final m = _members[idx];
                      final isCreator =
                          m.id.toLowerCase() == _adminId.toLowerCase();
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 18,
                          backgroundImage: m.avatarUrl.isNotEmpty
                              ? CachedNetworkImageProvider(m.avatarUrl)
                              : null,
                          child: m.avatarUrl.isEmpty
                              ? Text(m.username.isNotEmpty
                                  ? m.username[0].toUpperCase()
                                  : '?')
                              : null,
                        ),
                        title: Text(m.username,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold)),
                        subtitle: Text(
                            m.fullName.isNotEmpty
                                ? m.fullName
                                : '@${m.username}',
                            style: const TextStyle(
                                color: Color(0xFF94A3B8), fontSize: 11.5)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isCreator)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF6366F1)
                                      .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text('Admin',
                                    style: TextStyle(
                                        color: Color(0xFFA5B4FC),
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold)),
                              ),
                            if (_isAdmin && m.id != widget.currentUserId) ...[
                              const SizedBox(width: 6),
                              if (m.id.toLowerCase() != _adminId.toLowerCase())
                                IconButton(
                                  icon: const AdaptiveIcon(
                                      Icons.admin_panel_settings_rounded,
                                      color: Color(0xFF34D399),
                                      size: 18),
                                  tooltip: 'Transferir administración',
                                  onPressed: () => _transferAdmin(m),
                                ),
                              IconButton(
                                icon: const AdaptiveIcon(
                                    Icons.person_remove_rounded,
                                    color: Colors.redAccent,
                                    size: 18),
                                tooltip: 'Expulsar',
                                onPressed: () => _kickMember(m),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: _leaveSpace,
            icon: const AdaptiveIcon(Icons.logout_rounded, size: 18),
            label: const Text('Salir del Grupo',
                style: TextStyle(fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent.withValues(alpha: 0.15),
              foregroundColor: Colors.redAccent,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: Colors.redAccent)),
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }
}

class CreateGroupSheet extends StatefulWidget {
  final AppColors colors;
  final String currentUserId;
  final Function(ConversationModel) onGroupCreated;

  const CreateGroupSheet({
    super.key,
    required this.colors,
    required this.currentUserId,
    required this.onGroupCreated,
  });

  @override
  State<CreateGroupSheet> createState() => CreateGroupSheetState();
}

class CreateGroupSheetState extends State<CreateGroupSheet> {
  final _nameController = TextEditingController();
  final _searchController = TextEditingController();
  final List<UserModel> _selectedUsers = [];
  List<UserModel> _users = [];
  bool _isLoading = true;
  bool _isCreating = false;
  String? _searchError;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _loadInitialUsers();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _loadInitialUsers() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _searchError = null;
      });
    }
    try {
      if (widget.currentUserId.isNotEmpty) {
        final following = await ApiService.getFollowing(widget.currentUserId);
        if (mounted) setState(() => _users = following);
      }
      if (_users.isEmpty) {
        final search = await ApiService.getSuggestedUsers();
        if (mounted) {
          setState(() => _users =
              search.where((u) => u.id != widget.currentUserId).toList());
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _users = [];
          _searchError = 'No se pudieron cargar usuarios. Revisa tu conexión.';
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    if (mounted) {
      setState(() => _searchError = null);
    }
    _searchDebounce = Timer(const Duration(milliseconds: 300), () async {
      if (!mounted) return;
      final q = query.trim();
      if (q.isEmpty) {
        _loadInitialUsers();
        return;
      }
      setState(() {
        _isLoading = true;
        _searchError = null;
      });
      try {
        final results = await ApiService.searchUsers(q);
        if (mounted) {
          setState(() {
            _users =
                results.where((u) => u.id != widget.currentUserId).toList();
          });
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            _users = [];
            _searchError =
                'No se pudo buscar. Comprueba la conexión y reintenta.';
          });
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    });
  }

  Future<void> _createConversation() async {
    if (_isCreating) return;
    final name = _nameController.text.trim();
    final isGroup = _selectedUsers.length > 1;
    if (_selectedUsers.isEmpty || (isGroup && name.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'Selecciona una persona para iniciar un MD o varias para crear un grupo'),
            backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _isCreating = true);
    try {
      final ConversationModel conversation;
      if (isGroup) {
        final memberIds = _selectedUsers.map((u) => u.id).toList();
        final group = await ApiService.createGroupConversation(
          name: name,
          memberIds: memberIds,
        );
        if (group == null) throw Exception('No se pudo crear el grupo');
        conversation = group;
      } else {
        conversation = await ApiService.startConversation(
          _selectedUsers.single.id,
          widget.currentUserId,
        );
      }
      if (mounted) {
        Navigator.pop(context);
        widget.onGroupCreated(conversation);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('No se pudo iniciar la conversación: $e'),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      padding: EdgeInsets.fromLTRB(18, 12, 18, 18 + bottomInset),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        border: Border.all(color: colors.border.withValues(alpha: 0.3)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selectedUsers.length == 1
                          ? 'Nuevo mensaje'
                          : _selectedUsers.length > 1
                              ? 'Nuevo grupo'
                              : 'Nuevo MD o grupo',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        color: colors.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Busca y selecciona personas',
                      style: TextStyle(color: colors.subtext, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: AdaptiveIcon(Icons.close_rounded,
                    color: colors.subtext, size: 22),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          if (_selectedUsers.length > 1) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _nameController,
              style: TextStyle(
                  color: colors.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                filled: true,
                fillColor: colors.inputBg,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: colors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide:
                      BorderSide(color: colors.border.withValues(alpha: 0.6)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: colors.primary),
                ),
                hintText: 'Nombre del grupo',
                hintStyle: TextStyle(
                    color: colors.subtext.withValues(alpha: 0.7), fontSize: 13),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
          if (_selectedUsers.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 42,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _selectedUsers.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final u = _selectedUsers[i];
                  return Chip(
                    avatar: CircleAvatar(
                      backgroundImage: u.avatarUrl.isNotEmpty
                          ? CachedNetworkImageProvider(u.avatarUrl)
                          : null,
                      child: u.avatarUrl.isEmpty
                          ? Text(u.username.isNotEmpty
                              ? u.username[0].toUpperCase()
                              : '?')
                          : null,
                    ),
                    label: Text(u.username,
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700)),
                    deleteIcon:
                        const AdaptiveIcon(Icons.close_rounded, size: 14),
                    onDeleted: () => setState(() => _selectedUsers.removeAt(i)),
                    backgroundColor: colors.primary.withValues(alpha: 0.12),
                    labelStyle: TextStyle(color: colors.primary),
                    deleteIconColor: colors.primary,
                    side: BorderSide(
                        color: colors.primary.withValues(alpha: 0.3)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _searchController,
            style: TextStyle(color: colors.text, fontSize: 14),
            decoration: InputDecoration(
              filled: true,
              fillColor: colors.inputBg,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              prefixIcon:
                  AdaptiveIcon(Icons.search_rounded, color: colors.subtext),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Borrar búsqueda',
                      icon: AdaptiveIcon(Icons.close_rounded,
                          color: colors.subtext),
                      onPressed: () {
                        _searchController.clear();
                        _onSearchChanged('');
                      },
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: colors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide:
                    BorderSide(color: colors.border.withValues(alpha: 0.6)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: colors.primary),
              ),
              hintText: 'Buscar personas',
              hintStyle: TextStyle(
                  color: colors.subtext.withValues(alpha: 0.7), fontSize: 13),
            ),
            onChanged: _onSearchChanged,
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(color: colors.primary))
                : _users.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _searchError != null
                                    ? 'No se pudo completar la búsqueda'
                                    : (_searchController.text.trim().isEmpty
                                        ? 'No hay sugerencias por ahora'
                                        : 'No encontramos a esa persona'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: colors.text,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _searchError ??
                                    'Busca por nombre de usuario para iniciar un MD o crear un grupo.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: colors.subtext,
                                  fontSize: 12.5,
                                  height: 1.4,
                                ),
                              ),
                              if (_searchError != null ||
                                  _searchController.text.trim().isEmpty)
                                TextButton(
                                  onPressed: _searchError != null
                                      ? () => _onSearchChanged(
                                          _searchController.text)
                                      : _loadInitialUsers,
                                  child: Text(_searchError != null
                                      ? 'Reintentar'
                                      : 'Actualizar sugerencias'),
                                ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _users.length,
                        itemBuilder: (_, i) {
                          final u = _users[i];
                          final isSelected =
                              _selectedUsers.any((x) => x.id == u.id);
                          return ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            leading: CircleAvatar(
                              radius: 18,
                              backgroundImage: u.avatarUrl.isNotEmpty
                                  ? CachedNetworkImageProvider(u.avatarUrl)
                                  : null,
                              child: u.avatarUrl.isEmpty
                                  ? Text(u.username.isNotEmpty
                                      ? u.username[0].toUpperCase()
                                      : '?')
                                  : null,
                            ),
                            title: Text(
                              u.fullName.isNotEmpty ? u.fullName : u.username,
                              style: TextStyle(
                                  color: colors.text,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14),
                            ),
                            subtitle: Text('@${u.username}',
                                style: TextStyle(
                                    color: colors.subtext, fontSize: 12)),
                            trailing: AdaptiveIcon(
                              isSelected
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color:
                                  isSelected ? colors.primary : colors.subtext,
                              size: 22,
                            ),
                            onTap: () {
                              setState(() {
                                if (isSelected) {
                                  _selectedUsers
                                      .removeWhere((x) => x.id == u.id);
                                } else {
                                  _selectedUsers.add(u);
                                }
                              });
                            },
                          );
                        },
                      ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: (_isCreating ||
                    _selectedUsers.isEmpty ||
                    (_selectedUsers.length > 1 &&
                        _nameController.text.trim().isEmpty))
                ? null
                : _createConversation,
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.onPrimary,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              disabledBackgroundColor: colors.inputBg,
            ),
            child: _isCreating
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : Text(
                    _selectedUsers.length == 1
                        ? 'Iniciar MD con @${_selectedUsers.single.username}'
                        : _selectedUsers.isEmpty
                            ? 'Selecciona personas'
                            : 'Crear grupo (${_selectedUsers.length} personas)',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 15),
                  ),
          ),
        ],
      ),
    );
  }
}

class NewDmSheet extends StatefulWidget {
  final AppColors colors;
  final String currentUserId;
  final Function(ConversationModel) onChatStarted;

  const NewDmSheet({
    super.key,
    required this.colors,
    required this.currentUserId,
    required this.onChatStarted,
  });

  @override
  State<NewDmSheet> createState() => NewDmSheetState();
}

class NewDmSheetState extends State<NewDmSheet> {
  final _searchController = TextEditingController();
  List<UserModel> _users = [];
  bool _isLoading = true;
  bool _isStarting = false;
  String? _searchError;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _loadInitialUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _loadInitialUsers() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _searchError = null;
      });
    }
    try {
      if (widget.currentUserId.isNotEmpty) {
        final following = await ApiService.getFollowing(widget.currentUserId);
        if (mounted) setState(() => _users = following);
      }
      if (_users.isEmpty) {
        final search = await ApiService.getSuggestedUsers();
        if (mounted) {
          setState(() => _users =
              search.where((u) => u.id != widget.currentUserId).toList());
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _users = [];
          _searchError = 'No se pudieron cargar usuarios. Revisa tu conexión.';
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () async {
      final q = query.trim();
      if (q.isEmpty) {
        _loadInitialUsers();
        return;
      }
      setState(() {
        _isLoading = true;
        _searchError = null;
      });
      try {
        final results = await ApiService.searchUsers(q);
        if (mounted) {
          setState(() {
            _users =
                results.where((u) => u.id != widget.currentUserId).toList();
          });
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            _users = [];
            _searchError =
                'No se pudo buscar. Comprueba la conexión y reintenta.';
          });
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    });
  }

  Future<void> _startChat(UserModel target) async {
    if (_isStarting) return;
    setState(() => _isStarting = true);
    try {
      final conv =
          await ApiService.startConversation(target.id, widget.currentUserId);
      if (mounted) {
        Navigator.pop(context);
        widget.onChatStarted(conv);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error al abrir chat: $e'),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      padding: EdgeInsets.fromLTRB(18, 12, 18, 18 + bottomInset),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: colors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                  color: colors.border, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: AdaptiveIcon(Icons.person_add_alt_1_rounded,
                    color: colors.onPrimary, size: 20),
              ),
              const SizedBox(width: 10),
              Text(
                'Nuevo Mensaje Directo',
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                    color: colors.text),
              ),
              const Spacer(),
              IconButton(
                icon: AdaptiveIcon(Icons.close_rounded,
                    color: colors.subtext, size: 22),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            decoration: BoxDecoration(
              color: colors.inputBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.border.withValues(alpha: 0.6)),
            ),
            child: TextField(
              controller: _searchController,
              style: TextStyle(color: colors.text, fontSize: 13),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'Buscar por @usuario o nombre...',
                hintStyle: TextStyle(
                    color: colors.subtext.withValues(alpha: 0.7), fontSize: 12),
                icon: AdaptiveIcon(Icons.search_rounded,
                    color: colors.subtext, size: 18),
              ),
              onChanged: _onSearchChanged,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(color: colors.primary))
                : _users.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _searchError ?? 'No se encontraron usuarios',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: colors.subtext, fontSize: 13),
                            ),
                            if (_searchError != null)
                              TextButton(
                                onPressed: () =>
                                    _onSearchChanged(_searchController.text),
                                child: const Text('Reintentar'),
                              ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: _users.length,
                        itemBuilder: (_, i) {
                          final u = _users[i];
                          return ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            leading: CircleAvatar(
                              radius: 20,
                              backgroundImage: u.avatarUrl.isNotEmpty
                                  ? CachedNetworkImageProvider(u.avatarUrl)
                                  : null,
                              child: u.avatarUrl.isEmpty
                                  ? Text(u.username.isNotEmpty
                                      ? u.username[0].toUpperCase()
                                      : '?')
                                  : null,
                            ),
                            title: Text(
                              u.fullName.isNotEmpty ? u.fullName : u.username,
                              style: TextStyle(
                                  color: colors.text,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14),
                            ),
                            subtitle: Text('@${u.username}',
                                style: TextStyle(
                                    color: colors.subtext, fontSize: 12)),
                            trailing: _isStarting
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2))
                                : AdaptiveIcon(Icons.arrow_forward_ios_rounded,
                                    size: 14, color: colors.subtext),
                            onTap: _isStarting ? null : () => _startChat(u),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

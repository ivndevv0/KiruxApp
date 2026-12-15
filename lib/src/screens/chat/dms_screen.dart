import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';
import '../../services/auth/auth_service.dart';
import '../../services/api/api_service.dart';
import '../../models/chat/conversation_model.dart';
import '../../theme/app_theme.dart';
import '../stickers/sticker_creator_screen.dart';
import '../../services/system/app_refresh_service.dart';

export 'chat_screen.dart' show ChatScreen, CreateGroupSheet, NewDmSheet;

import 'chat_screen.dart' show ChatScreen, CreateGroupSheet;

class DmsScreen extends StatefulWidget {
  final String? userId;
  const DmsScreen({super.key, this.userId});
  @override
  State<DmsScreen> createState() => _DmsScreenState();
}

class _DmsScreenState extends State<DmsScreen> with WidgetsBindingObserver {
  List<ConversationModel> _convs = [];
  bool _isLoading = true;
  Timer? _pollingTimer;
  ConversationModel? _selectedConversation;
  String _filter = 'all';
  String _groupInvitePrivacy = 'everyone';
  final _searchFilterCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _loadGroupInvitePrivacy();
    _startConversationPolling();
    AppRefreshService.instance.registerListener('dms_list', () async {
      if (mounted) await _load(silent: true);
    });
  }

  Future<void> _loadGroupInvitePrivacy() async {
    try {
      final privacy = await ApiService.getGroupInvitePrivacy();
      if (mounted) setState(() => _groupInvitePrivacy = privacy);
    } catch (_) {}
  }

  void _startConversationPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (mounted && (state == null || state == AppLifecycleState.resumed)) {
        _load(silent: true);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startConversationPolling();
      _load(silent: true);
    } else {
      _pollingTimer?.cancel();
      _pollingTimer = null;
    }
  }

  @override
  void didUpdateWidget(covariant DmsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId || (_convs.isEmpty && !_isLoading)) {
      _load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppRefreshService.instance.unregisterListener('dms_list');
    _pollingTimer?.cancel();
    _searchFilterCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) setState(() => _isLoading = true);
    try {
      final auth = Provider.of<AuthService>(context, listen: false);
      String? userId =
          widget.userId ?? auth.user?['id']?.toString() ?? auth.currentUserId;
      if (userId == null || userId.isEmpty) {
        userId = await AuthService.getCurrentUserId();
      }
      if (userId == null || userId.isEmpty) {
        if (mounted && _convs.isEmpty) {
          Future.delayed(const Duration(milliseconds: 1000), () {
            if (mounted && _convs.isEmpty) _load(silent: true);
          });
        }
        return;
      }
      final data = await ApiService.getConversations(userId);
      if (mounted) {
        setState(() {
          _convs = data;
          if (_selectedConversation != null) {
            ConversationModel? found;
            for (final c in data) {
              if (c.id == _selectedConversation!.id) {
                found = c;
                break;
              }
            }
            if (found != null) _selectedConversation = found;
          }
        });
      }
    } catch (e) {
      debugPrint('DmsScreen _load error: $e');
    } finally {
      if (!silent && mounted) setState(() => _isLoading = false);
    }
  }

  void _showNewChatOptions(BuildContext context) =>
      _showCreateGroupSheet(context);

  Future<void> _showCreateGroupSheet(BuildContext context) async {
    HapticFeedback.lightImpact();
    final colors = AppColors.of(context);
    final auth = Provider.of<AuthService>(context, listen: false);
    String currentUserId =
        auth.user?['id']?.toString() ?? auth.currentUserId ?? '';
    if (currentUserId.isEmpty) {
      currentUserId = await AuthService.getCurrentUserId() ?? '';
    }
    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => CreateGroupSheet(
        colors: colors,
        currentUserId: currentUserId,
        onGroupCreated: (ConversationModel groupConv) {
          _load();
          if (MediaQuery.of(context).size.width >= 720) {
            setState(() => _selectedConversation = groupConv);
          } else {
            Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => ChatScreen(conversation: groupConv)));
          }
        },
      ),
    );
  }

  List<ConversationModel> get _filteredConvs {
    final query = _searchFilterCtrl.text.trim().toLowerCase();
    final filtered = _convs.where((c) {
      final isSpace =
          c.isGroup || (c.groupName != null && c.groupName!.trim().isNotEmpty);
      if (_filter == 'unread' && !c.hasUnread) return false;
      if (_filter == 'groups' && !isSpace) return false;
      if (_filter == 'archived' && !c.isArchived) return false;
      if (_filter != 'archived' && c.isArchived) return false;
      if (query.isNotEmpty) {
        final nameMatch = c.otherUsername.toLowerCase().contains(query) ||
            (c.groupName != null && c.groupName!.toLowerCase().contains(query));
        final lastMsgMatch = c.lastMessage.toLowerCase().contains(query);
        return nameMatch || lastMsgMatch;
      }
      return true;
    }).toList();
    filtered.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      if (a.hasUnread != b.hasUnread) return a.hasUnread ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return filtered;
  }

  String _timeLabel(DateTime date) {
    final now = DateTime.now();
    final local = date.toLocal();
    if (now.difference(local) < const Duration(minutes: 1)) return 'Ahora';
    if (DateUtils.isSameDay(now, local)) {
      final hour = local.hour.toString().padLeft(2, '0');
      final minute = local.minute.toString().padLeft(2, '0');
      return '$hour:$minute';
    }
    if (DateUtils.isSameDay(now.subtract(const Duration(days: 1)), local)) {
      return 'Ayer';
    }
    if (now.difference(local) < const Duration(days: 7)) {
      const weekdays = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
      return weekdays[local.weekday - 1];
    }
    return '${local.day}/${local.month}';
  }

  Future<void> _setConversationPreference(
    ConversationModel conv, {
    bool? isPinned,
    bool? isArchived,
    bool? isMuted,
  }) async {
    try {
      await ApiService.updateConversationPreferences(
        conv.id,
        isPinned: isPinned,
        isArchived: isArchived,
        isMuted: isMuted,
      );
      if (mounted) await _load(silent: true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.toString().replaceFirst('Exception: ', '')),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<void> _showConversationActions(ConversationModel conv) async {
    final colors = AppColors.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: colors.cardElevated,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: AdaptiveIcon(Icons.push_pin_rounded, color: colors.primary),
              title: Text(conv.isPinned ? 'Desfijar chat' : 'Fijar arriba',
                  style: TextStyle(color: colors.text)),
              onTap: () => Navigator.pop(sheetContext, 'pin'),
            ),
            ListTile(
              leading: AdaptiveIcon(
                  conv.isMuted
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_off_rounded,
                  color: colors.primary),
              title: Text(
                  conv.isMuted ? 'Activar notificaciones' : 'Silenciar chat',
                  style: TextStyle(color: colors.text)),
              onTap: () => Navigator.pop(sheetContext, 'mute'),
            ),
            ListTile(
              leading: AdaptiveIcon(Icons.archive_rounded, color: colors.primary),
              title: Text(conv.isArchived ? 'Desarchivar' : 'Archivar chat',
                  style: TextStyle(color: colors.text)),
              onTap: () => Navigator.pop(sheetContext, 'archive'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'pin') {
      await _setConversationPreference(conv, isPinned: !conv.isPinned);
    } else if (action == 'mute') {
      await _setConversationPreference(conv, isMuted: !conv.isMuted);
    } else if (action == 'archive') {
      await _setConversationPreference(conv, isArchived: !conv.isArchived);
    }
  }

  Future<void> _showGroupInvitePrivacy() async {
    const options = {
      'everyone': MapEntry(
          'Cualquiera', 'Cualquier miembro puede añadirte a un grupo.'),
      'admins': MapEntry(
          'Administradores', 'Solo los administradores pueden invitarte.'),
      'following':
          MapEntry('Personas que sigues', 'Solo quien sigas puede añadirte.'),
      'nobody': MapEntry('Nadie', 'Rechaza invitaciones a grupos.'),
    };
    final colors = AppColors.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.cardElevated,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Invitaciones a grupos',
                    style: TextStyle(
                        color: colors.text,
                        fontSize: 18,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                for (final entry in options.entries)
                  RadioListTile<String>(
                    value: entry.key,
                    groupValue: _groupInvitePrivacy,
                    activeColor: colors.primary,
                    title: Text(entry.value.key,
                        style: TextStyle(
                            color: colors.text, fontWeight: FontWeight.w700)),
                    subtitle: Text(entry.value.value,
                        style: TextStyle(color: colors.subtext, fontSize: 12)),
                    onChanged: (value) async {
                      if (value == null) return;
                      try {
                        await ApiService.setGroupInvitePrivacy(value);
                        if (!mounted || !sheetContext.mounted) return;
                        setState(() => _groupInvitePrivacy = value);
                        setSheetState(() {});
                        Navigator.pop(sheetContext);
                      } catch (error) {
                        if (!mounted || !sheetContext.mounted) return;
                        ScaffoldMessenger.of(sheetContext).showSnackBar(
                            SnackBar(
                                content: Text('No se pudo guardar: $error')));
                      }
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConversationsList(BuildContext context,
      {required bool isDesktop}) {
    final colors = AppColors.of(context);
    final textColor = colors.text;
    final subColor = colors.subtext;
    final list = _filteredConvs;
    final unreadCount = _convs.where((c) => c.hasUnread).length;
    final groupsCount = _convs.where((c) => c.isGroup).length;
    final archivedCount = _convs.where((c) => c.isArchived).length;

    return Column(
      children: [
        Container(
          padding: EdgeInsets.fromLTRB(16, isDesktop ? 16 : 8, 16, 12),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(
                bottom:
                    BorderSide(color: colors.border.withValues(alpha: 0.5))),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Text(
                    'Mensajes',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: isDesktop ? 20 : 22,
                        color: textColor,
                        letterSpacing: -0.5),
                  ),
                  if (unreadCount > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: colors.primary.withValues(alpha: 0.35)),
                      ),
                      child: Text(
                        '$unreadCount',
                        style: TextStyle(
                            color: colors.primary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900),
                      ),
                    ),
                  ],
                  const Spacer(),
                  IconButton(
                    icon: AdaptiveIcon(Icons.add_comment_rounded,
                        color: colors.primary, size: 22),
                    tooltip: 'Nuevo MD o grupo',
                    onPressed: () => _showCreateGroupSheet(context),
                  ),
                  IconButton(
                    icon: AdaptiveIcon(Icons.shield_outlined,
                        color: colors.subtext, size: 22),
                    tooltip: 'Privacidad de grupos',
                    onPressed: _showGroupInvitePrivacy,
                  ),
                  IconButton(
                    icon: AdaptiveIcon(Icons.palette_outlined,
                        color: colors.primary, size: 22),
                    tooltip: 'Creador de Stickers',
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const StickerCreatorScreen())),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchFilterCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Buscar en chats y grupos...',
                  prefixIcon: AdaptiveIcon(Icons.search_rounded,
                      color: colors.subtext, size: 20),
                  suffixIcon: _searchFilterCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const AdaptiveIcon(Icons.clear_rounded, size: 18),
                          onPressed: () => setState(_searchFilterCtrl.clear),
                        )
                      : null,
                  filled: true,
                  fillColor: colors.cardElevated,
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(color: colors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide:
                        BorderSide(color: colors.border.withValues(alpha: 0.6)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildFilterChip('all', 'Todos', colors),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                        'unread', 'No leídos ($unreadCount)', colors),
                    const SizedBox(width: 8),
                    _buildFilterChip('groups', 'Grupos ($groupsCount)', colors),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                        'archived', 'Archivados ($archivedCount)', colors),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: colors.primary,
            onRefresh: _load,
            child: _isLoading
                ? _buildConversationSkeleton(colors)
                : list.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: colors.card,
                                shape: BoxShape.circle,
                                border: Border.all(color: colors.border),
                              ),
                              child: AdaptiveIcon(
                                _searchFilterCtrl.text.trim().isNotEmpty
                                    ? Icons.search_off_rounded
                                    : _filter == 'groups'
                                        ? Icons.groups_rounded
                                        : (_filter == 'unread'
                                            ? Icons.mark_chat_unread_rounded
                                            : (_filter == 'archived'
                                                ? Icons.archive_outlined
                                                : Icons
                                                    .chat_bubble_outline_rounded)),
                                size: 34,
                                color: colors.subtext.withValues(alpha: 0.5),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _searchFilterCtrl.text.trim().isNotEmpty
                                  ? 'No se encontraron chats'
                                  : _filter == 'groups'
                                      ? 'Aún no tienes grupos'
                                      : (_filter == 'unread'
                                          ? 'Todo está al día'
                                          : (_filter == 'archived'
                                              ? 'No hay chats archivados'
                                              : 'Sin conversaciones')),
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: textColor),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _searchFilterCtrl.text.trim().isNotEmpty
                                  ? 'Prueba con otro nombre o fragmento de mensaje.'
                                  : _filter == 'groups'
                                      ? 'Crea un grupo para conversar con varias personas.'
                                      : (_filter == 'unread'
                                          ? 'Cuando recibas mensajes, aparecerán aquí.'
                                          : (_filter == 'archived'
                                              ? 'Los chats archivados se guardan aquí.'
                                              : 'Inicia un MD o crea un grupo desde el mismo buscador.')),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: subColor, fontSize: 13),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              onPressed: () {
                                if (_searchFilterCtrl.text.trim().isNotEmpty) {
                                  setState(_searchFilterCtrl.clear);
                                } else {
                                  _showCreateGroupSheet(context);
                                }
                              },
                              icon: const AdaptiveIcon(Icons.add_comment_rounded,
                                  size: 16),
                              label: Text(
                                _searchFilterCtrl.text.trim().isNotEmpty
                                    ? 'Limpiar búsqueda'
                                    : 'Nuevo MD o grupo',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 13),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: colors.primary,
                                foregroundColor: colors.onPrimary,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 10),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16)),
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        itemCount: list.length,
                        separatorBuilder: (_, __) => Divider(
                            height: 1,
                            indent: 76,
                            color: colors.divider.withValues(alpha: 0.5)),
                        itemBuilder: (context, i) {
                          final conv = list[i];
                          final isSelected =
                              isDesktop && _selectedConversation?.id == conv.id;

                          return InkWell(
                            onLongPress: () => _showConversationActions(conv),
                            onTap: () {
                              if (isDesktop) {
                                setState(() => _selectedConversation = conv);
                              } else {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) =>
                                          ChatScreen(conversation: conv)),
                                ).then((_) => _load(silent: true));
                              }
                            },
                            child: Container(
                              color: isSelected
                                  ? colors.primary.withValues(alpha: 0.12)
                                  : conv.hasUnread
                                      ? colors.primary.withValues(alpha: 0.045)
                                      : Colors.transparent,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 11),
                              child: Row(
                                children: [
                                  Stack(
                                    children: [
                                      _buildConversationAvatar(conv, colors),
                                      if (!conv.isGroup)
                                        Positioned(
                                          right: 0,
                                          bottom: 0,
                                          child: Container(
                                            width: 12,
                                            height: 12,
                                            decoration: BoxDecoration(
                                              color: conv.isOnline
                                                  ? const Color(0xFF00C853)
                                                  : colors.subtext,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                  color: colors.bg, width: 2),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                conv.otherUsername,
                                                style: TextStyle(
                                                  fontWeight: conv.hasUnread
                                                      ? FontWeight.w800
                                                      : FontWeight.w600,
                                                  fontSize: 14.5,
                                                  color: textColor,
                                                  letterSpacing: -0.2,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            if (conv.isGroup) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 5,
                                                        vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: colors.primary
                                                      .withValues(alpha: 0.12),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                  border: Border.all(
                                                      color: colors.primary
                                                          .withValues(
                                                              alpha: 0.35)),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    AdaptiveIcon(Icons.groups_rounded,
                                                        size: 10),
                                                    SizedBox(width: 3),
                                                    Text(
                                                      'Grupo',
                                                      style: TextStyle(
                                                        color: colors.primary,
                                                        fontSize: 9.5,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                            if (conv.isPinned) ...[
                                              const SizedBox(width: 5),
                                              Tooltip(
                                                message: 'Chat fijado',
                                                child: AdaptiveIcon(
                                                  Icons.push_pin_rounded,
                                                  size: 13,
                                                  color: colors.primary,
                                                ),
                                              ),
                                            ],
                                            if (conv.isMuted) ...[
                                              const SizedBox(width: 4),
                                              Tooltip(
                                                message: 'Chat silenciado',
                                                child: AdaptiveIcon(
                                                  Icons
                                                      .notifications_off_rounded,
                                                  size: 13,
                                                  color: subColor,
                                                ),
                                              ),
                                            ],
                                            if (conv.streakCount > 0) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2),
                                                decoration: BoxDecoration(
                                                  gradient:
                                                      const LinearGradient(
                                                    colors: [
                                                      Color(0xFFFF5722),
                                                      Color(0xFFFF9800)
                                                    ],
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Text('🔥',
                                                        style: TextStyle(
                                                            fontSize: 10)),
                                                    const SizedBox(width: 2),
                                                    Text(
                                                      '${conv.streakCount}',
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w900,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          conv.lastMessage.isNotEmpty
                                              ? conv.lastMessage
                                              : (conv.isGroup
                                                  ? 'Inicia la conversación en el grupo...'
                                                  : 'Inicia la conversación...'),
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: conv.hasUnread
                                                ? textColor
                                                : subColor,
                                            fontWeight: conv.hasUnread
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                            height: 1.3,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                          maxLines: 1,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        _timeLabel(conv.lastMessageAt ??
                                            conv.updatedAt),
                                        style: TextStyle(
                                          color: conv.hasUnread
                                              ? colors.primary
                                              : subColor,
                                          fontSize: 10.5,
                                          fontWeight: conv.hasUnread
                                              ? FontWeight.w800
                                              : FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      if (conv.hasUnread)
                                        Container(
                                          constraints: const BoxConstraints(
                                              minWidth: 19),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 5, vertical: 2),
                                          decoration: BoxDecoration(
                                              color: colors.primary,
                                              borderRadius:
                                                  BorderRadius.circular(10)),
                                          child: Text(
                                            conv.unreadCount > 99
                                                ? '99+'
                                                : '${conv.unreadCount}',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                                color: colors.onPrimary,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w900),
                                          ),
                                        ),
                                      PopupMenuButton<String>(
                                        tooltip: 'Opciones del chat',
                                        padding: EdgeInsets.zero,
                                        iconSize: 18,
                                        icon: AdaptiveIcon(Icons.more_horiz_rounded,
                                            color: colors.subtext),
                                        onSelected: (action) {
                                          if (action == 'pin') {
                                            _setConversationPreference(conv,
                                                isPinned: !conv.isPinned);
                                          } else if (action == 'mute') {
                                            _setConversationPreference(conv,
                                                isMuted: !conv.isMuted);
                                          } else if (action == 'archive') {
                                            _setConversationPreference(conv,
                                                isArchived: !conv.isArchived);
                                          }
                                        },
                                        itemBuilder: (_) => [
                                          PopupMenuItem(
                                              value: 'pin',
                                              child: Text(conv.isPinned
                                                  ? 'Desfijar chat'
                                                  : 'Fijar arriba')),
                                          PopupMenuItem(
                                              value: 'mute',
                                              child: Text(conv.isMuted
                                                  ? 'Activar notificaciones'
                                                  : 'Silenciar chat')),
                                          PopupMenuItem(
                                              value: 'archive',
                                              child: Text(conv.isArchived
                                                  ? 'Desarchivar'
                                                  : 'Archivar chat')),
                                        ],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ),
      ],
    );
  }

  Widget _buildConversationAvatar(ConversationModel conv, AppColors colors) {
    final fallback = Container(
      color: conv.isGroup
          ? colors.primary.withValues(alpha: 0.16)
          : colors.primary.withValues(alpha: 0.18),
      alignment: Alignment.center,
      child: conv.isGroup
          ? AdaptiveIcon(Icons.groups_rounded, color: colors.primary, size: 24)
          : Text(
              conv.otherUsername.isNotEmpty
                  ? conv.otherUsername[0].toUpperCase()
                  : '?',
              style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: colors.primary,
                  fontSize: 19,
                  letterSpacing: -0.5),
            ),
    );

    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: conv.hasUnread
              ? colors.primary.withValues(alpha: 0.6)
              : colors.border.withValues(alpha: 0.7),
          width: conv.hasUnread ? 2 : 1,
        ),
      ),
      child: ClipOval(
        child: SizedBox(
          width: 48,
          height: 48,
          child: conv.otherAvatarUrl.isNotEmpty
              ? CachedNetworkImage(
                  imageUrl: conv.otherAvatarUrl,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => fallback,
                  placeholder: (_, __) => fallback,
                )
              : fallback,
        ),
      ),
    );
  }

  Widget _buildConversationSkeleton(AppColors colors) {
    final base = colors.border.withValues(alpha: 0.32);

    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: 7,
      separatorBuilder: (_, __) => const SizedBox(height: 20),
      itemBuilder: (_, index) => Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: base, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FractionallySizedBox(
                  widthFactor: index.isEven ? 0.48 : 0.62,
                  child: Container(
                    height: 13,
                    decoration: BoxDecoration(
                      color: base,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                FractionallySizedBox(
                  widthFactor: index.isEven ? 0.76 : 0.58,
                  child: Container(
                    height: 11,
                    decoration: BoxDecoration(
                      color: base.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String key, String label, AppColors colors) {
    final isSelected = _filter == key;
    IconData icon;
    if (key == 'groups') {
      icon = Icons.groups_rounded;
    } else if (key == 'unread') {
      icon = Icons.mark_chat_unread_rounded;
    } else if (key == 'archived') {
      icon = Icons.archive_rounded;
    } else {
      icon = Icons.forum_rounded;
    }

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => setState(() => _filter = key),
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? colors.primary : colors.cardElevated,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected
                    ? colors.primary
                    : colors.border.withValues(alpha: 0.6),
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: colors.primary.withValues(alpha: 0.24),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AdaptiveIcon(
                  icon,
                  size: 15,
                  color: isSelected ? colors.onPrimary : colors.subtext,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected ? colors.onPrimary : colors.text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopPlaceholder(AppColors colors) {
    return Container(
      color: colors.bg,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    colors.primary.withValues(alpha: 0.15),
                    colors.primary.withValues(alpha: 0.1)
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: colors.border.withValues(alpha: 0.6)),
              ),
              child:
                  AdaptiveIcon(Icons.forum_outlined, size: 42, color: colors.primary),
            ),
            const SizedBox(height: 18),
            Text(
              'Tus Mensajes y Grupos',
              style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  color: colors.text),
            ),
            const SizedBox(height: 6),
            Text(
              'Selecciona una conversación del panel izquierdo o inicia una nueva.',
              style: TextStyle(fontSize: 13, color: colors.subtext),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () => _showNewChatOptions(context),
              icon: const AdaptiveIcon(Icons.add_comment_rounded, size: 16),
              label: const Text('Iniciar Conversación o Grupo',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 720;

        if (isDesktop) {
          return Scaffold(
            backgroundColor: colors.bg,
            body: Row(
              children: [
                SizedBox(
                  width: 350,
                  child: _buildConversationsList(context, isDesktop: true),
                ),
                VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: colors.border.withValues(alpha: 0.4)),
                Expanded(
                  child: _selectedConversation != null
                      ? ChatScreen(
                          key: ValueKey('chat_${_selectedConversation!.id}'),
                          conversation: _selectedConversation!,
                          isEmbedded: true,
                          onBack: () =>
                              setState(() => _selectedConversation = null),
                        )
                      : _buildDesktopPlaceholder(colors),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: colors.bg,
          body: SafeArea(
            bottom: false,
            child: _buildConversationsList(context, isDesktop: false),
          ),
          floatingActionButton: Padding(
            padding: const EdgeInsets.only(bottom: 84),
            child: FloatingActionButton.extended(
              onPressed: () => _showNewChatOptions(context),
              backgroundColor: colors.primary,
              foregroundColor: colors.onPrimary,
              elevation: 4,
              icon: const AdaptiveIcon(Icons.add_comment_rounded, size: 18),
              label: const Text('Nuevo',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            ),
          ),
        );
      },
    );
  }
}

import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:kirux/src/widgets/common/liquid_glass.dart';
import 'package:provider/provider.dart';

import '../../models/chat/conversation_model.dart';
import '../../services/api/api_service.dart';
import '../../services/auth/auth_service.dart';
import '../../services/system/app_refresh_service.dart';
import '../../theme/app_theme.dart';
import '../stickers/sticker_creator_screen.dart';
import 'chat_screen.dart' show ChatScreen, CreateGroupSheet;
import 'krix_chat_screen.dart';

export 'chat_screen.dart' show ChatScreen, CreateGroupSheet, NewDmSheet;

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
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => CreateGroupSheet(
        colors: colors,
        currentUserId: currentUserId,
        onGroupCreated: (ConversationModel groupConv) {
          _load();
          if (MediaQuery.sizeOf(context).width >= 720) {
            setState(() => _selectedConversation = groupConv);
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatScreen(conversation: groupConv),
              ),
            );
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

  bool get _shouldShowKrixCard {
    if (_filter != 'all') return false;
    final query = _searchFilterCtrl.text.trim().toLowerCase();
    if (query.isEmpty) return true;
    return 'krix ia asistente'.contains(query);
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _showConversationActions(ConversationModel conv) async {
    HapticFeedback.mediumImpact();
    final colors = AppColors.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: colors.cardElevated,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                child: Row(
                  children: [
                    Text(
                      conv.otherUsername,
                      style: TextStyle(
                        color: colors.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading:
                    AdaptiveIcon(Icons.push_pin_rounded, color: colors.primary),
                title: Text(
                  conv.isPinned ? 'Desfijar chat' : 'Fijar arriba',
                  style: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () => Navigator.pop(sheetContext, 'pin'),
              ),
              ListTile(
                leading: AdaptiveIcon(
                  conv.isMuted
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_off_rounded,
                  color: colors.primary,
                ),
                title: Text(
                  conv.isMuted ? 'Activar notificaciones' : 'Silenciar chat',
                  style: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () => Navigator.pop(sheetContext, 'mute'),
              ),
              ListTile(
                leading:
                    AdaptiveIcon(Icons.archive_rounded, color: colors.primary),
                title: Text(
                  conv.isArchived ? 'Desarchivar' : 'Archivar chat',
                  style: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () => Navigator.pop(sheetContext, 'archive'),
              ),
            ],
          ),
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Invitaciones a grupos',
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                for (final entry in options.entries)
                  RadioListTile<String>(
                    value: entry.key,
                    groupValue: _groupInvitePrivacy,
                    activeColor: colors.primary,
                    title: Text(
                      entry.value.key,
                      style: TextStyle(
                        color: colors.text,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      entry.value.value,
                      style: TextStyle(color: colors.subtext, fontSize: 12),
                    ),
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
                          SnackBar(content: Text('No se pudo guardar: $error')),
                        );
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

  void _openKrixChat() {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const KrixChatScreen()),
    );
  }

  Widget _buildHeaderIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    required AppColors colors,
    bool accent = false,
  }) {
    final bg = accent
        ? colors.primary.withValues(alpha: 0.14)
        : (colors.isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.black.withValues(alpha: 0.05));
    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 38,
            height: 38,
            child: Center(
              child: AdaptiveIcon(
                icon,
                color: accent ? colors.primary : colors.text.withValues(alpha: 0.8),
                size: 19,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKrixPinnedCard(AppColors colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: GestureDetector(
        onTap: _openKrixChat,
        child: LiquidGlassSurface(
          borderRadius: 20,
          useNativeGlass: false,
          tintColor: colors.isDark
              ? const Color(0xCC0C1712)
              : const Color(0xEFF2FBF6),
          borderColor: colors.primary.withValues(alpha: colors.isDark ? 0.28 : 0.25),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          boxShadow: [
            BoxShadow(
              color: colors.primary.withValues(alpha: colors.isDark ? 0.10 : 0.08),
              blurRadius: 18,
              offset: const Offset(0, 5),
            ),
          ],
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [colors.primary, const Color(0xFF14B8A6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/images/krix.jpeg',
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                        color: const Color(0xFF10D466),
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.bg, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Krix',
                          style: TextStyle(
                            color: colors.text,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.25,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'IA',
                            style: TextStyle(
                              color: colors.primary,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Pregunta lo que necesites al instante',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.subtext.withValues(alpha: 0.9),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AdaptiveIcon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: colors.primary.withValues(alpha: 0.8),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConversationsList(
    BuildContext context, {
    required bool isDesktop,
  }) {
    final colors = AppColors.of(context);
    final list = _filteredConvs;
    final unreadCount = _convs.where((c) => c.hasUnread).length;
    final groupsCount = _convs.where((c) => c.isGroup).length;
    final archivedCount = _convs.where((c) => c.isArchived).length;
    final showKrix = _shouldShowKrixCard;
    final searchFill = colors.isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.045);

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(18, isDesktop ? 18 : 10, 14, 10),
          child: Column(
            children: [
              Row(
                children: [
                  Text(
                    'Mensajes',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: isDesktop ? 22 : 26,
                      color: colors.text,
                      letterSpacing: -0.7,
                    ),
                  ),
                  if (unreadCount > 0) ...[
                    const SizedBox(width: 9),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$unreadCount',
                        style: TextStyle(
                          color: colors.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  _buildHeaderIconButton(
                    icon: Icons.palette_outlined,
                    tooltip: 'Creador de Stickers',
                    colors: colors,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const StickerCreatorScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildHeaderIconButton(
                    icon: Icons.shield_outlined,
                    tooltip: 'Privacidad de grupos',
                    colors: colors,
                    onTap: _showGroupInvitePrivacy,
                  ),
                  const SizedBox(width: 8),
                  _buildHeaderIconButton(
                    icon: Icons.edit_square,
                    tooltip: 'Nuevo MD o grupo',
                    colors: colors,
                    accent: true,
                    onTap: () => _showCreateGroupSheet(context),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                height: 44,
                decoration: BoxDecoration(
                  color: searchFill,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: TextField(
                  controller: _searchFilterCtrl,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(color: colors.text, fontSize: 14.5),
                  decoration: InputDecoration(
                    hintText: 'Buscar conversaciones...',
                    hintStyle: TextStyle(
                      color: colors.subtext.withValues(alpha: 0.72),
                      fontSize: 14.5,
                    ),
                    prefixIcon: Padding(
                      padding: const EdgeInsets.only(left: 12, right: 6),
                      child: AdaptiveIcon(
                        Icons.search_rounded,
                        color: colors.subtext.withValues(alpha: 0.75),
                        size: 20,
                      ),
                    ),
                    prefixIconConstraints: const BoxConstraints(minWidth: 38),
                    suffixIcon: _searchFilterCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: AdaptiveIcon(
                              Icons.cancel_rounded,
                              size: 18,
                              color: colors.subtext.withValues(alpha: 0.7),
                            ),
                            onPressed: () =>
                                setState(_searchFilterCtrl.clear),
                          )
                        : null,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  children: [
                    _buildFilterChip('all', 'Todos', colors),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      'unread',
                      unreadCount > 0 ? 'No leídos · $unreadCount' : 'No leídos',
                      colors,
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      'groups',
                      groupsCount > 0 ? 'Grupos · $groupsCount' : 'Grupos',
                      colors,
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      'archived',
                      archivedCount > 0
                          ? 'Archivados · $archivedCount'
                          : 'Archivados',
                      colors,
                    ),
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
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.only(bottom: 120),
                        children: [
                          if (showKrix) _buildKrixPinnedCard(colors),
                          _buildEmptyState(colors),
                        ],
                      )
                    : ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.only(bottom: 110),
                        itemCount: list.length + (showKrix ? 1 : 0),
                        itemBuilder: (context, rawIndex) {
                          if (showKrix && rawIndex == 0) {
                            return _buildKrixPinnedCard(colors);
                          }
                          final i = rawIndex - (showKrix ? 1 : 0);
                          final conv = list[i];
                          final isSelected =
                              isDesktop && _selectedConversation?.id == conv.id;
                          return _buildConversationRow(
                            conv,
                            colors: colors,
                            isDesktop: isDesktop,
                            isSelected: isSelected,
                            showDivider: i < list.length - 1,
                          );
                        },
                      ),
          ),
        ),
      ],
    );
  }

  Widget _buildConversationRow(
    ConversationModel conv, {
    required AppColors colors,
    required bool isDesktop,
    required bool isSelected,
    required bool showDivider,
  }) {
    final rowBg = isSelected
        ? colors.primary.withValues(alpha: 0.12)
        : Colors.transparent;

    return GestureDetector(
      onSecondaryTap: () => _showConversationActions(conv),
      child: Material(
        color: rowBg,
        child: InkWell(
          onLongPress: () => _showConversationActions(conv),
          onTap: () {
            if (isDesktop) {
              setState(() => _selectedConversation = conv);
            } else {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChatScreen(conversation: conv),
                ),
              ).then((_) => _load(silent: true));
            }
          },
          child: Column(
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                child: Row(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _buildConversationAvatar(conv, colors),
                        if (!conv.isGroup && conv.isOnline)
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 13,
                              height: 13,
                              decoration: BoxDecoration(
                                color: const Color(0xFF10D466),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: colors.bg,
                                  width: 2.2,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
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
                                    fontSize: 15.5,
                                    color: colors.text,
                                    letterSpacing: -0.25,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (conv.isGroup) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.primary.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'Grupo',
                                    style: TextStyle(
                                      color: colors.primary,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                              if (conv.isPinned) ...[
                                const SizedBox(width: 5),
                                AdaptiveIcon(
                                  Icons.push_pin_rounded,
                                  size: 13,
                                  color: colors.primary.withValues(alpha: 0.85),
                                ),
                              ],
                              if (conv.isMuted) ...[
                                const SizedBox(width: 4),
                                AdaptiveIcon(
                                  Icons.notifications_off_rounded,
                                  size: 13,
                                  color: colors.subtext.withValues(alpha: 0.7),
                                ),
                              ],
                              if (conv.streakCount > 0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE87520)
                                        .withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '🔥 ${conv.streakCount}',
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
                          const SizedBox(height: 3),
                          Text(
                            conv.lastMessage.isNotEmpty
                                ? conv.lastMessage
                                : (conv.isGroup
                                    ? 'Inicia la conversación en el grupo...'
                                    : 'Envía el primer mensaje...'),
                            style: TextStyle(
                              fontSize: 13.5,
                              color: conv.hasUnread
                                  ? colors.text.withValues(alpha: 0.9)
                                  : colors.subtext.withValues(alpha: 0.85),
                              fontWeight: conv.hasUnread
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              height: 1.25,
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _timeLabel(conv.lastMessageAt ?? conv.updatedAt),
                          style: TextStyle(
                            color: conv.hasUnread
                                ? colors.primary
                                : colors.subtext.withValues(alpha: 0.75),
                            fontSize: 11.5,
                            fontWeight: conv.hasUnread
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (conv.hasUnread)
                          Container(
                            constraints: const BoxConstraints(
                              minWidth: 21,
                              minHeight: 21,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colors.primary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Center(
                              child: Text(
                                conv.unreadCount > 99
                                    ? '99+'
                                    : '${conv.unreadCount}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: colors.onPrimary,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          )
                        else
                          const SizedBox(height: 21),
                      ],
                    ),
                  ],
                ),
              ),
              if (showDivider)
                Divider(
                  height: 0.6,
                  thickness: 0.6,
                  indent: 81,
                  endIndent: 16,
                  color: colors.isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : Colors.black.withValues(alpha: 0.06),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(AppColors colors) {
    final hasQuery = _searchFilterCtrl.text.trim().isNotEmpty;
    final IconData icon;
    final String title;
    final String subtitle;

    if (hasQuery) {
      icon = Icons.search_off_rounded;
      title = 'Sin resultados';
      subtitle = 'Prueba con otro nombre o fragmento de mensaje.';
    } else if (_filter == 'groups') {
      icon = Icons.groups_rounded;
      title = 'Aún no tienes grupos';
      subtitle = 'Crea un grupo para conversar con varias personas a la vez.';
    } else if (_filter == 'unread') {
      icon = Icons.done_all_rounded;
      title = 'Todo está al día';
      subtitle = 'Cuando recibas mensajes nuevos, aparecerán aquí.';
    } else if (_filter == 'archived') {
      icon = Icons.archive_outlined;
      title = 'Sin chats archivados';
      subtitle = 'Mantén pulsada una conversación para archivarla.';
    } else {
      icon = Icons.chat_bubble_outline_rounded;
      title = 'Sin conversaciones aún';
      subtitle = 'Inicia un mensaje directo o crea un grupo nuevo.';
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 56, 32, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: colors.isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.black.withValues(alpha: 0.04),
              shape: BoxShape.circle,
            ),
            child: AdaptiveIcon(
              icon,
              size: 30,
              color: colors.subtext.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 17,
              color: colors.text,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.subtext.withValues(alpha: 0.85),
              fontSize: 13.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: () {
              if (hasQuery) {
                setState(_searchFilterCtrl.clear);
              } else {
                _showCreateGroupSheet(context);
              }
            },
            icon: AdaptiveIcon(
              hasQuery ? Icons.close_rounded : Icons.edit_square,
              size: 16,
            ),
            label: Text(
              hasQuery ? 'Limpiar búsqueda' : 'Nuevo mensaje',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.onPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConversationAvatar(ConversationModel conv, AppColors colors) {
    final fallback = Container(
      color: colors.primary.withValues(alpha: 0.14),
      alignment: Alignment.center,
      child: conv.isGroup
          ? AdaptiveIcon(Icons.groups_rounded, color: colors.primary, size: 24)
          : Text(
              conv.otherUsername.isNotEmpty
                  ? conv.otherUsername[0].toUpperCase()
                  : '?',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: colors.primary,
                fontSize: 19,
                letterSpacing: -0.5,
              ),
            ),
    );

    return Container(
      padding: EdgeInsets.all(conv.hasUnread ? 2 : 0),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: conv.hasUnread
            ? Border.all(
                color: colors.primary.withValues(alpha: 0.75),
                width: 1.8,
              )
            : null,
      ),
      child: ClipOval(
        child: SizedBox(
          width: conv.hasUnread ? 48 : 52,
          height: conv.hasUnread ? 48 : 52,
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
    final base = colors.isDark
        ? Colors.white.withValues(alpha: 0.07)
        : Colors.black.withValues(alpha: 0.06);

    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      itemCount: 7,
      separatorBuilder: (_, __) => const SizedBox(height: 22),
      itemBuilder: (_, index) => Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: base, shape: BoxShape.circle),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FractionallySizedBox(
                  widthFactor: index.isEven ? 0.44 : 0.58,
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
                  widthFactor: index.isEven ? 0.74 : 0.56,
                  child: Container(
                    height: 11,
                    decoration: BoxDecoration(
                      color: base.withValues(alpha: 0.65),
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
    final unselectedBg = colors.isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.045);

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: GestureDetector(
        onTap: () {
          if (_filter != key) {
            HapticFeedback.selectionClick();
            setState(() => _filter = key);
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: isSelected ? colors.primary : unselectedBg,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected
                    ? colors.onPrimary
                    : colors.text.withValues(alpha: 0.8),
                letterSpacing: -0.1,
              ),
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
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: AdaptiveIcon(
                Icons.forum_outlined,
                size: 38,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Tus mensajes',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 20,
                color: colors.text,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Selecciona una conversación o inicia un chat nuevo.',
              style: TextStyle(fontSize: 13.5, color: colors.subtext),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => _showNewChatOptions(context),
              icon: const AdaptiveIcon(Icons.edit_square, size: 16),
              label: const Text(
                'Nueva conversación',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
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
                  width: 360,
                  child: _buildConversationsList(context, isDesktop: true),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 0.8,
                  color: colors.isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.07),
                ),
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
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              icon: const AdaptiveIcon(Icons.edit_square, size: 18),
              label: const Text(
                'Nuevo',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
            ),
          ),
        );
      },
    );
  }
}

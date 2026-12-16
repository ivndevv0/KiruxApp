import 'dart:async';
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../models/chat/conversation_model.dart';
import '../../../services/api/api_service.dart';
import '../admin_theme.dart';

class AdminReportsTab extends StatefulWidget {
  const AdminReportsTab({super.key});

  @override
  State<AdminReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<AdminReportsTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  List<Map<String, dynamic>> _reports = [];
  bool _isLoading = true;
  String _filter = 'pending';
  String _type = 'all';
  final _searchCtrl = TextEditingController();
  Timer? _searchDebounce;
  int _page = 1;
  int _total = 0;
  int _totalPages = 1;
  static const int _pageSize = 20;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _search(String value) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _load(resetPage: true);
    });
  }

  Future<void> _load({bool resetPage = false}) async {
    if (resetPage) _page = 1;
    setState(() => _isLoading = true);
    try {
      final result = await ApiService.getAdminReportsPage(
        status: _filter,
        type: _type,
        query: _searchCtrl.text,
        page: _page,
        limit: _pageSize,
      );
      if (mounted) {
        setState(() {
          _reports = List<Map<String, dynamic>>.from(result['reports'] as List);
          _total = result['total'] as int? ?? _reports.length;
          _totalPages = result['totalPages'] as int? ?? 1;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('No se pudieron cargar los reportes: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  Future<void> _resolve(Map<String, dynamic> r) async {
    final p = AdminPalette.of(context);
    final reportId = r['id'].toString();
    final conversationId = r['conversation_id']?.toString();
    final isChat = conversationId != null && conversationId.isNotEmpty;
    final stickerId = r['sticker_id']?.toString() ?? '';
    final isSticker = stickerId.isNotEmpty;
    final post = (r['post'] as Map?) ?? (r['posts'] as Map?) ?? {};
    final reported = (r['reported_user'] as Map?) ??
        (r['reported_user_profile'] as Map?) ??
        (post['profiles'] as Map?) ??
        (post['author'] as Map?) ??
        {};
    final reportedUsername = reported['username']?.toString() ??
        r['reported_username']?.toString() ??
        'usuario';

    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: adminDialogShape(p),
        title: Text(
          isChat
              ? 'Resolver reporte de chat'
              : (isSticker
                  ? 'Resolver reporte de sticker'
                  : 'Resolver reporte de post'),
          style: TextStyle(
            color: p.text,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Usuario reportado: @$reportedUsername',
              style: TextStyle(
                color: p.text,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Selecciona la acción disciplinaria a tomar:',
              style: TextStyle(color: p.subtext, fontSize: 12),
            ),
            const SizedBox(height: 14),
            _actionOption(
              p,
              icon: Icons.gavel_rounded,
              color: p.error,
              title: 'Banear a @$reportedUsername',
              subtitle: 'Suspende cuenta y le notifica baneo oficial',
              onTap: () => Navigator.pop(ctx, 'ban_user'),
            ),
            const SizedBox(height: 6),
            _actionOption(
              p,
              icon: Icons.delete_sweep_rounded,
              color: p.warning,
              title: isChat
                  ? 'Eliminar mensaje de chat'
                  : (isSticker
                      ? 'Retirar sticker de la biblioteca'
                      : 'Eliminar post reportado'),
              subtitle: 'Elimina el contenido y notifica al autor',
              onTap: () => Navigator.pop(
                ctx,
                isChat
                    ? 'delete_message'
                    : (isSticker ? 'delete_sticker' : 'delete_post'),
              ),
            ),
            const SizedBox(height: 6),
            _actionOption(
              p,
              icon: Icons.warning_amber_rounded,
              color: p.warning,
              title: 'Enviar advertencia oficial',
              subtitle: 'Emite un strike/aviso formal al usuario',
              onTap: () => Navigator.pop(ctx, 'warn_user'),
            ),
            const SizedBox(height: 6),
            _actionOption(
              p,
              icon: Icons.check_circle_outline_rounded,
              color: p.success,
              title: 'Marcar resuelto sin sanción',
              onTap: () => Navigator.pop(ctx, 'resolve'),
            ),
            const SizedBox(height: 6),
            _actionOption(
              p,
              icon: Icons.close_rounded,
              color: p.subtext,
              title: 'Descartar reporte (No procede)',
              onTap: () => Navigator.pop(ctx, 'dismiss'),
            ),
          ],
        ),
      ),
    );

    if (choice == null) return;

    final targetStatus = (choice == 'dismiss') ? 'dismissed' : 'resolved';
    setState(() {
      _reports.removeWhere((item) => item['id']?.toString() == reportId);
    });

    try {
      await ApiService.adminResolveReportWithAction(
        reportId: reportId,
        action: choice,
        status: targetStatus,
        reason: 'Resolución de administración Kirux',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Acción ejecutada y reporte actualizado'),
            backgroundColor: p.accent,
            behavior: SnackBarBehavior.floating,
          ),
        );
        _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: p.error),
        );
        _load();
      }
    }
  }

  Widget _actionOption(
    AdminPalette p, {
    required IconData icon,
    required Color color,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: color.withValues(alpha: 0.22)),
          ),
          child: Row(
            children: [
              AdaptiveIcon(icon, color: color, size: 19),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        style: TextStyle(color: p.subtext, fontSize: 11),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openChatViewer(String convId, Map<String, dynamic> report) {
    final p = AdminPalette.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _ReportedChatViewerSheet(
        conversationId: convId,
        report: report,
        onResolved: _load,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = AdminPalette.of(context);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              _chip('Pendientes', 'pending'),
              const SizedBox(width: 6),
              _chip('Resueltos', 'resolved'),
              const SizedBox(width: 6),
              _chip('Todos', 'all'),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: AdminSearchField(
            controller: _searchCtrl,
            hint: 'Buscar motivo, usuario o contenido…',
            onChanged: _search,
            onClear: () {
              _searchDebounce?.cancel();
              _searchCtrl.clear();
              _load(resetPage: true);
            },
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              _typeChip('Todos los tipos', 'all'),
              const SizedBox(width: 6),
              _typeChip('Posts', 'post'),
              const SizedBox(width: 6),
              _typeChip('Chats', 'chat'),
              const SizedBox(width: 6),
              _typeChip('Stickers', 'sticker'),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? Center(child: CircularProgressIndicator(color: p.accent))
              : RefreshIndicator(
                  onRefresh: () => _load(resetPage: true),
                  color: p.accent,
                  child: _reports.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 60),
                            AdminEmptyState(
                              icon: Icons.check_circle_outline_rounded,
                              iconColor: p.accent,
                              title: 'Sin reportes pendientes',
                              subtitle:
                                  'No hay reportes que coincidan · $_total total',
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                          itemCount: _reports.length,
                          itemBuilder: (_, i) =>
                              _buildReportCard(p, _reports[i]),
                        ),
                ),
        ),
        if (_totalPages > 1)
          AdminPaginationBar(
            label: '$_total reportes · pág $_page / $_totalPages',
            page: _page,
            totalPages: _totalPages,
            isLoading: _isLoading,
            onPrev: () {
              setState(() => _page--);
              _load();
            },
            onNext: () {
              setState(() => _page++);
              _load();
            },
          ),
      ],
    );
  }

  Widget _buildReportCard(AdminPalette p, Map<String, dynamic> r) {
    final post = (r['post'] as Map?) ?? (r['posts'] as Map?) ?? {};
    final reporter = (r['reporter'] as Map?) ??
        (r['reporter_profile'] as Map?) ??
        (r['profiles'] as Map?) ??
        {};
    final resolver =
        (r['resolver'] as Map?) ?? (r['resolver_profile'] as Map?) ?? {};
    final reported = (r['reported_user'] as Map?) ??
        (r['reported_user_profile'] as Map?) ??
        (post['profiles'] as Map?) ??
        (post['author'] as Map?) ??
        {};
    final sticker = (r['sticker'] as Map?) ?? {};
    final stickerId = r['sticker_id']?.toString() ?? '';
    final hasSticker = stickerId.isNotEmpty;
    final shortStickerId =
        stickerId.length > 6 ? stickerId.substring(0, 6) : stickerId;
    final desc = r['description']?.toString() ?? r['details']?.toString() ?? '';
    final conversationId = r['conversation_id']?.toString() ??
        (desc.contains('[CHAT:')
            ? desc.split('[CHAT:').last.split(']').first.trim()
            : null);
    final isChatReport = conversationId != null && conversationId.isNotEmpty;
    final hasPost = r['post_id'] != null && r['post_id'].toString().isNotEmpty;
    final postIdStr = r['post_id']?.toString() ?? '';
    final shortPostId = postIdStr.isNotEmpty
        ? (postIdStr.length > 6 ? postIdStr.substring(0, 6) : postIdStr)
        : '';

    final isPending = r['status'] == 'pending';
    final reporterUsername = reporter['username']?.toString() ??
        r['reporter_username']?.toString() ??
        (r['reporter_id'] != null ? 'usuario' : 'anónimo');
    final resolverUsername = resolver['username']?.toString() ??
        r['resolver_username']?.toString();
    final reportedUsername = reported['username']?.toString() ??
        r['reported_username']?.toString() ??
        (hasPost ? 'desconocido' : 'usuario');

    final authorDisplay =
        !isPending && resolverUsername != null && resolverUsername.isNotEmpty
            ? 'por @$resolverUsername'
            : 'reportó @$reporterUsername';

    final postContent = hasSticker
        ? (sticker['name']?.toString().isNotEmpty == true
            ? 'Sticker «${sticker['name']}»'
            : 'Sticker #$shortStickerId')
        : (isChatReport
            ? (desc.isNotEmpty ? desc : 'Reporte de conversación privada')
            : (post['content']?.toString() ??
                post['caption']?.toString() ??
                r['content']?.toString() ??
                r['details']?.toString() ??
                (desc.isNotEmpty
                    ? desc
                    : (hasPost
                        ? 'Publicación #$shortPostId'
                        : 'Reporte de cuenta de usuario'))));

    final statusColor = isChatReport
        ? p.info
        : (hasSticker ? p.purple : (isPending ? p.error : p.success));
    final statusLabel = isChatReport
        ? 'CHAT (${(r['status']?.toString() ?? 'PEND').toUpperCase()})'
        : (hasSticker
            ? 'STICKER (${(r['status']?.toString() ?? 'PEND').toUpperCase()})'
            : (r['status']?.toString() ?? 'REPORTE').toUpperCase());

    return AdminCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      borderColor: isPending ? statusColor.withValues(alpha: 0.35) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AdminStatusPill(
                label: statusLabel,
                color: statusColor,
                icon: isChatReport
                    ? Icons.chat_bubble_outline_rounded
                    : (hasSticker ? Icons.sticky_note_2_outlined : null),
                showDot: !isChatReport && !hasSticker,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  authorDisplay,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.subtext, fontSize: 12),
                ),
              ),
              if (r['created_at'] != null)
                Text(
                  _formatDate(DateTime.parse(r['created_at'].toString())),
                  style: TextStyle(color: p.muted, fontSize: 11),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: p.surfaceSubtle,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Text('Denunciado: ',
                    style: TextStyle(color: p.subtext, fontSize: 11.5)),
                Text(
                  '@$reportedUsername',
                  style: TextStyle(
                    color: p.error,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                if (hasPost)
                  Text('Post #$shortPostId',
                      style: TextStyle(color: p.muted, fontSize: 10.5))
                else if (hasSticker)
                  Text('Sticker #$shortStickerId',
                      style: TextStyle(
                          color: p.purple,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600))
                else if (isChatReport)
                  Text('DM privado',
                      style: TextStyle(
                          color: p.info,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (hasSticker &&
              (sticker['url']?.toString().isNotEmpty ?? false)) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                sticker['url'].toString(),
                height: 100,
                width: double.infinity,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: p.surfaceSubtle,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.border),
            ),
            child: Text(
              postContent.length > 120
                  ? '${postContent.substring(0, 120)}...'
                  : postContent,
              style: TextStyle(color: p.text, fontSize: 13, height: 1.4),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              AdaptiveIcon(Icons.flag_rounded, size: 14, color: p.warning),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Motivo: ${r['reason']?.toString() ?? "Sin motivo"}',
                  style: TextStyle(
                    color: p.warning,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (isChatReport || isPending) const SizedBox(height: 12),
          if (isChatReport) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _openChatViewer(conversationId, r),
                icon: AdaptiveIcon(Icons.mark_chat_read_rounded,
                    size: 16, color: p.info),
                label: Text(
                  'Revisar chat (últimos 8 mensajes)',
                  style: TextStyle(color: p.info, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: p.info.withValues(alpha: 0.4)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
            if (isPending) const SizedBox(height: 8),
          ],
          if (isPending)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final repId = r['id']?.toString() ?? '';
                      final messenger = ScaffoldMessenger.of(context);
                      setState(() {
                        _reports.removeWhere(
                            (item) => item['id']?.toString() == repId);
                      });
                      await ApiService.adminResolveReportWithAction(
                        reportId: repId,
                        action: 'dismiss',
                        status: 'dismissed',
                      );
                      if (!mounted) return;
                      messenger.showSnackBar(
                        SnackBar(
                          content: const Text('Reporte descartado'),
                          backgroundColor: p.accent,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                      _load();
                    },
                    icon: const AdaptiveIcon(Icons.close_rounded, size: 15),
                    label: const Text('Descartar'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: p.subtext,
                      side: BorderSide(color: p.border),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _resolve(r),
                    icon: const AdaptiveIcon(Icons.shield_rounded, size: 15),
                    label: const Text('Acciones',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    style: FilledButton.styleFrom(
                      backgroundColor: p.error,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _chip(String label, String key) {
    return AdminFilterPill(
      label: label,
      active: _filter == key,
      onTap: () {
        setState(() => _filter = key);
        _load(resetPage: true);
      },
    );
  }

  Widget _typeChip(String label, String key) {
    return AdminFilterPill(
      label: label,
      active: _type == key,
      onTap: () {
        setState(() => _type = key);
        _load(resetPage: true);
      },
    );
  }

  String _formatDate(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return '${diff.inDays}d';
  }
}

class _ReportedChatViewerSheet extends StatefulWidget {
  final String conversationId;
  final Map<String, dynamic> report;
  final VoidCallback onResolved;

  const _ReportedChatViewerSheet({
    required this.conversationId,
    required this.report,
    required this.onResolved,
  });

  @override
  State<_ReportedChatViewerSheet> createState() =>
      _ReportedChatViewerSheetState();
}

class _ReportedChatViewerSheetState extends State<_ReportedChatViewerSheet> {
  List<MessageModel> _messages = [];
  bool _loading = true;
  final Map<String, String> _usernames = {};

  @override
  void initState() {
    super.initState();
    _loadMessages();
  }

  Future<void> _loadMessages() async {
    setState(() => _loading = true);
    try {
      final msgs = await ApiService.getReportedChatMessages(
          widget.conversationId,
          limit: 8);

      for (final m in msgs) {
        if (!_usernames.containsKey(m.senderId)) {
          try {
            final prof = await ApiService.getProfile(m.senderId);
            _usernames[m.senderId] = prof.username;
          } catch (_) {}
        }
      }

      if (mounted) {
        setState(() {
          _messages = msgs;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resolveReport(String status) async {
    final p = AdminPalette.of(context);
    final reportId = widget.report['id'].toString();
    try {
      await ApiService.adminResolveReportWithAction(
        reportId: reportId,
        action: status == 'dismissed' ? 'dismiss' : 'resolve',
        status: status,
      );
      await ApiService.resolveReport(reportId, status);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Reporte marcado como $status'),
            backgroundColor: p.accent,
            behavior: SnackBarBehavior.floating,
          ),
        );
        widget.onResolved();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: p.error),
        );
      }
    }
  }

  Future<void> _banUser(String userId, String username) async {
    final p = AdminPalette.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: adminDialogShape(p),
        title: Text(
          '¿Banear a @$username por 24 horas?',
          style: TextStyle(
              color: p.text, fontWeight: FontWeight.w700, fontSize: 16),
        ),
        content: Text(
          'Se suspenderá la cuenta debido a la infracción en los mensajes del chat.',
          style: TextStyle(color: p.subtext, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancelar', style: TextStyle(color: p.subtext)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: p.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Confirmar ban'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ApiService.adminBanUser(userId,
          hours: 24, reason: 'Infracción en chat', targetUsername: username);
      await _resolveReport('resolved');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    final reportedUserId = widget.report['reported_user_id']?.toString();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdminSheetHeader(
            title: 'Moderación de chat reportado',
            subtitle: 'Vista restringida a 8 mensajes',
            leading: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: p.info.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child:
                    AdaptiveIcon(Icons.security_rounded, color: p.info, size: 19),
              ),
            ),
            trailing: IconButton(
              icon: AdaptiveIcon(Icons.close_rounded, color: p.subtext),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          const SizedBox(height: 12),
          AdminBanner(
            icon: Icons.lock_outline_rounded,
            color: p.warning,
            title: 'Privacidad protegida',
            subtitle:
                'El sistema solo permite consultar los últimos 8 mensajes del chat reportado.',
          ),
          const SizedBox(height: 14),
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: p.accent))
                : _messages.isEmpty
                    ? const AdminEmptyState(
                        icon: Icons.chat_bubble_outline_rounded,
                        title: 'Sin mensajes registrados',
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: _messages.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final msg = _messages[idx];
                          final senderName = _usernames[msg.senderId] ??
                              'Usuario (${msg.senderId.substring(0, 5)})';
                          final isReportedSender = reportedUserId != null &&
                              reportedUserId == msg.senderId;

                          return Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: isReportedSender
                                  ? p.error.withValues(alpha: 0.08)
                                  : p.surfaceSubtle,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isReportedSender
                                    ? p.error.withValues(alpha: 0.3)
                                    : p.border,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 12,
                                      backgroundColor:
                                          p.accent.withValues(alpha: 0.14),
                                      child: Text(
                                        senderName.isNotEmpty
                                            ? senderName[0].toUpperCase()
                                            : '?',
                                        style: TextStyle(
                                          color: p.accent,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '@$senderName',
                                      style: TextStyle(
                                        color:
                                            isReportedSender ? p.error : p.text,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (isReportedSender) ...[
                                      const SizedBox(width: 6),
                                      AdminStatusPill(
                                        label: 'Reportado',
                                        color: p.error,
                                      ),
                                    ],
                                    const Spacer(),
                                    Text(
                                      '${msg.createdAt.hour.toString().padLeft(2, '0')}:${msg.createdAt.minute.toString().padLeft(2, '0')}',
                                      style: TextStyle(
                                          color: p.muted, fontSize: 10.5),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                if (msg.isSticker && msg.stickerUrl != null)
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.network(
                                      msg.stickerUrl!,
                                      width: 64,
                                      height: 64,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, __, ___) => Text(
                                        '[Sticker]',
                                        style: TextStyle(
                                            color: p.subtext, fontSize: 12),
                                      ),
                                    ),
                                  )
                                else
                                  Text(
                                    msg.content,
                                    style: TextStyle(
                                      color: p.text,
                                      fontSize: 13,
                                      height: 1.35,
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _resolveReport('dismissed'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.subtext,
                    side: BorderSide(color: p.border),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('Descartar'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: () => _resolveReport('resolved'),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: p.onAccent,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('Marcar resuelto',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
              if (reportedUserId != null && reportedUserId.isNotEmpty) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Banear usuario reportado',
                  icon: AdaptiveIcon(Icons.gavel_rounded, color: p.error),
                  onPressed: () {
                    final uName = _usernames[reportedUserId] ?? 'usuario';
                    _banUser(reportedUserId, uName);
                  },
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

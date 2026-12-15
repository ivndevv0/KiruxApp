import 'dart:async';
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../models/chat/conversation_model.dart';
import '../../../services/api/api_service.dart';
import '../../../theme/app_theme.dart';

const _border = Color(0xFF26354A);

const _surface = Color(0xFF131B2A);
const _text = Color(0xFFF1F5F9);
const _sub = Color(0xFF94A3B8);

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
        backgroundColor: _surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
            isChat
                ? 'Resolver reporte de chat'
                : (isSticker
                    ? 'Resolver reporte de sticker'
                    : 'Resolver reporte de post'),
            style: const TextStyle(
                color: _text, fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Usuario reportado: @$reportedUsername',
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13),
            ),
            const SizedBox(height: 6),
            const Text(
              'Selecciona la acción disciplinaria a tomar:',
              style: TextStyle(color: _sub, fontSize: 12),
            ),
            const SizedBox(height: 14),
            ListTile(
              dense: true,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              tileColor: Colors.red.withValues(alpha: 0.12),
              leading:
                  const AdaptiveIcon(Icons.gavel_rounded, color: Colors.red, size: 20),
              title: Text('Banear a @$reportedUsername',
                  style: const TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                      fontSize: 13)),
              subtitle: const Text(
                  'Suspende cuenta y le notifica baneo oficial',
                  style: TextStyle(color: _sub, fontSize: 11)),
              onTap: () => Navigator.pop(ctx, 'ban_user'),
            ),
            const SizedBox(height: 6),
            ListTile(
              dense: true,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              tileColor: Colors.orange.withValues(alpha: 0.12),
              leading: const AdaptiveIcon(Icons.delete_sweep_rounded,
                  color: Colors.orange, size: 20),
              title: Text(
                  isChat
                      ? 'Eliminar mensaje de chat'
                      : (isSticker
                          ? 'Retirar sticker de la biblioteca'
                          : 'Eliminar post reportado'),
                  style: const TextStyle(
                      color: Colors.orange,
                      fontWeight: FontWeight.bold,
                      fontSize: 13)),
              subtitle: const Text('Elimina el contenido y notifica al autor',
                  style: TextStyle(color: _sub, fontSize: 11)),
              onTap: () => Navigator.pop(
                  ctx,
                  isChat
                      ? 'delete_message'
                      : (isSticker ? 'delete_sticker' : 'delete_post')),
            ),
            const SizedBox(height: 6),
            ListTile(
              dense: true,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              tileColor: Colors.amber.withValues(alpha: 0.12),
              leading: const AdaptiveIcon(Icons.warning_amber_rounded,
                  color: Colors.amber, size: 20),
              title: const Text('Enviar advertencia oficial',
                  style: TextStyle(
                      color: Colors.amber,
                      fontWeight: FontWeight.bold,
                      fontSize: 13)),
              subtitle: const Text('Emite un strike/aviso formal al usuario',
                  style: TextStyle(color: _sub, fontSize: 11)),
              onTap: () => Navigator.pop(ctx, 'warn_user'),
            ),
            const SizedBox(height: 6),
            ListTile(
              dense: true,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              tileColor: Colors.green.withValues(alpha: 0.12),
              leading: const AdaptiveIcon(Icons.check_circle_outline_rounded,
                  color: Colors.green, size: 20),
              title: const Text('Marcar resuelto sin sanción',
                  style: TextStyle(
                      color: Colors.green,
                      fontWeight: FontWeight.bold,
                      fontSize: 13)),
              onTap: () => Navigator.pop(ctx, 'resolve'),
            ),
            const SizedBox(height: 6),
            ListTile(
              dense: true,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              tileColor: Colors.grey.withValues(alpha: 0.12),
              leading:
                  const AdaptiveIcon(Icons.close_rounded, color: Colors.grey, size: 20),
              title: const Text('Descartar reporte (No procede)',
                  style: TextStyle(
                      color: Colors.grey,
                      fontWeight: FontWeight.bold,
                      fontSize: 13)),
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
          const SnackBar(
            content: Text('Acción ejecutada y reporte actualizado 🛡️'),
            backgroundColor: AppTheme.primaryColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
        _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
        _load();
      }
    }
  }

  void _openChatViewer(String convId, Map<String, dynamic> report) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              _chip('Pendientes', 'pending'),
              const SizedBox(width: 8),
              _chip('Resueltos', 'resolved'),
              const SizedBox(width: 8),
              _chip('Todos', 'all'),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
          child: TextField(
            controller: _searchCtrl,
            onChanged: _search,
            style: const TextStyle(color: _text, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Buscar motivo, usuario o contenido…',
              hintStyle: const TextStyle(color: _sub),
              prefixIcon: const AdaptiveIcon(Icons.search_rounded, color: _sub),
              suffixIcon: _searchCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _searchDebounce?.cancel();
                        _searchCtrl.clear();
                        _load(resetPage: true);
                      },
                      icon: const AdaptiveIcon(Icons.close_rounded, color: _sub),
                    ),
              filled: true,
              fillColor: _surface,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _border)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _border)),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          child: Row(children: [
            _typeChip('Todos los tipos', 'all'),
            const SizedBox(width: 7),
            _typeChip('Posts', 'post'),
            const SizedBox(width: 7),
            _typeChip('Chats', 'chat'),
            const SizedBox(width: 7),
            _typeChip('Stickers', 'sticker'),
          ]),
        ),
        Expanded(
          child: _isLoading
              ? const Center(
                  child:
                      CircularProgressIndicator(color: AppTheme.primaryColor))
              : RefreshIndicator(
                  onRefresh: () => _load(resetPage: true),
                  color: AppTheme.primaryColor,
                  child: _reports.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AdaptiveIcon(Icons.check_circle_outline_rounded,
                                  size: 56,
                                  color: AppTheme.primaryColor
                                      .withValues(alpha: 0.4)),
                              const SizedBox(height: 12),
                              Text(
                                  'No hay reportes que coincidan · $_total total',
                                  style: const TextStyle(
                                      color: _sub, fontSize: 14)),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          itemCount: _reports.length,
                          itemBuilder: (_, i) {
                            final r = _reports[i];
                            final post = (r['post'] as Map?) ??
                                (r['posts'] as Map?) ??
                                {};
                            final reporter = (r['reporter'] as Map?) ??
                                (r['reporter_profile'] as Map?) ??
                                (r['profiles'] as Map?) ??
                                {};
                            final resolver = (r['resolver'] as Map?) ??
                                (r['resolver_profile'] as Map?) ??
                                {};
                            final reported = (r['reported_user'] as Map?) ??
                                (r['reported_user_profile'] as Map?) ??
                                (post['profiles'] as Map?) ??
                                (post['author'] as Map?) ??
                                {};
                            final sticker = (r['sticker'] as Map?) ?? {};
                            final stickerId = r['sticker_id']?.toString() ?? '';
                            final hasSticker = stickerId.isNotEmpty;
                            final shortStickerId = stickerId.length > 6
                                ? stickerId.substring(0, 6)
                                : stickerId;
                            final desc = r['description']?.toString() ??
                                r['details']?.toString() ??
                                '';
                            final conversationId =
                                r['conversation_id']?.toString() ??
                                    (desc.contains('[CHAT:')
                                        ? desc
                                            .split('[CHAT:')
                                            .last
                                            .split(']')
                                            .first
                                            .trim()
                                        : null);
                            final isChatReport = conversationId != null &&
                                conversationId.isNotEmpty;
                            final hasPost = r['post_id'] != null &&
                                r['post_id'].toString().isNotEmpty;
                            final postIdStr = r['post_id']?.toString() ?? '';
                            final shortPostId = postIdStr.isNotEmpty
                                ? (postIdStr.length > 6
                                    ? postIdStr.substring(0, 6)
                                    : postIdStr)
                                : '';

                            final isPending = r['status'] == 'pending';
                            final reporterUsername =
                                reporter['username']?.toString() ??
                                    r['reporter_username']?.toString() ??
                                    (r['reporter_id'] != null
                                        ? 'usuario'
                                        : 'anónimo');
                            final resolverUsername =
                                resolver['username']?.toString() ??
                                    r['resolver_username']?.toString();
                            final reportedUsername =
                                reported['username']?.toString() ??
                                    r['reported_username']?.toString() ??
                                    (hasPost ? 'desconocido' : 'usuario');

                            final authorDisplay = !isPending &&
                                    resolverUsername != null &&
                                    resolverUsername.isNotEmpty
                                ? 'por @$resolverUsername'
                                : 'reportó @$reporterUsername';

                            final postContent = hasSticker
                                ? (sticker['name']?.toString().isNotEmpty ==
                                        true
                                    ? 'Sticker «${sticker['name']}»'
                                    : 'Sticker #$shortStickerId')
                                : (isChatReport
                                    ? (desc.isNotEmpty
                                        ? desc
                                        : 'Reporte de conversación privada')
                                    : (post['content']?.toString() ??
                                        post['caption']?.toString() ??
                                        r['content']?.toString() ??
                                        r['details']?.toString() ??
                                        (desc.isNotEmpty
                                            ? desc
                                            : (hasPost
                                                ? 'Publicación #$shortPostId'
                                                : 'Reporte de cuenta de usuario'))));

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                  color: _surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                      color: isPending
                                          ? (isChatReport
                                              ? const Color(0xFF007AFF)
                                                  .withValues(alpha: 0.5)
                                              : (hasSticker
                                                  ? Colors.purpleAccent
                                                      .withValues(alpha: 0.5)
                                                  : Colors.red
                                                      .withValues(alpha: 0.35)))
                                          : _border)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: (isChatReport
                                                ? const Color(0xFF007AFF)
                                                : (hasSticker
                                                    ? Colors.purpleAccent
                                                    : (isPending
                                                        ? Colors.red
                                                        : Colors.green)))
                                            .withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (isChatReport) ...[
                                            const AdaptiveIcon(
                                                Icons
                                                    .chat_bubble_outline_rounded,
                                                size: 11,
                                                color: Color(0xFF007AFF)),
                                            const SizedBox(width: 4),
                                          ] else if (hasSticker) ...[
                                            const AdaptiveIcon(
                                                Icons.sticky_note_2_outlined,
                                                size: 11,
                                                color: Colors.purpleAccent),
                                            const SizedBox(width: 4),
                                          ],
                                          Text(
                                            isChatReport
                                                ? 'CHAT (${(r['status']?.toString() ?? 'PEND').toUpperCase()})'
                                                : (hasSticker
                                                    ? 'STICKER (${(r['status']?.toString() ?? 'PEND').toUpperCase()})'
                                                    : (r['status']
                                                                ?.toString() ??
                                                            'REPORTE')
                                                        .toUpperCase()),
                                            style: TextStyle(
                                                color: isChatReport
                                                    ? const Color(0xFF007AFF)
                                                    : (hasSticker
                                                        ? Colors.purpleAccent
                                                        : (isPending
                                                            ? Colors.red
                                                            : Colors.green)),
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 1),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(authorDisplay,
                                        style: const TextStyle(
                                            color: _sub, fontSize: 12)),
                                    const Spacer(),
                                    if (r['created_at'] != null)
                                      Text(
                                          _formatDate(DateTime.parse(
                                              r['created_at'].toString())),
                                          style: const TextStyle(
                                              color: _sub, fontSize: 11)),
                                  ]),
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.05),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        const Text('Denunciado: ',
                                            style: TextStyle(
                                                color: _sub, fontSize: 11)),
                                        Text('@$reportedUsername',
                                            style: const TextStyle(
                                                color: Colors.redAccent,
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold)),
                                        if (hasPost) ...[
                                          const Spacer(),
                                          Text('Post #$shortPostId',
                                              style: const TextStyle(
                                                  color: _sub, fontSize: 10)),
                                        ] else if (hasSticker) ...[
                                          const Spacer(),
                                          Text('Sticker #$shortStickerId',
                                              style: const TextStyle(
                                                  color: Colors.purpleAccent,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w600)),
                                        ] else if (isChatReport) ...[
                                          const Spacer(),
                                          const Text('Mensaje DM Privado',
                                              style: TextStyle(
                                                  color: Color(0xFF007AFF),
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w600)),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  if (hasSticker &&
                                      (sticker['url']?.toString().isNotEmpty ??
                                          false)) ...[
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.network(
                                        sticker['url'].toString(),
                                        height: 110,
                                        width: double.infinity,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) =>
                                            const SizedBox.shrink(),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.25),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      postContent.length > 120
                                          ? '${postContent.substring(0, 120)}...'
                                          : postContent,
                                      style: const TextStyle(
                                          color: Colors.white70, fontSize: 13),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(children: [
                                    const AdaptiveIcon(Icons.flag_rounded,
                                        size: 14, color: Colors.orange),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                          'Motivo: ${r['reason']?.toString() ?? "Sin motivo"}',
                                          style: const TextStyle(
                                              color: Colors.orange,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600)),
                                    ),
                                  ]),
                                  const SizedBox(height: 10),
                                  if (isChatReport) ...[
                                    SizedBox(
                                      width: double.infinity,
                                      child: ElevatedButton.icon(
                                        onPressed: () =>
                                            _openChatViewer(conversationId, r),
                                        icon: const AdaptiveIcon(
                                            Icons.mark_chat_read_rounded,
                                            size: 16),
                                        label: const Text(
                                            'Revisar chat (Últimos 8 mensajes)'),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              const Color(0xFF007AFF)
                                                  .withValues(alpha: 0.18),
                                          foregroundColor:
                                              const Color(0xFF007AFF),
                                          elevation: 0,
                                          side: BorderSide(
                                              color: const Color(0xFF007AFF)
                                                  .withValues(alpha: 0.4)),
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10)),
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 10),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                  ],
                                  if (isPending) ...[
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: () async {
                                              final repId =
                                                  r['id']?.toString() ?? '';
                                              final messenger =
                                                  ScaffoldMessenger.of(context);
                                              setState(() {
                                                _reports.removeWhere((item) =>
                                                    item['id']?.toString() ==
                                                    repId);
                                              });
                                              await ApiService
                                                  .adminResolveReportWithAction(
                                                reportId: repId,
                                                action: 'dismiss',
                                                status: 'dismissed',
                                              );
                                              if (!mounted) return;
                                              messenger.showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                      'Reporte descartado'),
                                                  backgroundColor:
                                                      AppTheme.primaryColor,
                                                  behavior:
                                                      SnackBarBehavior.floating,
                                                ),
                                              );
                                              _load();
                                            },
                                            icon: const AdaptiveIcon(
                                                Icons.close_rounded,
                                                size: 15),
                                            label: const Text('Descartar'),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: _sub,
                                              side: const BorderSide(
                                                  color: _border),
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          10)),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 10),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            onPressed: () => _resolve(r),
                                            icon: const AdaptiveIcon(
                                                Icons.shield_rounded,
                                                size: 15),
                                            label: const Text('Acciones',
                                                style: TextStyle(
                                                    fontWeight:
                                                        FontWeight.w700)),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.red
                                                  .withValues(alpha: 0.15),
                                              foregroundColor: Colors.red,
                                              elevation: 0,
                                              side: BorderSide(
                                                  color: Colors.red
                                                      .withValues(alpha: 0.4)),
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          10)),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 10),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            );
                          }),
                ),
        ),
        if (_totalPages > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('$_total reportes · $_page / $_totalPages',
                    style: const TextStyle(color: _sub, fontSize: 12)),
                Row(children: [
                  IconButton(
                    tooltip: 'Página anterior',
                    onPressed: _page > 1 && !_isLoading
                        ? () {
                            setState(() => _page--);
                            _load();
                          }
                        : null,
                    icon: const AdaptiveIcon(Icons.chevron_left_rounded),
                  ),
                  IconButton(
                    tooltip: 'Página siguiente',
                    onPressed: _page < _totalPages && !_isLoading
                        ? () {
                            setState(() => _page++);
                            _load();
                          }
                        : null,
                    icon: const AdaptiveIcon(Icons.chevron_right_rounded),
                  ),
                ]),
              ],
            ),
          ),
      ],
    );
  }

  Widget _chip(String label, String key) {
    final active = _filter == key;
    return GestureDetector(
      onTap: () {
        setState(() => _filter = key);
        _load(resetPage: true);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color:
              active ? AppTheme.primaryColor.withValues(alpha: 0.2) : _surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? AppTheme.primaryColor : _border),
        ),
        child: Text(
          label,
          style: TextStyle(
              color: active ? AppTheme.primaryColor : _sub,
              fontSize: 12,
              fontWeight: active ? FontWeight.w800 : FontWeight.w600),
        ),
      ),
    );
  }

  Widget _typeChip(String label, String key) {
    final active = _type == key;
    return GestureDetector(
      onTap: () {
        setState(() => _type = key);
        _load(resetPage: true);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color:
              active ? AppTheme.primaryColor.withValues(alpha: 0.16) : _surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: active ? AppTheme.primaryColor : _border),
        ),
        child: Text(label,
            style: TextStyle(
                color: active ? AppTheme.primaryColor : _sub,
                fontSize: 11,
                fontWeight: FontWeight.w700)),
      ),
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
            backgroundColor: AppTheme.primaryColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
        widget.onResolved();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _banUser(String userId, String username) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('¿Banear a @$username por 24 horas?',
            style: const TextStyle(
                color: _text, fontWeight: FontWeight.bold, fontSize: 16)),
        content: const Text(
          'Se suspenderá la cuenta debido a la infracción en los mensajes del chat.',
          style: TextStyle(color: _sub, fontSize: 13),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Confirmar Ban'),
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
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                  color: _border, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF007AFF).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const AdaptiveIcon(Icons.security_rounded,
                    color: Color(0xFF007AFF), size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Moderación de Chat Reportado',
                        style: TextStyle(
                            color: _text,
                            fontWeight: FontWeight.w900,
                            fontSize: 16)),
                    SizedBox(height: 2),
                    Text('Vista restringida a 8 mensajes',
                        style: TextStyle(color: _sub, fontSize: 12)),
                  ],
                ),
              ),
              IconButton(
                icon: const AdaptiveIcon(Icons.close_rounded, color: _sub),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
            ),
            child: const Row(
              children: [
                AdaptiveIcon(Icons.lock_outline_rounded, color: Colors.amber, size: 16),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Por privacidad, el sistema solo permite consultar los últimos 8 mensajes del chat reportado.',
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
          Expanded(
            child: _loading
                ? const Center(
                    child:
                        CircularProgressIndicator(color: AppTheme.primaryColor))
                : _messages.isEmpty
                    ? const Center(
                        child: Text(
                          'No hay mensajes registrados en este chat.',
                          style: TextStyle(color: _sub, fontSize: 13),
                        ),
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
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: isReportedSender
                                  ? Colors.red.withValues(alpha: 0.1)
                                  : Colors.black.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isReportedSender
                                    ? Colors.red.withValues(alpha: 0.35)
                                    : _border,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 12,
                                      backgroundColor: AppTheme.primaryColor
                                          .withValues(alpha: 0.2),
                                      child: Text(
                                        senderName.isNotEmpty
                                            ? senderName[0].toUpperCase()
                                            : '?',
                                        style: const TextStyle(
                                            color: AppTheme.primaryColor,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '@$senderName',
                                      style: TextStyle(
                                        color: isReportedSender
                                            ? Colors.redAccent
                                            : _text,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (isReportedSender) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 5, vertical: 1),
                                        decoration: BoxDecoration(
                                          color:
                                              Colors.red.withValues(alpha: 0.2),
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        child: const Text(
                                          'Reportado',
                                          style: TextStyle(
                                              color: Colors.redAccent,
                                              fontSize: 9,
                                              fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                    const Spacer(),
                                    Text(
                                      '${msg.createdAt.hour.toString().padLeft(2, '0')}:${msg.createdAt.minute.toString().padLeft(2, '0')}',
                                      style: const TextStyle(
                                          color: _sub, fontSize: 10),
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
                                      errorBuilder: (_, __, ___) => const Text(
                                          '📷 [Sticker]',
                                          style: TextStyle(
                                              color: _sub, fontSize: 12)),
                                    ),
                                  )
                                else
                                  Text(
                                    msg.content,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        height: 1.3),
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
                    foregroundColor: _sub,
                    side: const BorderSide(color: _border),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('Descartar'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _resolveReport('resolved'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('Marcar Resuelto',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
              if (reportedUserId != null && reportedUserId.isNotEmpty) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Banear usuario reportado',
                  icon:
                      const AdaptiveIcon(Icons.gavel_rounded, color: Colors.redAccent),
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

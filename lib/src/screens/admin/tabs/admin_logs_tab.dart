import 'dart:async';
import 'dart:io';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../services/api/api_service.dart';
import '../admin_theme.dart';

class AdminLogsTab extends StatefulWidget {
  const AdminLogsTab({super.key});

  @override
  State<AdminLogsTab> createState() => _AuditLogsTabState();
}

class _AuditLogsTabState extends State<AdminLogsTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  List<Map<String, dynamic>> _logs = [];
  bool _isLoading = true;
  final _searchCtrl = TextEditingController();
  Timer? _searchDebounce;
  String _filter = 'all';
  DateTime? _from;
  DateTime? _to;
  int _page = 1;
  int _total = 0;
  int _totalPages = 1;
  static const int _pageSize = 60;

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

  Future<void> _load({bool resetPage = false}) async {
    if (resetPage) _page = 1;
    setState(() => _isLoading = true);
    try {
      final result = await ApiService.getAuditLogsPage(
        action: _filter,
        query: _searchCtrl.text,
        from: _dateParam(_from),
        to: _dateParam(_to),
        page: _page,
        limit: _pageSize,
      );
      if (mounted) {
        setState(() {
          _logs = List<Map<String, dynamic>>.from(result['logs'] as List);
          _total = result['total'] as int? ?? _logs.length;
          _totalPages = result['totalPages'] as int? ?? 1;
          _isLoading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('No se pudieron cargar los registros: $error'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  String? _dateParam(DateTime? value) => value == null
      ? null
      : '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate({required bool start}) async {
    final p = AdminPalette.of(context);
    final selected = await showDatePicker(
      context: context,
      initialDate: (start ? _from : _to) ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
                primary: p.accent,
                surface: p.surface,
              ),
        ),
        child: child!,
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (start) {
        _from = selected;
        if (_to != null && _from!.isAfter(_to!)) _to = _from;
      } else {
        _to = selected;
        if (_from != null && _to!.isBefore(_from!)) _from = _to;
      }
    });
    _load(resetPage: true);
  }

  Future<void> _exportCsv() async {
    if (_logs.isEmpty) return;
    String cell(Object? value) =>
        '"${(value?.toString() ?? '').replaceAll('"', '""')}"';
    final rows = <List<Object?>>[
      ['Fecha', 'Actor', 'Acción', 'Objetivo', 'Detalles'],
      ..._logs.map((log) => [
            log['created_at'],
            log['actor_username'],
            log['action'],
            log['target_name'] ?? log['target_id'],
            log['details'],
          ]),
    ];
    final csv = rows.map((row) => row.map(cell).join(',')).join('\r\n');
    final dir = await getTemporaryDirectory();
    final file = File(
        '${dir.path}/kirux-auditoria-${DateTime.now().millisecondsSinceEpoch}.csv');
    await file.writeAsString('\uFEFF$csv', flush: true);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path)],
      text: 'Auditoría de Kirux · página $_page de $_totalPages',
    ));
  }

  List<Map<String, dynamic>> get _filteredLogs {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _logs;
    return _logs.where((l) {
      final values = [
        l['actor_username'],
        l['target_name'],
        l['target_id'],
        l['details'],
        l['action'],
      ];
      return values
          .any((value) => value?.toString().toLowerCase().contains(q) ?? false);
    }).toList();
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _load(resetPage: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = AdminPalette.of(context);
    final list = _filteredLogs;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: AdminBanner(
            icon: Icons.shield_outlined,
            color: p.info,
            title: 'Registro de auditoría',
            subtitle:
                'Historial inmutable de acciones de moderación y administración.',
            trailing: IconButton(
              tooltip: 'Exportar página a CSV',
              onPressed: _logs.isEmpty ? null : _exportCsv,
              icon: AdaptiveIcon(
                Icons.download_rounded,
                color: _logs.isEmpty ? p.muted : p.text,
                size: 19,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: AdminSearchField(
            controller: _searchCtrl,
            hint: 'Buscar por moderador, usuario o acción...',
            onChanged: _onSearchChanged,
            onClear: () {
              _searchDebounce?.cancel();
              _searchCtrl.clear();
              setState(() {});
              _load(resetPage: true);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: _dateBtn(
                  p,
                  icon: Icons.calendar_today_rounded,
                  label: _from == null ? 'Desde' : _dateParam(_from)!,
                  active: _from != null,
                  onTap: () => _pickDate(start: true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _dateBtn(
                  p,
                  icon: Icons.event_rounded,
                  label: _to == null ? 'Hasta' : _dateParam(_to)!,
                  active: _to != null,
                  onTap: () => _pickDate(start: false),
                ),
              ),
              if (_from != null || _to != null) ...[
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Quitar fechas',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    setState(() {
                      _from = null;
                      _to = null;
                    });
                    _load(resetPage: true);
                  },
                  icon: AdaptiveIcon(Icons.filter_alt_off_rounded,
                      color: p.subtext, size: 19),
                ),
              ],
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: Row(
            children: [
              _logFilterChip('Todos ($_total)', 'all'),
              const SizedBox(width: 6),
              _logFilterChip('Baneos', 'ban_user'),
              const SizedBox(width: 6),
              _logFilterChip('Rangos', 'change_role'),
              const SizedBox(width: 6),
              _logFilterChip('Posts', 'delete_post'),
              const SizedBox(width: 6),
              _logFilterChip('Verificados', 'verify_user'),
              const SizedBox(width: 6),
              _logFilterChip('Anuncios', 'create_ad'),
              const SizedBox(width: 6),
              _logFilterChip('Reportes', 'resolve_report'),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? Center(child: CircularProgressIndicator(color: p.accent))
              : RefreshIndicator(
                  onRefresh: () => _load(resetPage: true),
                  color: p.accent,
                  child: list.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 60),
                            AdminEmptyState(
                              icon: Icons.receipt_long_outlined,
                              title: 'Sin registros de auditoría',
                              subtitle:
                                  'No se encontraron eventos para los filtros actuales.',
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                          itemCount: list.length,
                          itemBuilder: (_, i) => _AuditLogCard(log: list[i]),
                        ),
                ),
        ),
        AdminPaginationBar(
          label: '$_total registros · pág $_page / $_totalPages',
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

  Widget _dateBtn(
    AdminPalette p, {
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: active ? p.accent : p.subtext,
        backgroundColor: p.surface,
        side: BorderSide(color: active ? p.accent.withValues(alpha: 0.5) : p.border),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: AdaptiveIcon(icon, size: 14, color: active ? p.accent : p.subtext),
      label: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _logFilterChip(String label, String key) {
    return AdminFilterPill(
      label: label,
      active: _filter == key,
      onTap: () {
        setState(() => _filter = key);
        _load(resetPage: true);
      },
    );
  }
}

class _AuditLogCard extends StatelessWidget {
  final Map<String, dynamic> log;
  const _AuditLogCard({required this.log});

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    final action = log['action']?.toString() ?? 'action';
    final actor = log['actor_username']?.toString() ?? 'staff';
    final actorRole = log['actor_role']?.toString() ?? 'staff';
    final target = log['target_name']?.toString() ?? '';
    final details = log['details']?.toString() ?? '';
    final createdAt = log['created_at'] != null
        ? DateTime.tryParse(log['created_at'].toString())
        : null;

    final meta = _actionMeta(p, action);

    return AdminCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: meta.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child:
                    Center(child: AdaptiveIcon(meta.icon, color: meta.color, size: 16)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '@$actor',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.text,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        AdminStatusPill(
                          label: actorRole.toUpperCase(),
                          color: meta.color,
                        ),
                        const Spacer(),
                        if (createdAt != null)
                          Text(
                            _formatDate(createdAt),
                            style: TextStyle(color: p.muted, fontSize: 11),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta.label,
                      style: TextStyle(
                        color: meta.color,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (target.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: p.surfaceSubtle,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.border, width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AdaptiveIcon(Icons.person_pin_circle_rounded,
                      size: 14, color: p.subtext),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Objetivo: $target',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.text,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (details.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              details,
              style: TextStyle(color: p.subtext, fontSize: 12, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }

  _ActionMeta _actionMeta(AdminPalette p, String action) {
    switch (action) {
      case 'ban_user':
        return _ActionMeta('Baneo de usuario', Icons.gavel_rounded, p.error);
      case 'unban_user':
        return _ActionMeta(
            'Usuario desbaneado', Icons.lock_open_rounded, p.success);
      case 'change_role':
        return _ActionMeta(
            'Cambio de rango staff', Icons.military_tech_rounded, p.warning);
      case 'delete_post':
        return _ActionMeta(
            'Post eliminado', Icons.delete_outline_rounded, p.warning);
      case 'verify_user':
        return _ActionMeta('Usuario verificado', Icons.verified_rounded, p.info);
      case 'unverify_user':
        return _ActionMeta(
            'Verificación retirada', Icons.cancel_outlined, p.subtext);
      case 'create_ad':
        return _ActionMeta(
            'Anuncio creado', Icons.campaign_rounded, p.success);
      case 'toggle_ad':
        return _ActionMeta('Estado de anuncio', Icons.toggle_on_rounded, p.info);
      case 'delete_ad':
        return _ActionMeta(
            'Anuncio eliminado', Icons.delete_forever_rounded, p.error);
      case 'grant_badge':
        return _ActionMeta(
            'Insignia concedida', Icons.emoji_events_rounded, p.purple);
      case 'resolve_report':
        return _ActionMeta(
            'Reporte gestionado', Icons.flag_circle_rounded, p.info);
      case 'toggle_maintenance':
        return _ActionMeta(
            'Modo mantenimiento', Icons.construction_rounded, p.warning);
      default:
        return _ActionMeta(
            'Acción de moderación', Icons.security_rounded, p.subtext);
    }
  }

  String _formatDate(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 60) return 'hace ${diff.inMinutes}m';
    if (diff.inHours < 24) return 'hace ${diff.inHours}h';
    return '${d.day}/${d.month} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
}

class _ActionMeta {
  final String label;
  final IconData icon;
  final Color color;
  _ActionMeta(this.label, this.icon, this.color);
}

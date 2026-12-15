import 'dart:async';
import 'dart:io';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../services/api/api_service.dart';
import '../../../theme/app_theme.dart';

const _border = Color(0xFF26354A);

const _surface = Color(0xFF131B2A);
const _text = Color(0xFFF1F5F9);
const _sub = Color(0xFF94A3B8);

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
    final selected = await showDatePicker(
      context: context,
      initialDate: (start ? _from : _to) ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
                primary: AppTheme.primaryColor,
                surface: _surface,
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
    final list = _filteredLogs;

    return Column(
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF007AFF).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: const Color(0xFF007AFF).withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              AdaptiveIcon(Icons.shield_outlined, color: Color(0xFF007AFF), size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Registro de Auditoría Público',
                      style: TextStyle(
                          color: _text,
                          fontWeight: FontWeight.w800,
                          fontSize: 13),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Historial inmutable de acciones de moderación y administración.',
                      style: TextStyle(color: _sub, fontSize: 11),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Exportar esta página a CSV',
                onPressed: _logs.isEmpty ? null : _exportCsv,
                icon: const AdaptiveIcon(Icons.download_rounded, color: _sub, size: 19),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          child: TextField(
            controller: _searchCtrl,
            style: const TextStyle(color: _text, fontSize: 13),
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Buscar por moderador, usuario o acción...',
              hintStyle: const TextStyle(color: _sub),
              prefixIcon: const AdaptiveIcon(Icons.search, color: _sub, size: 18),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const AdaptiveIcon(Icons.clear, color: _sub, size: 16),
                      onPressed: () {
                        _searchDebounce?.cancel();
                        _searchCtrl.clear();
                        setState(() {});
                        _load(resetPage: true);
                      })
                  : null,
              filled: true,
              fillColor: _surface,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _border)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _border)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppTheme.primaryColor)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
          child: Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickDate(start: true),
                icon: const AdaptiveIcon(Icons.calendar_today_rounded, size: 15),
                label: Text(_from == null ? 'Desde' : _dateParam(_from)!),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickDate(start: false),
                icon: const AdaptiveIcon(Icons.event_rounded, size: 15),
                label: Text(_to == null ? 'Hasta' : _dateParam(_to)!),
              ),
            ),
            if (_from != null || _to != null)
              IconButton(
                tooltip: 'Quitar fechas',
                onPressed: () {
                  setState(() {
                    _from = null;
                    _to = null;
                  });
                  _load(resetPage: true);
                },
                icon: const AdaptiveIcon(Icons.filter_alt_off_rounded, color: _sub),
              ),
          ]),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Row(
            children: [
              _logFilterChip('Todos ($_total)', 'all'),
              const SizedBox(width: 8),
              _logFilterChip('Baneos', 'ban_user'),
              const SizedBox(width: 8),
              _logFilterChip('Rangos', 'change_role'),
              const SizedBox(width: 8),
              _logFilterChip('Posts', 'delete_post'),
              const SizedBox(width: 8),
              _logFilterChip('Verificados', 'verify_user'),
              const SizedBox(width: 8),
              _logFilterChip('Anuncios', 'create_ad'),
              const SizedBox(width: 8),
              _logFilterChip('Reportes', 'resolve_report'),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _isLoading
              ? const Center(
                  child:
                      CircularProgressIndicator(color: AppTheme.primaryColor))
              : RefreshIndicator(
                  onRefresh: () => _load(resetPage: true),
                  color: AppTheme.primaryColor,
                  child: list.isEmpty
                      ? const Center(
                          child: Text('No hay registros de auditoría aún',
                              style: TextStyle(color: _sub)))
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          itemCount: list.length,
                          itemBuilder: (_, i) => _AuditLogCard(log: list[i]),
                        ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('$_total registros · $_page / $_totalPages',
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

  Widget _logFilterChip(String label, String key) {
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
}

class _AuditLogCard extends StatelessWidget {
  final Map<String, dynamic> log;
  const _AuditLogCard({required this.log});

  @override
  Widget build(BuildContext context) {
    final action = log['action']?.toString() ?? 'action';
    final actor = log['actor_username']?.toString() ?? 'staff';
    final actorRole = log['actor_role']?.toString() ?? 'staff';
    final target = log['target_name']?.toString() ?? '';
    final details = log['details']?.toString() ?? '';
    final createdAt = log['created_at'] != null
        ? DateTime.tryParse(log['created_at'].toString())
        : null;

    final meta = _actionMeta(action);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: meta.color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: meta.color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: AdaptiveIcon(meta.icon, color: meta.color, size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('@$actor',
                            style: const TextStyle(
                                color: _text,
                                fontWeight: FontWeight.w800,
                                fontSize: 13)),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: meta.color.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            actorRole.toUpperCase(),
                            style: TextStyle(
                                color: meta.color,
                                fontSize: 8,
                                fontWeight: FontWeight.w900),
                          ),
                        ),
                        const Spacer(),
                        if (createdAt != null)
                          Text(
                            _formatDate(createdAt),
                            style: const TextStyle(color: _sub, fontSize: 11),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta.label,
                      style: TextStyle(
                          color: meta.color,
                          fontWeight: FontWeight.w700,
                          fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (target.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _border.withValues(alpha: 0.5)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AdaptiveIcon(Icons.person_pin_circle_rounded,
                      size: 14, color: _sub),
                  const SizedBox(width: 6),
                  Text('Objetivo: $target',
                      style: const TextStyle(
                          color: _text,
                          fontSize: 12,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
          if (details.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(details,
                style: const TextStyle(color: _sub, fontSize: 12, height: 1.3)),
          ],
        ],
      ),
    );
  }

  _ActionMeta _actionMeta(String action) {
    switch (action) {
      case 'ban_user':
        return _ActionMeta(
            'Baneo de Usuario', Icons.gavel_rounded, Colors.redAccent);
      case 'unban_user':
        return _ActionMeta('Usuario Desbaneado', Icons.lock_open_rounded,
            AppTheme.primaryColor);
      case 'change_role':
        return _ActionMeta('Cambio de Rango Staff', Icons.military_tech_rounded,
            const Color(0xFFFFD700));
      case 'delete_post':
        return _ActionMeta(
            'Post Eliminado', Icons.delete_outline_rounded, Colors.orange);
      case 'verify_user':
        return _ActionMeta('Usuario Verificado', Icons.verified_rounded,
            const Color(0xFF007AFF));
      case 'unverify_user':
        return _ActionMeta(
            'Verificación Retirada', Icons.cancel_outlined, Colors.blueGrey);
      case 'create_ad':
        return _ActionMeta(
            'Anuncio Creado', Icons.campaign_rounded, const Color(0xFF10B981));
      case 'toggle_ad':
        return _ActionMeta(
            'Estado de Anuncio', Icons.toggle_on_rounded, Colors.cyan);
      case 'delete_ad':
        return _ActionMeta(
            'Anuncio Eliminado', Icons.delete_forever_rounded, Colors.red);
      case 'grant_badge':
        return _ActionMeta('Insignia Concedida', Icons.emoji_events_rounded,
            const Color(0xFFA855F7));
      case 'resolve_report':
        return _ActionMeta('Reporte Gestionado', Icons.flag_circle_rounded,
            const Color(0xFF38BDF8));
      case 'toggle_maintenance':
        return _ActionMeta('Modo Mantenimiento', Icons.construction_rounded,
            Colors.deepOrange);
      default:
        return _ActionMeta('Acción de Moderación', Icons.security_rounded,
            const Color(0xFF94A3B8));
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

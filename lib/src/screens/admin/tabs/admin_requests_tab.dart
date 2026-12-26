import 'package:flutter/material.dart';
import '../../../services/system/visible_refresh.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../services/api/moderation_api.dart';
import '../admin_theme.dart';

class AdminRequestsTab extends StatefulWidget {
  final bool verification;
  const AdminRequestsTab({super.key, required this.verification});
  @override
  State<AdminRequestsTab> createState() => _AdminRequestsTabState();
}

class _AdminRequestsTabState extends State<AdminRequestsTab>
    with VisibleRefresh<AdminRequestsTab> {
  @override
  Future<void> refreshVisibleContent() async {
    if (!_loading && _busy.isEmpty) await _load(silent: true);
  }

  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;
  final Set<String> _busy = {};
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent)
      setState(() {
        _loading = true;
        _error = null;
      });
    try {
      final items = await ModerationApi.pending(widget.verification);
      if (mounted && (!silent || _busy.isEmpty))
        setState(() {
          _items = items;
          _error = null;
        });
    } catch (e) {
      if (mounted && (!silent || _items.isEmpty)) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _review(Map<String, dynamic> item, bool approve) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title:
                  Text(approve ? '¿Aprobar solicitud?' : 'Rechazar solicitud'),
              content: approve
                  ? const Text('La decisión se aplicará a esta solicitud.')
                  : TextField(
                      controller: controller,
                      autofocus: true,
                      maxLength: 1000,
                      decoration: const InputDecoration(
                          labelText: 'Motivo del rechazo'),
                      maxLines: 3),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancelar')),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(approve ? 'Aprobar' : 'Rechazar'))
              ],
            ));
    final reason = controller.text.trim();
    controller.dispose();
    if (confirmed != true || !mounted) return;
    final id = '${item['id']}';
    setState(() => _busy.add(id));
    try {
      await ModerationApi.review(widget.verification, id, approve, reason);
      if (mounted)
        setState(() => _items.removeWhere((row) => '${row['id']}' == id));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Widget _link(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || !['https', 'http'].contains(uri.scheme))
      return SelectableText(url);
    return TextButton(
        onPressed: () => launchUrl(uri, mode: LaunchMode.externalApplication),
        child: Text(url, maxLines: 2, overflow: TextOverflow.ellipsis));
  }

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null)
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(_error!, textAlign: TextAlign.center),
        TextButton(onPressed: _load, child: const Text('Reintentar'))
      ]));
    return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
            padding: const EdgeInsets.all(20),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Row(children: [
                Expanded(
                    child: Text('${_items.length} solicitudes pendientes',
                        style: TextStyle(
                            color: p.text,
                            fontSize: 18,
                            fontWeight: FontWeight.w700))),
              ]),
              if (_items.isEmpty)
                const Padding(
                    padding: EdgeInsets.symmetric(vertical: 64),
                    child: Text('No hay solicitudes pendientes.',
                        textAlign: TextAlign.center)),
              ..._items.map((item) {
                final profile = item['profiles'] is Map
                    ? item['profiles'] as Map
                    : <String, dynamic>{};
                final busy = _busy.contains('${item['id']}');
                return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                              '${item['title'] ?? item['full_name'] ?? profile['full_name'] ?? 'Solicitud'}',
                              style: TextStyle(
                                  color: p.text,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700)),
                          Text(
                              '@${profile['username'] ?? item['creator_username'] ?? item['username'] ?? 'usuario'} · ${item['category'] ?? item['status']}',
                              style: TextStyle(color: p.subtext)),
                          const SizedBox(height: 12),
                          SelectableText('${item['description'] ?? ''}'),
                          if (item['budget'] != null)
                            Text('Presupuesto: ${item['budget']} €'),
                          if (item['social_links'] != null)
                            ...'${item['social_links']}'
                                .split(RegExp(r'[\s,]+'))
                                .where((x) => x.isNotEmpty)
                                .map(_link),
                          if (item['target_url'] != null)
                            _link('${item['target_url']}'),
                          if (item['proof_url'] != null)
                            _link('${item['proof_url']}'),
                          if (item['media_url'] != null)
                            _link('${item['media_url']}'),
                          const SizedBox(height: 12),
                          Wrap(spacing: 12, children: [
                            FilledButton.icon(
                                onPressed:
                                    busy ? null : () => _review(item, true),
                                icon: const Icon(Icons.check),
                                label: const Text('Aprobar')),
                            TextButton.icon(
                                onPressed:
                                    busy ? null : () => _review(item, false),
                                icon: const Icon(Icons.close),
                                label: const Text('Rechazar'))
                          ]),
                          const Divider(height: 32),
                        ]));
              }),
            ]));
  }
}

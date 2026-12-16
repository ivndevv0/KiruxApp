import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../services/api/api_service.dart';
import '../admin_theme.dart';

class AdminAdsTab extends StatefulWidget {
  const AdminAdsTab({super.key});

  @override
  State<AdminAdsTab> createState() => _AdminAdsTabState();
}

class _AdminAdsTabState extends State<AdminAdsTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  List<Map<String, dynamic>> _ads = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final ads = await ApiService.getAdminAds();
      if (mounted) {
        setState(() {
          _ads = ads;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openCreateAdDialog() {
    showDialog(
      context: context,
      builder: (ctx) => _CreateAdDialog(onCreated: () {
        _load();
      }),
    );
  }

  Future<void> _toggle(String adId, bool current) async {
    setState(() {
      final idx = _ads.indexWhere((a) => a['id'].toString() == adId);
      if (idx != -1) _ads[idx]['is_active'] = !current;
    });
    try {
      await ApiService.toggleAdminAd(adId, !current);
      if (mounted) {
        final p = AdminPalette.of(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              !current ? 'Anuncio activado con éxito' : 'Anuncio pausado'),
          backgroundColor: !current ? p.success : p.warning,
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          final idx = _ads.indexWhere((a) => a['id'].toString() == adId);
          if (idx != -1) _ads[idx]['is_active'] = current;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error al cambiar estado: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  Future<void> _delete(String adId) async {
    await ApiService.deleteAdminAd(adId);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = AdminPalette.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateAdDialog,
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        icon: AdaptiveIcon(Icons.add_rounded, color: p.onAccent, size: 20),
        label: const Text(
          'Nuevo anuncio',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
        ),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: p.accent))
          : RefreshIndicator(
              onRefresh: _load,
              color: p.accent,
              child: _ads.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 80),
                        AdminEmptyState(
                          icon: Icons.campaign_outlined,
                          title: 'Sin anuncios configurados',
                          subtitle:
                              'Crea un anuncio o comunicado para mostrarlo a la comunidad.',
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                      itemCount: _ads.length,
                      itemBuilder: (_, i) {
                        final ad = _ads[i];
                        final id = ad['id'].toString();
                        final title = ad['title']?.toString() ?? 'Anuncio';
                        final content = ad['content']?.toString() ?? '';
                        final isActive = ad['is_active'] == true;
                        final type = ad['type']?.toString() ?? 'banner';

                        return AdminCard(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  AdminStatusPill(
                                    label: type.toUpperCase(),
                                    color: p.info,
                                  ),
                                  const SizedBox(width: 6),
                                  AdminStatusPill(
                                    label: isActive ? 'Activo' : 'Pausado',
                                    color: isActive ? p.success : p.muted,
                                    showDot: true,
                                  ),
                                  const Spacer(),
                                  Switch.adaptive(
                                    value: isActive,
                                    activeTrackColor: p.accent,
                                    onChanged: (_) => _toggle(id, isActive),
                                  ),
                                  IconButton(
                                    tooltip: 'Eliminar anuncio',
                                    visualDensity: VisualDensity.compact,
                                    icon: AdaptiveIcon(
                                      Icons.delete_outline_rounded,
                                      color: p.error,
                                      size: 19,
                                    ),
                                    onPressed: () => _delete(id),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.text,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              if (content.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  content,
                                  style: TextStyle(
                                    color: p.subtext,
                                    fontSize: 12.5,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}

class _CreateAdDialog extends StatefulWidget {
  final VoidCallback onCreated;
  const _CreateAdDialog({required this.onCreated});

  @override
  State<_CreateAdDialog> createState() => _CreateAdDialogState();
}

class _CreateAdDialogState extends State<_CreateAdDialog> {
  final _titleCtrl = TextEditingController();
  final _contentCtrl = TextEditingController();
  final _targetUrlCtrl = TextEditingController();
  final String _type = 'banner';
  int _days = 7;
  bool _sendEmail = false;
  bool _sendNotification = true;
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    _targetUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    final content = _contentCtrl.text.trim();
    if (content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('El contenido es requerido')));
      return;
    }
    setState(() => _saving = true);
    try {
      await ApiService.createAdminAd(
        title: title.isEmpty ? 'Kirux News' : title,
        content: content,
        targetUrl: _targetUrlCtrl.text.trim().isNotEmpty
            ? _targetUrlCtrl.text.trim()
            : null,
        type: _type,
        daysDuration: _days,
        sendNotification: _sendNotification,
      );

      if (_sendEmail) {
        await ApiService.broadcastEmailAnnouncement(
          type: 'announcement',
          title: title.isEmpty ? 'Comunicado Oficial' : title,
          message: content,
        );
      }

      widget.onCreated();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    return AlertDialog(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: adminDialogShape(p),
      title: Text(
        'Crear anuncio o broadcast',
        style: TextStyle(
          color: p.text,
          fontSize: 16,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleCtrl,
              style: TextStyle(color: p.text, fontSize: 13.5),
              decoration: adminInputDecoration(p, hint: 'Título del anuncio'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _contentCtrl,
              maxLines: 3,
              style: TextStyle(color: p.text, fontSize: 13.5),
              decoration: adminInputDecoration(
                p,
                hint: 'Contenido del mensaje o anuncio...',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _targetUrlCtrl,
              style: TextStyle(color: p.text, fontSize: 13.5),
              decoration:
                  adminInputDecoration(p, hint: 'URL de destino (opcional)'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text('Duración:',
                    style: TextStyle(
                        color: p.subtext,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600)),
                const SizedBox(width: 12),
                DropdownButton<int>(
                  value: _days,
                  dropdownColor: p.surface,
                  style: TextStyle(
                      color: p.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w600),
                  underline: Container(height: 1, color: p.border),
                  items: [1, 3, 7, 14, 30]
                      .map((d) =>
                          DropdownMenuItem(value: d, child: Text('$d días')))
                      .toList(),
                  onChanged: (v) => setState(() => _days = v ?? 7),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              value: _sendNotification,
              onChanged: (v) => setState(() => _sendNotification = v),
              contentPadding: EdgeInsets.zero,
              title: Text('Enviar notificaciones',
                  style: TextStyle(
                      color: p.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
              subtitle: Text('Notificación in-app y push a la comunidad',
                  style: TextStyle(color: p.subtext, fontSize: 11.5)),
              activeTrackColor: p.accent,
            ),
            SwitchListTile.adaptive(
              value: _sendEmail,
              onChanged: (v) => setState(() => _sendEmail = v),
              contentPadding: EdgeInsets.zero,
              title: Text('Enviar por correo',
                  style: TextStyle(
                      color: p.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
              subtitle: Text('Aviso masivo por email a todos los usuarios',
                  style: TextStyle(color: p.subtext, fontSize: 11.5)),
              activeTrackColor: p.accent,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancelar', style: TextStyle(color: p.subtext)),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: p.accent,
            foregroundColor: p.onAccent,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: Text(_saving ? 'Creando...' : 'Crear y publicar'),
        ),
      ],
    );
  }
}

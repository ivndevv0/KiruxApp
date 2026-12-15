import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../services/api/api_service.dart';
import '../../../theme/app_theme.dart';

const _border = Color(0xFF26354A);

const _surface = Color(0xFF131B2A);
const _text = Color(0xFFF1F5F9);
const _sub = Color(0xFF94A3B8);

class AdminAdsTab extends StatefulWidget {
  const AdminAdsTab({super.key});

  @override
  State<AdminAdsTab> createState() => _AdminAdsTabState();
}

class _AdminAdsTabState extends State<AdminAdsTab> with AutomaticKeepAliveClientMixin {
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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(!current ? 'Anuncio activado con éxito 📢' : 'Anuncio pausado ⏸️'),
          backgroundColor: !current ? Colors.green : Colors.orange,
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
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateAdDialog,
        backgroundColor: const Color(0xFF007AFF),
        icon: const AdaptiveIcon(Icons.add_rounded, color: Colors.white),
        label: const Text('Nuevo Anuncio', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor))
          : RefreshIndicator(
              onRefresh: _load,
              color: AppTheme.primaryColor,
              child: _ads.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AdaptiveIcon(Icons.campaign_outlined, size: 64, color: Colors.white.withValues(alpha: 0.2)),
                          const SizedBox(height: 12),
                          const Text('No hay anuncios configurados', style: TextStyle(color: _sub)),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 80),
                      itemCount: _ads.length,
                      itemBuilder: (_, i) {
                        final ad = _ads[i];
                        final id = ad['id'].toString();
                        final title = ad['title']?.toString() ?? 'Anuncio';
                        final content = ad['content']?.toString() ?? '';
                        final isActive = ad['is_active'] == true;
                        final type = ad['type']?.toString() ?? 'banner';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: _surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: isActive ? const Color(0xFF007AFF).withValues(alpha: 0.35) : _border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF007AFF).withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(type.toUpperCase(),
                                        style: const TextStyle(color: Color(0xFF007AFF), fontSize: 10, fontWeight: FontWeight.w800)),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: isActive ? Colors.green.withValues(alpha: 0.15) : Colors.grey.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: isActive ? Colors.green.withValues(alpha: 0.4) : Colors.grey.withValues(alpha: 0.4)),
                                    ),
                                    child: Text(isActive ? 'ACTIVO' : 'PAUSADO',
                                        style: TextStyle(color: isActive ? Colors.green : Colors.grey, fontSize: 9, fontWeight: FontWeight.w800)),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(title, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _text, fontWeight: FontWeight.w700, fontSize: 14)),
                                  ),
                                  Switch(
                                    value: isActive,
                                    activeThumbColor: const Color(0xFF007AFF),
                                    activeTrackColor: const Color(0xFF007AFF).withValues(alpha: 0.5),
                                    onChanged: (_) => _toggle(id, isActive),
                                  ),
                                  IconButton(
                                    icon: const AdaptiveIcon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                                    onPressed: () => _delete(id),
                                  ),
                                ],
                              ),
                              if (content.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(content, style: const TextStyle(color: _sub, fontSize: 12)),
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('El contenido es requerido')));
      return;
    }
    setState(() => _saving = true);
    try {
      await ApiService.createAdminAd(
        title: title.isEmpty ? 'Kirux News' : title,
        content: content,
        targetUrl: _targetUrlCtrl.text.trim().isNotEmpty ? _targetUrlCtrl.text.trim() : null,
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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text('Crear Anuncio o Broadcast', style: TextStyle(color: _text, fontSize: 16, fontWeight: FontWeight.bold)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleCtrl,
              style: const TextStyle(color: _text, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Título del anuncio',
                hintStyle: const TextStyle(color: _sub),
                filled: true, fillColor: Colors.black.withValues(alpha: 0.2),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _border)),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _contentCtrl,
              maxLines: 3,
              style: const TextStyle(color: _text, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Contenido del mensaje / anuncio...',
                hintStyle: const TextStyle(color: _sub),
                filled: true, fillColor: Colors.black.withValues(alpha: 0.2),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _border)),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _targetUrlCtrl,
              style: const TextStyle(color: _text, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'URL de destino (opcional)',
                hintStyle: const TextStyle(color: _sub),
                filled: true, fillColor: Colors.black.withValues(alpha: 0.2),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _border)),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Text('Duración (días):', style: TextStyle(color: _sub, fontSize: 12)),
                const SizedBox(width: 10),
                DropdownButton<int>(
                  value: _days,
                  dropdownColor: _surface,
                  style: const TextStyle(color: _text),
                  items: [1, 3, 7, 14, 30].map((d) => DropdownMenuItem(value: d, child: Text('$d días'))).toList(),
                  onChanged: (v) => setState(() => _days = v ?? 7),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              value: _sendNotification,
              onChanged: (v) => setState(() => _sendNotification = v),
              contentPadding: EdgeInsets.zero,
              title: const Text('Enviar por Notificaciones 🔔', style: TextStyle(color: _text, fontSize: 13, fontWeight: FontWeight.bold)),
              subtitle: const Text('Notificación in-app y push a toda la comunidad', style: TextStyle(color: _sub, fontSize: 11)),
              activeThumbColor: const Color(0xFF007AFF),
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              value: _sendEmail,
              onChanged: (v) => setState(() => _sendEmail = v),
              contentPadding: EdgeInsets.zero,
              title: const Text('Enviar anuncio por GMAIL 📧', style: TextStyle(color: _text, fontSize: 13, fontWeight: FontWeight.bold)),
              subtitle: const Text('Aviso masivo por correo a todos los usuarios', style: TextStyle(color: _sub, fontSize: 11)),
              activeThumbColor: const Color(0xFF00C853),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        ElevatedButton(
          onPressed: _saving ? null : _submit,
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF007AFF)),
          child: Text(_saving ? 'Creando...' : 'Crear y Publicar'),
        ),
      ],
    );
  }
}


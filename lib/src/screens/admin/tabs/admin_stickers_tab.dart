import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../services/api/api_service.dart';
import '../admin_theme.dart';

class AdminStickersTab extends StatefulWidget {
  const AdminStickersTab({super.key});

  @override
  State<AdminStickersTab> createState() => _AdminStickersTabState();
}

class _AdminStickersTabState extends State<AdminStickersTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  List<Map<String, dynamic>> _pending = [];
  List<Map<String, dynamic>> _approved = [];
  bool _loading = true;
  bool _showApproved = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getPendingStickers(),
      ApiService.getApprovedStickers(),
    ]);
    if (!mounted) return;
    setState(() {
      _pending = results[0];
      _approved = results[1];
      _loading = false;
    });
  }

  Future<void> _approve(Map<String, dynamic> item) async {
    final id = item['id'].toString();
    try {
      await ApiService.approveSticker(id);
      await _load();
      if (mounted) {
        final p = AdminPalette.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Sticker aprobado y publicado'),
            backgroundColor: p.accent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _reject(String id) async {
    try {
      await ApiService.rejectSticker(id);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sticker rechazado'),
            backgroundColor: Colors.orange,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _delete(String id) async {
    try {
      await ApiService.deleteApprovedSticker(id);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sticker eliminado'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = AdminPalette.of(context);

    if (_loading) {
      return Center(child: CircularProgressIndicator(color: p.accent));
    }

    return RefreshIndicator(
      onRefresh: _load,
      color: p.accent,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: p.surfaceSubtle,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border, width: 1),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _segmentBtn(
                    p,
                    label: 'Pendientes (${_pending.length})',
                    active: !_showApproved,
                    onTap: () => setState(() => _showApproved = false),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _segmentBtn(
                    p,
                    label: 'Aprobados (${_approved.length})',
                    active: _showApproved,
                    onTap: () => setState(() => _showApproved = true),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (!_showApproved) ...[
            if (_pending.isEmpty)
              const AdminEmptyState(
                icon: Icons.check_circle_outline_rounded,
                title: 'Sin stickers pendientes',
                subtitle: 'Todos los stickers enviados ya fueron revisados.',
              )
            else
              ..._pending.map((item) {
                final url = item['url']?.toString() ?? '';
                final name = item['name']?.toString() ?? 'Sticker';
                final user = item['profiles'] as Map?;
                final username = user?['username']?.toString() ?? 'usuario';

                return AdminCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: p.surfaceSubtle,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.border, width: 1),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: Image.network(
                            url,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => AdaptiveIcon(
                              Icons.broken_image_rounded,
                              color: p.muted,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.text,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '@$username',
                              style: TextStyle(
                                color: p.subtext,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: AdaptiveIcon(
                          Icons.check_circle_rounded,
                          color: p.accent,
                          size: 26,
                        ),
                        onPressed: () => _approve(item),
                        tooltip: 'Aprobar',
                      ),
                      IconButton(
                        icon: AdaptiveIcon(
                          Icons.cancel_rounded,
                          color: p.error,
                          size: 26,
                        ),
                        onPressed: () => _reject(item['id'].toString()),
                        tooltip: 'Rechazar',
                      ),
                    ],
                  ),
                );
              }),
          ] else ...[
            if (_approved.isEmpty)
              const AdminEmptyState(
                icon: Icons.auto_awesome_outlined,
                title: 'Biblioteca vacía',
                subtitle: 'Aún no hay stickers aprobados.',
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 0.85,
                ),
                itemCount: _approved.length,
                itemBuilder: (context, i) {
                  final item = _approved[i];
                  final url = item['url']?.toString() ?? '';
                  final name = item['name']?.toString() ?? 'Sticker';
                  final id = item['id'].toString();

                  return AdminCard(
                    padding: EdgeInsets.zero,
                    radius: 14,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Column(
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Image.network(
                                    url,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => AdaptiveIcon(
                                      Icons.broken_image_rounded,
                                      color: p.muted,
                                    ),
                                  ),
                                ),
                              ),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 5),
                                decoration: BoxDecoration(
                                  color: p.surfaceSubtle,
                                  borderRadius: const BorderRadius.vertical(
                                      bottom: Radius.circular(13)),
                                ),
                                child: Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: p.subtext,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          top: 5,
                          right: 5,
                          child: GestureDetector(
                            onTap: () => _delete(id),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: p.error,
                                shape: BoxShape.circle,
                              ),
                              child: const AdaptiveIcon(
                                Icons.close_rounded,
                                size: 11,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ],
      ),
    );
  }

  Widget _segmentBtn(
    AdminPalette p, {
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: active ? p.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: active ? p.onAccent : p.subtext,
              fontSize: 12.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

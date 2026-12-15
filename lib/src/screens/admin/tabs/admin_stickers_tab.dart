import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../services/api/api_service.dart';
import '../../../theme/app_theme.dart';

const _border = Color(0xFF26354A);

const _bg = Color(0xFF0A0E17);
const _surface = Color(0xFF131B2A);
const _text = Color(0xFFF1F5F9);
const _sub = Color(0xFF94A3B8);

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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sticker aprobado y publicado 🎉'), backgroundColor: AppTheme.primaryColor),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _reject(String id) async {
    try {
      await ApiService.rejectSticker(id);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sticker rechazado'), backgroundColor: Colors.orange),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _delete(String id) async {
    try {
      await ApiService.deleteApprovedSticker(id);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sticker eliminado'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor));
    }

    return RefreshIndicator(
      onRefresh: _load,
      color: AppTheme.primaryColor,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: Center(child: Text('Pendientes (${_pending.length})', style: TextStyle(color: !_showApproved ? Colors.black : Colors.white70, fontWeight: FontWeight.bold))),
                  selected: !_showApproved,
                  selectedColor: AppTheme.primaryColor,
                  backgroundColor: _surface,
                  onSelected: (_) => setState(() => _showApproved = false),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: Center(child: Text('Aprobados (${_approved.length})', style: TextStyle(color: _showApproved ? Colors.black : Colors.white70, fontWeight: FontWeight.bold))),
                  selected: _showApproved,
                  selectedColor: AppTheme.primaryColor,
                  backgroundColor: _surface,
                  onSelected: (_) => setState(() => _showApproved = true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (!_showApproved) ...[
            if (_pending.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('No hay stickers pendientes de revisión', style: TextStyle(color: _sub))),
              )
            else
              ..._pending.map((item) {
                final url = item['url']?.toString() ?? '';
                final name = item['name']?.toString() ?? 'Sticker';
                final user = item['profiles'] as Map?;
                final username = user?['username']?.toString() ?? 'usuario';

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: _bg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(url, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const AdaptiveIcon(Icons.broken_image_rounded, color: _sub)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, style: const TextStyle(color: _text, fontWeight: FontWeight.bold, fontSize: 14)),
                            const SizedBox(height: 2),
                            Text('Por: @$username', style: const TextStyle(color: AppTheme.primaryColor, fontSize: 12)),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const AdaptiveIcon(Icons.check_circle_rounded, color: AppTheme.primaryColor, size: 28),
                        onPressed: () => _approve(item),
                        tooltip: 'Aprobar',
                      ),
                      IconButton(
                        icon: const AdaptiveIcon(Icons.cancel_rounded, color: Colors.redAccent, size: 28),
                        onPressed: () => _reject(item['id'].toString()),
                        tooltip: 'Rechazar',
                      ),
                    ],
                  ),
                );
              }),
          ] else ...[
            if (_approved.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('No hay stickers en la biblioteca', style: TextStyle(color: _sub))),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 0.85),
                itemCount: _approved.length,
                itemBuilder: (context, i) {
                  final item = _approved[i];
                  final url = item['url']?.toString() ?? '';
                  final name = item['name']?.toString() ?? 'Sticker';
                  final id = item['id'].toString();

                  return Container(
                    decoration: BoxDecoration(
                      color: _surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _border),
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Column(
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Image.network(url, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const AdaptiveIcon(Icons.broken_image_rounded, color: _sub)),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                                child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _sub, fontSize: 10, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () => _delete(id),
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                              child: const AdaptiveIcon(Icons.close_rounded, size: 12, color: Colors.white),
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
}


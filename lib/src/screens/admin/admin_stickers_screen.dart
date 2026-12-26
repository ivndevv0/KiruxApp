import 'package:flutter/material.dart';
import '../../services/system/visible_refresh.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../services/api/api_service.dart';
import 'admin_theme.dart';

class AdminStickersScreen extends StatefulWidget {
  const AdminStickersScreen({super.key});

  @override
  State<AdminStickersScreen> createState() => _AdminStickersScreenState();
}

class _AdminStickersScreenState extends State<AdminStickersScreen>
    with SingleTickerProviderStateMixin, VisibleRefresh<AdminStickersScreen> {
  @override
  Future<void> refreshVisibleContent() async {
    if (!_loading) await _load(silent: true);
  }

  late TabController _tabCtrl;
  List<Map<String, dynamic>> _pending = [];
  List<Map<String, dynamic>> _approved = [];
  bool _loading = true;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiService.getPendingStickers(),
        ApiService.getApprovedStickers(),
      ]);
      if (!mounted) return;
      setState(() {
        _pending = results[0];
        _approved = results[1];
      });
    } catch (error) {
      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudieron cargar los stickers.')),
        );
      }
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  Future<void> _approve(Map<String, dynamic> item) async {
    final p = AdminPalette.of(context);
    final id = item['id'].toString();
    final nameCtrl =
        TextEditingController(text: item['name']?.toString() ?? 'Sticker');
    final tags =
        (item['tags'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final tagsCtrl = TextEditingController(text: tags.join(', '));

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: adminDialogShape(p),
        title: Text('Aprobar sticker',
            style: TextStyle(
                color: p.text, fontWeight: FontWeight.w700, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: p.surfaceSubtle,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.border),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Image.network(
                  item['url']?.toString() ?? '',
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => AdaptiveIcon(
                    Icons.image_not_supported,
                    color: p.muted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: nameCtrl,
              style: TextStyle(color: p.text, fontSize: 13.5),
              decoration: adminInputDecoration(p, label: 'Nombre'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: tagsCtrl,
              style: TextStyle(color: p.text, fontSize: 13.5),
              decoration: adminInputDecoration(
                p,
                label: 'Etiquetas (separadas por coma)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancelar', style: TextStyle(color: p.subtext)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: p.accent,
              foregroundColor: p.onAccent,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Aprobar y publicar'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final customTags = tagsCtrl.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        await ApiService.approveSticker(id,
            customName: nameCtrl.text.trim(), customTags: customTags);
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Sticker aprobado y publicado para todos'),
              backgroundColor: p.accent,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error: $e'), backgroundColor: p.error));
        }
      }
    }
    nameCtrl.dispose();
    tagsCtrl.dispose();
  }

  Future<void> _reject(String id) async {
    final p = AdminPalette.of(context);
    try {
      await ApiService.rejectSticker(id);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Sticker rechazado'),
            backgroundColor: p.warning,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: p.error));
      }
    }
  }

  Future<void> _deleteApproved(String id) async {
    final p = AdminPalette.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: adminDialogShape(p),
        title: Text('¿Eliminar sticker?',
            style: TextStyle(
                color: p.text, fontWeight: FontWeight.w700, fontSize: 16)),
        content: Text(
          'Este sticker dejará de estar disponible en la biblioteca pública.',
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
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await ApiService.deleteApprovedSticker(id);
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Sticker eliminado de la biblioteca'),
              backgroundColor: p.error,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error: $e'), backgroundColor: p.error));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: AdaptiveIcon(Icons.arrow_back_ios_new_rounded,
              color: p.text, size: 19),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Moderación de stickers',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: p.text,
            fontSize: 16.5,
            letterSpacing: -0.3,
          ),
        ),
        bottom: TabBar(
          controller: _tabCtrl,
          indicatorColor: p.accent,
          dividerColor: p.divider,
          labelColor: p.accent,
          unselectedLabelColor: p.subtext,
          labelStyle:
              const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          tabs: [
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Pendientes'),
                  if (_pending.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    AdminStatusPill(
                        label: '${_pending.length}', color: p.warning),
                  ],
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Biblioteca'),
                  if (_approved.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    AdminStatusPill(
                        label: '${_approved.length}', color: p.accent),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: p.accent))
          : TabBarView(
              controller: _tabCtrl,
              children: [
                _buildPendingTab(p),
                _buildApprovedTab(p),
              ],
            ),
    );
  }

  Widget _buildPendingTab(AdminPalette p) {
    if (_pending.isEmpty) {
      return AdminEmptyState(
        icon: Icons.check_circle_outline_rounded,
        iconColor: p.accent,
        title: '¡Todo al día!',
        subtitle: 'No hay stickers pendientes de moderación.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _pending.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final item = _pending[i];
        final url = item['url']?.toString() ?? '';
        final name = item['name']?.toString() ?? 'Sticker';
        final user = item['profiles'] as Map?;
        final username = user?['username']?.toString() ?? 'usuario';
        final tags =
            (item['tags'] as List?)?.map((e) => e.toString()).toList() ?? [];

        return AdminCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: p.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.border),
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
                    Text(name,
                        style: TextStyle(
                            color: p.text,
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5)),
                    const SizedBox(height: 2),
                    Text('@$username',
                        style: TextStyle(
                            color: p.accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                    if (tags.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: tags
                            .take(3)
                            .map((t) => Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: p.surfaceSubtle,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text('#$t',
                                      style: TextStyle(
                                          color: p.subtext, fontSize: 10.5)),
                                ))
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                children: [
                  FilledButton.icon(
                    onPressed: () => _approve(item),
                    icon: const AdaptiveIcon(Icons.check_rounded, size: 14),
                    label: const Text('Aprobar',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700)),
                    style: FilledButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: p.onAccent,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: () => _reject(item['id'].toString()),
                    icon: AdaptiveIcon(Icons.close_rounded,
                        size: 14, color: p.error),
                    label: Text('Rechazar',
                        style: TextStyle(fontSize: 12, color: p.error)),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: p.error.withValues(alpha: 0.45)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildApprovedTab(AdminPalette p) {
    final filtered = _searchQuery.isEmpty
        ? _approved
        : _approved.where((s) {
            final name = (s['name']?.toString() ?? '').toLowerCase();
            final tags = ((s['tags'] as List?) ?? []).join(' ').toLowerCase();
            return name.contains(_searchQuery.toLowerCase()) ||
                tags.contains(_searchQuery.toLowerCase());
          }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: AdminSearchField(
            controller: _searchCtrl,
            hint: 'Buscar sticker por nombre o etiqueta...',
            onChanged: (v) => setState(() => _searchQuery = v),
            onClear: () {
              _searchCtrl.clear();
              setState(() => _searchQuery = '');
            },
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const AdminEmptyState(
                  icon: Icons.auto_awesome_outlined,
                  title: 'No hay stickers en la biblioteca',
                )
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 140,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.82,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, i) {
                    final item = filtered[i];
                    final url = item['url']?.toString() ?? '';
                    final name = item['name']?.toString() ?? 'Sticker';
                    final id = item['id'].toString();

                    return AdminCard(
                      padding: EdgeInsets.zero,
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
                                      errorBuilder: (_, __, ___) =>
                                          AdaptiveIcon(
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
                                      fontSize: 11,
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
                              onTap: () => _deleteApproved(id),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: p.error,
                                  shape: BoxShape.circle,
                                ),
                                child: const AdaptiveIcon(
                                  Icons.delete_outline_rounded,
                                  size: 12,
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
        ),
      ],
    );
  }
}

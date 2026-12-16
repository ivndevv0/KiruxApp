import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../models/post/post_model.dart';
import '../../../services/api/api_service.dart';
import '../../../widgets/common/user_avatar.dart';
import '../../profile/profile_screen.dart';
import '../admin_theme.dart';

class AdminAnonymousTab extends StatefulWidget {
  const AdminAnonymousTab({super.key});

  @override
  State<AdminAnonymousTab> createState() => _AdminAnonymousTabState();
}

class _AdminAnonymousTabState extends State<AdminAnonymousTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  List<Map<String, dynamic>> _posts = [];
  bool _isLoading = true;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final posts = await ApiService.getAdminAnonymousPosts();
      if (mounted) {
        setState(() {
          _posts = posts;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> get _filteredPosts {
    final query = _searchCtrl.text.trim().toLowerCase();
    if (query.isEmpty) return _posts;
    return _posts.where((p) {
      final author =
          (p['realAuthor'] ?? p['profiles']) as Map<String, dynamic>? ?? {};
      final username = (author['username'] ?? '').toString().toLowerCase();
      final fullName = (author['full_name'] ?? '').toString().toLowerCase();
      final content = (p['content'] ?? '').toString().toLowerCase();
      return username.contains(query) ||
          fullName.contains(query) ||
          content.contains(query);
    }).toList();
  }

  String _cleanContent(String content) {
    return PostModel.formatCleanContent(content);
  }

  Future<void> _deletePost(String postId) async {
    final p = AdminPalette.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: adminDialogShape(p),
        title: Text(
          'Eliminar post anónimo',
          style: TextStyle(color: p.text, fontWeight: FontWeight.w700, fontSize: 16),
        ),
        content: Text(
          '¿Estás seguro de que deseas eliminar esta publicación anónima?',
          style: TextStyle(color: p.subtext, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancelar', style: TextStyle(color: p.subtext)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: p.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await ApiService.deletePost(postId);
      setState(
          () => _posts.removeWhere((item) => item['id']?.toString() == postId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Post eliminado correctamente'),
            backgroundColor: p.accent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: p.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = AdminPalette.of(context);

    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: p.accent));
    }

    final posts = _filteredPosts;

    return RefreshIndicator(
      onRefresh: _load,
      color: p.accent,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          AdminBanner(
            icon: Icons.security_rounded,
            color: p.purple,
            title: 'Auditoría de posts anónimos',
            subtitle:
                'Exclusivo para Admin, Dev y CEO. Consulta la identidad real detrás de publicaciones anónimas.',
          ),
          const SizedBox(height: 12),
          AdminSearchField(
            controller: _searchCtrl,
            hint: 'Buscar por usuario real o contenido...',
            onChanged: (_) => setState(() {}),
            onClear: () => setState(() => _searchCtrl.clear()),
          ),
          const SizedBox(height: 14),
          if (posts.isEmpty)
            const AdminEmptyState(
              icon: Icons.visibility_off_rounded,
              title: 'Sin publicaciones anónimas',
              subtitle: 'No hay publicaciones anónimas que coincidan con tu búsqueda.',
            )
          else
            ...posts.map((post) {
              final postId = post['id']?.toString() ?? '';
              final author = (post['realAuthor'] ?? post['profiles'])
                      as Map<String, dynamic>? ??
                  {};
              final authorId = (author['id'] ?? post['user_id'])?.toString() ?? '';
              final username = author['username']?.toString() ?? 'desconocido';
              final fullName = author['full_name']?.toString() ?? '';
              final avatarUrl = author['avatar_url']?.toString() ?? '';
              final email = (post['email'] ?? author['email'])?.toString();
              final rawContent = post['content']?.toString() ?? '';
              final cleanText = _cleanContent(rawContent);
              final createdAt = post['created_at'] != null
                  ? DateTime.tryParse(post['created_at'].toString())
                  : null;

              return AdminCard(
                margin: const EdgeInsets.only(bottom: 10),
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
                      child: Row(
                        children: [
                          UserAvatar(
                            imageUrl: avatarUrl,
                            username: username,
                            radius: 18,
                            onTap: authorId.isNotEmpty
                                ? () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) =>
                                              ProfileScreen(userId: authorId)),
                                    )
                                : null,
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
                                        fullName.isNotEmpty
                                            ? fullName
                                            : '@$username',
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
                                      label: 'Autor real',
                                      color: p.purple,
                                      icon: Icons.visibility_rounded,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  email != null && email.isNotEmpty
                                      ? '@$username · $email'
                                      : '@$username',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      TextStyle(color: p.subtext, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: AdaptiveIcon(Icons.delete_outline_rounded,
                                color: p.error, size: 19),
                            onPressed: () => _deletePost(postId),
                            tooltip: 'Eliminar post',
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: p.divider),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (cleanText.isNotEmpty)
                            Text(
                              cleanText,
                              style: TextStyle(
                                color: p.text,
                                fontSize: 13.5,
                                height: 1.45,
                              ),
                            ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              AdminStatusPill(
                                label: 'Público: Anónimo',
                                color: p.info,
                                icon: Icons.masks_rounded,
                              ),
                              const Spacer(),
                              if (createdAt != null)
                                Text(
                                  '${createdAt.day.toString().padLeft(2, '0')}/${createdAt.month.toString().padLeft(2, '0')}/${createdAt.year} ${createdAt.hour.toString().padLeft(2, '0')}:${createdAt.minute.toString().padLeft(2, '0')}',
                                  style:
                                      TextStyle(color: p.muted, fontSize: 11),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (authorId.isNotEmpty)
                      InkWell(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => ProfileScreen(userId: authorId)),
                        ),
                        borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(14)),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: p.surfaceSubtle,
                            border: Border(
                                top: BorderSide(color: p.divider, width: 1)),
                            borderRadius: const BorderRadius.vertical(
                                bottom: Radius.circular(13)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AdaptiveIcon(Icons.person_search_rounded,
                                  color: p.accent, size: 15),
                              const SizedBox(width: 6),
                              Text(
                                'Ver perfil real del autor',
                                style: TextStyle(
                                  color: p.accent,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

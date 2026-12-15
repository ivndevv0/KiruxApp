import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../models/post/post_model.dart';
import '../../../services/api/api_service.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/common/user_avatar.dart';
import '../../profile/profile_screen.dart';

const _surface = Color(0xFF131B2A);
const _border = Color(0xFF26354A);
const _text = Color(0xFFF1F5F9);
const _sub = Color(0xFF94A3B8);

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
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> get _filteredPosts {
    final query = _searchCtrl.text.trim().toLowerCase();
    if (query.isEmpty) return _posts;
    return _posts.where((p) {
      final author = (p['realAuthor'] ?? p['profiles']) as Map<String, dynamic>? ?? {};
      final username = (author['username'] ?? '').toString().toLowerCase();
      final fullName = (author['full_name'] ?? '').toString().toLowerCase();
      final content = (p['content'] ?? '').toString().toLowerCase();
      return username.contains(query) || fullName.contains(query) || content.contains(query);
    }).toList();
  }

  String _cleanContent(String content) {
    return PostModel.formatCleanContent(content);
  }

  Future<void> _deletePost(String postId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: _border)),
        title: const Text('Eliminar post anónimo', style: TextStyle(color: _text, fontWeight: FontWeight.bold)),
        content: const Text('¿Estás seguro de que deseas eliminar esta publicación anónima?', style: TextStyle(color: _sub)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar', style: TextStyle(color: _sub))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorColor),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await ApiService.deletePost(postId);
      setState(() => _posts.removeWhere((p) => p['id']?.toString() == postId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Post eliminado correctamente'),
            backgroundColor: AppTheme.primaryColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.errorColor),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor));
    }

    final posts = _filteredPosts;

    return RefreshIndicator(
      onRefresh: _load,
      color: AppTheme.primaryColor,
      backgroundColor: _surface,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1B4B).withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.4)),
            ),
            child: const Row(
              children: [
                AdaptiveIcon(Icons.security_rounded, color: Color(0xFF818CF8), size: 24),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Auditoría de Posts Anónimos',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Exclusivo para Admin, Dev y CEO. Aquí puedes ver la identidad real de los usuarios que publicaron de forma anónima.',
                        style: TextStyle(color: Color(0xFFC7D2FE), fontSize: 12, height: 1.3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(color: _text, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Buscar por usuario real o texto...',
              hintStyle: const TextStyle(color: _sub, fontSize: 13),
              prefixIcon: const AdaptiveIcon(Icons.search_rounded, color: AppTheme.primaryColor, size: 20),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const AdaptiveIcon(Icons.clear_rounded, color: _sub, size: 18),
                      onPressed: () => setState(() => _searchCtrl.clear()),
                    )
                  : null,
              filled: true,
              fillColor: _surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _border)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _border)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppTheme.primaryColor)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
          ),
          const SizedBox(height: 14),

          if (posts.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: const Center(
                child: Column(
                  children: [
                    AdaptiveIcon(Icons.visibility_off_rounded, size: 48, color: _sub),
                    SizedBox(height: 12),
                    Text(
                      'No hay publicaciones anónimas que mostrar',
                      style: TextStyle(color: _sub, fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            )
          else
            ...posts.map((p) {
              final postId = p['id']?.toString() ?? '';
              final author = (p['realAuthor'] ?? p['profiles']) as Map<String, dynamic>? ?? {};
              final authorId = (author['id'] ?? p['user_id'])?.toString() ?? '';
              final username = author['username']?.toString() ?? 'desconocido';
              final fullName = author['full_name']?.toString() ?? '';
              final avatarUrl = author['avatar_url']?.toString() ?? '';
              final email = (p['email'] ?? author['email'])?.toString();
              final rawContent = p['content']?.toString() ?? '';
              final cleanText = _cleanContent(rawContent);
              final createdAt = p['created_at'] != null ? DateTime.tryParse(p['created_at'].toString()) : null;

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B132B).withValues(alpha: 0.7),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
                      ),
                      child: Row(
                        children: [
                          UserAvatar(
                            imageUrl: avatarUrl,
                            username: username,
                            radius: 18,
                            onTap: authorId.isNotEmpty
                                ? () => Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => ProfileScreen(userId: authorId)),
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
                                    Text(
                                      fullName.isNotEmpty ? fullName : '@$username',
                                      style: const TextStyle(color: _text, fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF6366F1).withValues(alpha: 0.25),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: const Color(0xFF818CF8).withValues(alpha: 0.4)),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          AdaptiveIcon(Icons.visibility_rounded, color: Color(0xFF818CF8), size: 10),
                                          SizedBox(width: 3),
                                          Text(
                                            'AUTOR REAL',
                                            style: TextStyle(
                                              color: Color(0xFF818CF8),
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  children: [
                                    Text(
                                      '@$username',
                                      style: const TextStyle(color: _sub, fontSize: 11),
                                    ),
                                    if (email != null && email.isNotEmpty) ...[
                                      const SizedBox(width: 6),
                                      Text('• $email', style: const TextStyle(color: _sub, fontSize: 11)),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const AdaptiveIcon(Icons.delete_outline_rounded, color: AppTheme.errorColor, size: 20),
                            onPressed: () => _deletePost(postId),
                            tooltip: 'Eliminar post',
                          ),
                        ],
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (cleanText.isNotEmpty)
                            Text(
                              cleanText,
                              style: const TextStyle(color: _text, fontSize: 14, height: 1.4),
                            ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AdaptiveIcon(Icons.masks_rounded, color: Color(0xFF38BDF8), size: 12),
                                    SizedBox(width: 4),
                                    Text(
                                      'Público: Anónimo',
                                      style: TextStyle(color: Color(0xFF38BDF8), fontSize: 10, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              if (createdAt != null)
                                Text(
                                  '${createdAt.day.toString().padLeft(2, '0')}/${createdAt.month.toString().padLeft(2, '0')}/${createdAt.year} ${createdAt.hour.toString().padLeft(2, '0')}:${createdAt.minute.toString().padLeft(2, '0')}',
                                  style: const TextStyle(color: _sub, fontSize: 11),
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
                          MaterialPageRoute(builder: (_) => ProfileScreen(userId: authorId)),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: const BoxDecoration(
                            border: Border(top: BorderSide(color: _border)),
                          ),
                          child: const Center(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AdaptiveIcon(Icons.person_search_rounded, color: AppTheme.primaryColor, size: 16),
                                SizedBox(width: 6),
                                Text(
                                  'Ver perfil real del autor',
                                  style: TextStyle(color: AppTheme.primaryColor, fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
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

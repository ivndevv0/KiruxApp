import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../models/post/comment_model.dart';
import '../../../models/post/post_model.dart';
import '../../../services/api/api_service.dart';
import '../../profile/profile_screen.dart';
import '../admin_theme.dart';

class AdminPostsTab extends StatefulWidget {
  const AdminPostsTab({super.key});

  @override
  State<AdminPostsTab> createState() => _PostsTabState();
}

class _PostsTabState extends State<AdminPostsTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  List<Map<String, dynamic>> _posts = [];
  bool _isLoading = true;
  final _searchCtrl = TextEditingController();
  String _postFilter = 'all';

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
      final posts = await ApiService.getAdminPosts();
      final postIds = posts.map((p) => p['id'].toString()).toList();
      final Map<String, int> likeCount = {};
      final Map<String, int> commentCount = {};
      if (postIds.isNotEmpty) {
        final lc = await ApiService.getPostLikeCounts(postIds);
        final cc = await ApiService.getPostCommentCounts(postIds);
        likeCount.addAll(lc);
        commentCount.addAll(cc);
      }
      final enriched = posts.map((p) {
        final m = Map<String, dynamic>.from(p);
        m['likeCount'] = likeCount[p['id'].toString()] ??
            int.tryParse(m['likeCount']?.toString() ?? '') ??
            0;
        m['commentCount'] = commentCount[p['id'].toString()] ??
            int.tryParse(m['commentCount']?.toString() ?? '') ??
            0;
        return m;
      }).toList();
      if (mounted) {
        setState(() {
          _posts = enriched;
          _isLoading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('No se pudieron cargar las publicaciones: $error'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  bool _hasPoll(Map<String, dynamic> p) {
    final content = p['content']?.toString() ?? '';
    return content.contains('[POLL:');
  }

  bool _hasImage(Map<String, dynamic> p) {
    final img = p['image_url']?.toString() ?? '';
    final imgs = p['image_urls'];
    if (img.isNotEmpty) return true;
    if (imgs is List && imgs.isNotEmpty) return true;
    final content = p['content']?.toString() ?? '';
    return content.contains('[IMAGES:');
  }

  bool _isAnonymous(Map<String, dynamic> p) {
    return p['is_anonymous'] == true ||
        p['isAnonymous'] == true ||
        (p['content']?.toString().contains('[ANONYMOUS]') ?? false);
  }

  String _cleanContent(String raw) {
    return PostModel.formatCleanContent(raw);
  }

  List<Map<String, dynamic>> get _filteredPosts {
    final q = _searchCtrl.text.trim().toLowerCase();
    List<Map<String, dynamic>> list = List.from(_posts);

    if (q.isNotEmpty) {
      list = list.where((p) {
        final content = p['content']?.toString().toLowerCase() ?? '';
        final user = (p['profiles'] as Map?) ?? {};
        final username = user['username']?.toString().toLowerCase() ?? '';
        final id = p['id']?.toString().toLowerCase() ?? '';
        return content.contains(q) || username.contains(q) || id.contains(q);
      }).toList();
    }

    switch (_postFilter) {
      case 'photos':
        list = list.where(_hasImage).toList();
        break;
      case 'polls':
        list = list.where(_hasPoll).toList();
        break;
      case 'anonymous':
        list = list.where(_isAnonymous).toList();
        break;
      case 'most_liked':
        list.sort((a, b) =>
            ((b['likeCount'] as int?) ?? 0).compareTo((a['likeCount'] as int?) ?? 0));
        break;
      case 'most_commented':
        list.sort((a, b) => ((b['commentCount'] as int?) ?? 0)
            .compareTo((a['commentCount'] as int?) ?? 0));
        break;
      case 'oldest':
        list.sort((a, b) {
          final da = DateTime.tryParse(a['created_at']?.toString() ?? '') ??
              DateTime.now();
          final db2 = DateTime.tryParse(b['created_at']?.toString() ?? '') ??
              DateTime.now();
          return da.compareTo(db2);
        });
        break;
      case 'newest':
        list.sort((a, b) {
          final da = DateTime.tryParse(a['created_at']?.toString() ?? '') ??
              DateTime.now();
          final db2 = DateTime.tryParse(b['created_at']?.toString() ?? '') ??
              DateTime.now();
          return db2.compareTo(da);
        });
        break;
    }
    return list;
  }

  Future<void> _showCommentsModal(String postId, String postTitle) async {
    final p = AdminPalette.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) =>
          _AdminCommentsSheet(postId: postId, postTitle: postTitle),
    );
  }

  Future<void> _showAuthorOptionsModal(
      String authorId, String authorUsername) async {
    final p = AdminPalette.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminSheetHeader(
              title: 'Gestionar @$authorUsername',
              subtitle: 'ID: $authorId',
            ),
            const SizedBox(height: 12),
            Divider(color: p.divider, height: 1),
            const SizedBox(height: 6),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: AdaptiveIcon(Icons.person_outline_rounded, color: p.info),
              title: Text('Ver perfil completo',
                  style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ProfileScreen(userId: authorId)),
                );
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: AdaptiveIcon(Icons.timer_outlined, color: p.warning),
              title: Text('Banear por 1 hora',
                  style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
              onTap: () async {
                Navigator.pop(ctx);
                await ApiService.adminBanUser(authorId,
                    hours: 1, targetUsername: authorUsername);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('@$authorUsername baneado por 1 hora'),
                    backgroundColor: p.warning,
                    behavior: SnackBarBehavior.floating,
                  ));
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading:
                  AdaptiveIcon(Icons.warning_amber_rounded, color: p.error),
              title: Text('Banear por 24 horas',
                  style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
              onTap: () async {
                Navigator.pop(ctx);
                await ApiService.adminBanUser(authorId,
                    hours: 24, targetUsername: authorUsername);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('@$authorUsername baneado por 24 horas'),
                    backgroundColor: p.error,
                    behavior: SnackBarBehavior.floating,
                  ));
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: AdaptiveIcon(Icons.block_rounded, color: p.error),
              title: Text('Ban permanente',
                  style: TextStyle(color: p.error, fontWeight: FontWeight.w700)),
              onTap: () async {
                Navigator.pop(ctx);
                await ApiService.adminBanUser(authorId,
                    hours: 999999, targetUsername: authorUsername);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('@$authorUsername baneado permanentemente'),
                    backgroundColor: p.error,
                    behavior: SnackBarBehavior.floating,
                  ));
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showDeleteWithReason(
      String postId, String? authorUsername, String? content) async {
    final p = AdminPalette.of(context);
    final reasons = [
      'Spam o publicidad no deseada',
      'Lenguaje ofensivo, odio o discriminación',
      'Contenido sexual o explícito no permitido',
      'Acoso, bullying o amenazas',
      'Violencia gráfica o autolesión',
      'Desinformación o suplantación',
      'Infracción de normas generales',
    ];

    String selectedReason = reasons.first;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: p.surface,
          surfaceTintColor: Colors.transparent,
          shape: adminDialogShape(p),
          title: Row(
            children: [
              AdaptiveIcon(Icons.delete_forever_rounded,
                  color: p.error, size: 22),
              const SizedBox(width: 8),
              Text(
                'Eliminar publicación',
                style: TextStyle(
                  color: p.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Selecciona el motivo de eliminación para el registro de auditoría:',
                style: TextStyle(color: p.subtext, fontSize: 13),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: p.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: selectedReason,
                    isExpanded: true,
                    dropdownColor: p.surface,
                    icon: AdaptiveIcon(Icons.arrow_drop_down, color: p.accent),
                    items: reasons
                        .map((r) => DropdownMenuItem(
                              value: r,
                              child: Text(r,
                                  style:
                                      TextStyle(color: p.text, fontSize: 13)),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => selectedReason = val);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: Text('Cancelar', style: TextStyle(color: p.subtext)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogCtx, true),
              style: FilledButton.styleFrom(
                backgroundColor: p.error,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Eliminar y registrar'),
            ),
          ],
        ),
      ),
    );

    if (confirm == true) {
      await ApiService.adminDeletePost(
        postId,
        authorUsername: authorUsername,
        postContent: content != null && content.isNotEmpty
            ? '$content (Motivo: $selectedReason)'
            : 'Motivo: $selectedReason',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Publicación eliminada y registrada en auditoría'),
          backgroundColor: p.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
      _load();
    }
  }

  void _showPostDetails(Map<String, dynamic> post) {
    final p = AdminPalette.of(context);
    final user = (post['profiles'] as Map?) ?? {};
    final rawContent = post['content']?.toString() ?? '';
    final cleanedContent = _cleanContent(rawContent);
    final imageUrl = post['image_url']?.toString();
    final postId = post['id'].toString();
    final authorUsername = user['username']?.toString() ?? 'usuario';
    final authorId = post['user_id']?.toString() ?? '';
    final likes = post['likeCount'] ?? 0;
    final comments = post['commentCount'] ?? 0;
    final createdAt = post['created_at'] != null
        ? DateTime.tryParse(post['created_at'].toString())
        : null;
    final hasPollContent = _hasPoll(post);
    final isAnon = _isAnonymous(post);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AdminSheetHeader(
                title: isAnon ? 'Anónimo' : '@$authorUsername',
                subtitle: createdAt != null ? _formatFullDate(createdAt) : null,
                leading: CircleAvatar(
                  radius: 20,
                  backgroundColor: isAnon
                      ? p.surfaceSubtle
                      : p.accent.withValues(alpha: 0.14),
                  child: Text(
                    isAnon
                        ? '?'
                        : (authorUsername.isNotEmpty
                            ? authorUsername[0].toUpperCase()
                            : '?'),
                    style: TextStyle(
                      color: isAnon ? p.muted : p.accent,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                trailing: IconButton(
                  icon: AdaptiveIcon(Icons.copy_rounded,
                      color: p.subtext, size: 18),
                  tooltip: 'Copiar ID del post',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: postId));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('ID del post copiado'),
                      behavior: SnackBarBehavior.floating,
                    ));
                  },
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                children: [
                  if (imageUrl != null && imageUrl.isNotEmpty)
                    AdminStatusPill(
                        label: 'Foto', icon: Icons.image_rounded, color: p.info),
                  if (hasPollContent)
                    AdminStatusPill(
                        label: 'Encuesta',
                        icon: Icons.poll_rounded,
                        color: p.purple),
                  if (isAnon)
                    AdminStatusPill(
                        label: 'Anónimo',
                        icon: Icons.visibility_off_rounded,
                        color: p.subtext),
                ],
              ),
              if (cleanedContent.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.surfaceSubtle,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.border),
                  ),
                  child: Text(
                    cleanedContent,
                    style: TextStyle(color: p.text, fontSize: 14, height: 1.45),
                  ),
                ),
              ],
              if (imageUrl != null && imageUrl.isNotEmpty) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: p.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _statItem(
                        p, Icons.favorite_rounded, p.error, '$likes', 'Likes'),
                    Container(width: 1, height: 26, color: p.border),
                    _statItem(p, Icons.chat_bubble_rounded, p.info, '$comments',
                        'Comentarios'),
                    Container(width: 1, height: 26, color: p.border),
                    _statItem(
                      p,
                      Icons.tag_rounded,
                      p.subtext,
                      '#${postId.length > 8 ? postId.substring(0, 8) : postId}',
                      'Post ID',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showCommentsModal(
                          postId,
                          cleanedContent.isNotEmpty
                              ? cleanedContent
                              : '@$authorUsername',
                        );
                      },
                      icon: const AdaptiveIcon(
                          Icons.chat_bubble_outline_rounded,
                          size: 15),
                      label: const Text('Comentarios',
                          style: TextStyle(fontSize: 12)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.text,
                        side: BorderSide(color: p.border),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11)),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                    ),
                  ),
                  if (!isAnon) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _showAuthorOptionsModal(authorId, authorUsername);
                        },
                        icon: AdaptiveIcon(Icons.person_rounded,
                            size: 15, color: p.info),
                        label: Text('Autor',
                            style: TextStyle(fontSize: 12, color: p.info)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.info,
                          side: BorderSide(color: p.info.withValues(alpha: 0.4)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11)),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showDeleteWithReason(
                            postId, authorUsername, rawContent);
                      },
                      icon: const AdaptiveIcon(Icons.delete_outline_rounded,
                          size: 15),
                      label: const Text('Eliminar',
                          style: TextStyle(fontSize: 12)),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.error,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11)),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statItem(AdminPalette p, IconData icon, Color color, String value,
      String label) {
    return Column(
      children: [
        Row(
          children: [
            AdaptiveIcon(icon, color: color, size: 13),
            const SizedBox(width: 4),
            Text(
              value,
              style: TextStyle(
                color: p.text,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(color: p.muted, fontSize: 10.5)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = AdminPalette.of(context);
    final list = _filteredPosts;

    final int totalPhotos = _posts.where(_hasImage).length;
    final int totalPolls = _posts.where(_hasPoll).length;
    final int totalAnon = _posts.where(_isAnonymous).length;
    final int totalLikes = _posts.fold<int>(
        0, (sum, item) => sum + ((item['likeCount'] as int?) ?? 0));
    final int totalComments = _posts.fold<int>(
        0, (sum, item) => sum + ((item['commentCount'] as int?) ?? 0));

    return Column(
      children: [
        SizedBox(
          height: 72,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            children: [
              _miniKpi(p, 'Posts', '${_posts.length}', Icons.article_rounded,
                  p.accent),
              const SizedBox(width: 8),
              _miniKpi(p, 'Fotos', '$totalPhotos', Icons.image_rounded, p.info),
              const SizedBox(width: 8),
              _miniKpi(
                  p, 'Encuestas', '$totalPolls', Icons.poll_rounded, p.purple),
              const SizedBox(width: 8),
              _miniKpi(p, 'Anónimos', '$totalAnon',
                  Icons.visibility_off_rounded, p.subtext),
              const SizedBox(width: 8),
              _miniKpi(
                  p, 'Likes', '$totalLikes', Icons.favorite_rounded, p.error),
              const SizedBox(width: 8),
              _miniKpi(p, 'Comentarios', '$totalComments',
                  Icons.chat_bubble_rounded, p.info),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: AdminSearchField(
            controller: _searchCtrl,
            hint: 'Buscar por contenido, @usuario o ID...',
            onChanged: (_) => setState(() {}),
            onClear: () {
              _searchCtrl.clear();
              setState(() {});
            },
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              _filterChip('Todos (${_posts.length})', 'all', Icons.apps_rounded),
              const SizedBox(width: 6),
              _filterChip('Fotos ($totalPhotos)', 'photos', Icons.image_rounded),
              const SizedBox(width: 6),
              _filterChip(
                  'Encuestas ($totalPolls)', 'polls', Icons.poll_rounded),
              const SizedBox(width: 6),
              _filterChip('Anónimos ($totalAnon)', 'anonymous',
                  Icons.visibility_off_rounded),
              const SizedBox(width: 6),
              _filterChip(
                  'Más likes', 'most_liked', Icons.favorite_rounded),
              const SizedBox(width: 6),
              _filterChip(
                  'Más comentados', 'most_commented', Icons.chat_bubble_rounded),
              const SizedBox(width: 6),
              _filterChip('Recientes', 'newest', Icons.bolt_rounded),
              const SizedBox(width: 6),
              _filterChip('Antiguos', 'oldest', Icons.history_rounded),
            ],
          ),
        ),
        if (!_isLoading)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Row(
              children: [
                Text(
                  '${list.length} ${list.length == 1 ? 'resultado' : 'resultados'}',
                  style: TextStyle(
                      color: p.subtext,
                      fontSize: 12,
                      fontWeight: FontWeight.w500),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: _load,
                  child: Row(
                    children: [
                      AdaptiveIcon(Icons.refresh_rounded,
                          color: p.subtext, size: 14),
                      const SizedBox(width: 4),
                      Text('Actualizar',
                          style: TextStyle(color: p.subtext, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: _isLoading
              ? Center(child: CircularProgressIndicator(color: p.accent))
              : RefreshIndicator(
                  onRefresh: _load,
                  color: p.accent,
                  child: list.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 60),
                            AdminEmptyState(
                              icon: Icons.inbox_rounded,
                              title: 'Sin publicaciones',
                              subtitle:
                                  'No hay publicaciones que coincidan con el filtro.',
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                          itemCount: list.length,
                          itemBuilder: (_, i) {
                            return _PostCard(
                              post: list[i],
                              onTap: () => _showPostDetails(list[i]),
                              onComments: () {
                                final item = list[i];
                                final content = _cleanContent(
                                    item['content']?.toString() ?? '');
                                final user = (item['profiles'] as Map?) ?? {};
                                final uname =
                                    user['username']?.toString() ?? 'usuario';
                                _showCommentsModal(
                                  item['id'].toString(),
                                  content.isNotEmpty ? content : '@$uname',
                                );
                              },
                              onAuthor: () {
                                final item = list[i];
                                final user = (item['profiles'] as Map?) ?? {};
                                final authorId =
                                    item['user_id']?.toString() ?? '';
                                final uname =
                                    user['username']?.toString() ?? 'usuario';
                                if (authorId.isNotEmpty) {
                                  _showAuthorOptionsModal(authorId, uname);
                                }
                              },
                              onDelete: () {
                                final item = list[i];
                                final user = (item['profiles'] as Map?) ?? {};
                                final uname = user['username']?.toString();
                                _showDeleteWithReason(item['id'].toString(),
                                    uname, item['content']?.toString());
                              },
                              cleanContent: _cleanContent,
                              hasPoll: _hasPoll,
                              hasImage: _hasImage,
                              isAnon: _isAnonymous,
                            );
                          },
                        ),
                ),
        ),
      ],
    );
  }

  Widget _miniKpi(AdminPalette p, String label, String value, IconData icon,
      Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(child: AdaptiveIcon(icon, color: color, size: 15)),
          ),
          const SizedBox(width: 9),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: p.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  height: 1.1,
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  color: p.subtext,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, String key, IconData icon) {
    return AdminFilterPill(
      label: label,
      icon: icon,
      active: _postFilter == key,
      onTap: () => setState(() => _postFilter = key),
    );
  }

  String _formatFullDate(DateTime d) {
    final months = [
      'ene', 'feb', 'mar', 'abr', 'may', 'jun',
      'jul', 'ago', 'sep', 'oct', 'nov', 'dic'
    ];
    final local = d.toLocal();
    return '${local.day} ${months[local.month - 1]} ${local.year} · ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}

class _PostCard extends StatelessWidget {
  final Map<String, dynamic> post;
  final VoidCallback onTap;
  final VoidCallback onComments;
  final VoidCallback onAuthor;
  final VoidCallback onDelete;
  final String Function(String) cleanContent;
  final bool Function(Map<String, dynamic>) hasPoll;
  final bool Function(Map<String, dynamic>) hasImage;
  final bool Function(Map<String, dynamic>) isAnon;

  const _PostCard({
    required this.post,
    required this.onTap,
    required this.onComments,
    required this.onAuthor,
    required this.onDelete,
    required this.cleanContent,
    required this.hasPoll,
    required this.hasImage,
    required this.isAnon,
  });

  String _relativeTime(String? raw) {
    if (raw == null) return '';
    final d = DateTime.tryParse(raw);
    if (d == null) return '';
    final diff = DateTime.now().difference(d.toLocal());
    if (diff.inMinutes < 1) return 'ahora';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    final months = [
      'ene', 'feb', 'mar', 'abr', 'may', 'jun',
      'jul', 'ago', 'sep', 'oct', 'nov', 'dic'
    ];
    return '${d.toLocal().day} ${months[d.toLocal().month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    final user = (post['profiles'] as Map?) ?? {};
    final authorUsername = user['username']?.toString() ?? 'usuario';
    final authorId = post['user_id']?.toString() ?? '';
    final rawContent = post['content']?.toString() ?? '';
    final clean = cleanContent(rawContent);
    final likes = post['likeCount'] as int? ?? 0;
    final comments = post['commentCount'] as int? ?? 0;
    final anonymous = isAnon(post);
    final hasImg = hasImage(post);
    final hasPollContent = hasPoll(post);
    final imageUrl = post['image_url']?.toString();
    final createdAt = post['created_at']?.toString();

    return AdminCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: anonymous
                      ? p.surfaceSubtle
                      : p.accent.withValues(alpha: 0.14),
                  child: Text(
                    anonymous
                        ? '?'
                        : (authorUsername.isNotEmpty
                            ? authorUsername[0].toUpperCase()
                            : '?'),
                    style: TextStyle(
                      color: anonymous ? p.muted : p.accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        anonymous ? 'Anónimo' : '@$authorUsername',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: anonymous ? p.subtext : p.text,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          if (createdAt != null)
                            Text(
                              _relativeTime(createdAt),
                              style: TextStyle(color: p.muted, fontSize: 11),
                            ),
                          if (hasImg) ...[
                            const SizedBox(width: 6),
                            AdminStatusPill(label: 'Foto', color: p.info),
                          ],
                          if (hasPollContent) ...[
                            const SizedBox(width: 4),
                            AdminStatusPill(label: 'Encuesta', color: p.purple),
                          ],
                          if (anonymous) ...[
                            const SizedBox(width: 4),
                            AdminStatusPill(label: 'Anónimo', color: p.subtext),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                _iconBtn(Icons.chat_bubble_outline_rounded, p.subtext,
                    'Comentarios', onComments),
                if (!anonymous && authorId.isNotEmpty)
                  _iconBtn(
                      Icons.person_outline_rounded, p.info, 'Autor', onAuthor),
                _iconBtn(Icons.delete_outline_rounded, p.error, 'Eliminar',
                    onDelete),
              ],
            ),
          ),
          if (clean.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Text(
                clean.length > 200 ? '${clean.substring(0, 200)}…' : clean,
                style: TextStyle(color: p.text, fontSize: 13.5, height: 1.45),
              ),
            ),
          if (imageUrl != null && imageUrl.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  imageUrl,
                  height: 130,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(),
                ),
              ),
            ),
          if (hasPollContent)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: AdminStatusPill(
                label: 'Incluye encuesta',
                icon: Icons.poll_rounded,
                color: p.purple,
              ),
            ),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 9),
            decoration: BoxDecoration(
              color: p.surfaceSubtle,
              border: Border(top: BorderSide(color: p.divider, width: 1)),
            ),
            child: Row(
              children: [
                AdaptiveIcon(Icons.favorite_rounded, size: 13, color: p.error),
                const SizedBox(width: 4),
                Text(
                  '$likes',
                  style: TextStyle(
                    color: p.subtext,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 14),
                AdaptiveIcon(Icons.chat_bubble_rounded,
                    size: 13, color: p.info),
                const SizedBox(width: 4),
                Text(
                  '$comments',
                  style: TextStyle(
                    color: p.subtext,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  'Ver detalles',
                  style: TextStyle(
                    color: p.accent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 2),
                AdaptiveIcon(Icons.chevron_right_rounded,
                    size: 15, color: p.accent),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconBtn(
      IconData icon, Color color, String tooltip, VoidCallback onPressed) {
    return IconButton(
      onPressed: onPressed,
      icon: AdaptiveIcon(icon, color: color, size: 18),
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
    );
  }
}

class _AdminCommentsSheet extends StatefulWidget {
  final String postId;
  final String postTitle;
  const _AdminCommentsSheet({required this.postId, required this.postTitle});

  @override
  State<_AdminCommentsSheet> createState() => _AdminCommentsSheetState();
}

class _AdminCommentsSheetState extends State<_AdminCommentsSheet> {
  List<CommentModel> _comments = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadComments();
  }

  Future<void> _loadComments() async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiService.getComments(widget.postId);
      if (mounted) {
        setState(() {
          _comments = res;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteComment(String commentId) async {
    final p = AdminPalette.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: adminDialogShape(p),
        title: Text('Eliminar comentario',
            style: TextStyle(
                color: p.text, fontWeight: FontWeight.w700, fontSize: 16)),
        content: Text(
          '¿Estás seguro de que deseas eliminar este comentario? Esta acción no se puede deshacer.',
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
    if (confirm != true) return;

    final backup = List<CommentModel>.from(_comments);
    setState(() {
      _comments.removeWhere((c) => c.id == commentId);
    });

    try {
      await ApiService.deleteComment(commentId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Comentario eliminado correctamente'),
          backgroundColor: p.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _comments = backup);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error al eliminar: $e'),
          backgroundColor: p.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    return Container(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdminSheetHeader(
            title: 'Comentarios (${_comments.length})',
            trailing: IconButton(
              icon: AdaptiveIcon(Icons.refresh_rounded,
                  color: p.subtext, size: 19),
              onPressed: _loadComments,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _isLoading
                ? Center(child: CircularProgressIndicator(color: p.accent))
                : _comments.isEmpty
                    ? const AdminEmptyState(
                        icon: Icons.chat_bubble_outline_rounded,
                        title: 'Sin comentarios',
                        subtitle: 'Esta publicación no tiene comentarios.',
                      )
                    : ListView.builder(
                        itemCount: _comments.length,
                        itemBuilder: (ctx, i) {
                          final c = _comments[i];
                          final username =
                              c.username.isNotEmpty ? c.username : 'usuario';
                          final text = c.content;
                          final commentId = c.id;

                          return AdminCard(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(11),
                            color: p.surfaceSubtle,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 14,
                                  backgroundColor:
                                      p.accent.withValues(alpha: 0.14),
                                  child: Text(
                                    username[0].toUpperCase(),
                                    style: TextStyle(
                                      color: p.accent,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '@$username',
                                        style: TextStyle(
                                          color: p.text,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        text,
                                        style: TextStyle(
                                          color: p.subtext,
                                          fontSize: 12.5,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: AdaptiveIcon(
                                    Icons.delete_outline_rounded,
                                    color: p.error,
                                    size: 18,
                                  ),
                                  onPressed: () => _deleteComment(commentId),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                      minWidth: 32, minHeight: 32),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

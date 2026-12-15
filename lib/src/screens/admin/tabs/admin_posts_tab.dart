import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../models/post/comment_model.dart';
import '../../../models/post/post_model.dart';
import '../../../services/api/api_service.dart';
import '../../../theme/app_theme.dart';
import '../../profile/profile_screen.dart';

const _border = Color(0xFF26354A);
const _surface = Color(0xFF131B2A);
const _card = Color(0xFF1A2640);
const _text = Color(0xFFF1F5F9);
const _sub = Color(0xFF94A3B8);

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
    return p['is_anonymous'] == true || p['isAnonymous'] == true ||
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
            ((b['likeCount'] as int?) ?? 0)
                .compareTo((a['likeCount'] as int?) ?? 0));
        break;
      case 'most_commented':
        list.sort((a, b) =>
            ((b['commentCount'] as int?) ?? 0)
                .compareTo((a['commentCount'] as int?) ?? 0));
        break;
      case 'oldest':
        list.sort((a, b) {
          final da =
              DateTime.tryParse(a['created_at']?.toString() ?? '') ??
                  DateTime.now();
          final db2 =
              DateTime.tryParse(b['created_at']?.toString() ?? '') ??
                  DateTime.now();
          return da.compareTo(db2);
        });
        break;
      case 'newest':
        list.sort((a, b) {
          final da =
              DateTime.tryParse(a['created_at']?.toString() ?? '') ??
                  DateTime.now();
          final db2 =
              DateTime.tryParse(b['created_at']?.toString() ?? '') ??
                  DateTime.now();
          return db2.compareTo(da);
        });
        break;
    }
    return list;
  }

  Future<void> _showCommentsModal(String postId, String postTitle) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) =>
          _AdminCommentsSheet(postId: postId, postTitle: postTitle),
    );
  }

  Future<void> _showAuthorOptionsModal(
      String authorId, String authorUsername) async {
    showModalBottomSheet(
      context: context,
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: _border, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Text('Gestionar autor @$authorUsername',
                style: const TextStyle(
                    color: _text, fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 6),
            Text('ID: $authorId',
                style: const TextStyle(color: _sub, fontSize: 11)),
            const SizedBox(height: 16),
            ListTile(
              leading: const AdaptiveIcon(Icons.person_outline_rounded,
                  color: Color(0xFF007AFF)),
              title: const Text('Ver perfil completo',
                  style: TextStyle(color: _text, fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => ProfileScreen(userId: authorId)));
              },
            ),
            ListTile(
              leading:
                  const AdaptiveIcon(Icons.timer_outlined, color: Colors.orange),
              title: const Text('Banear por 1 hora',
                  style: TextStyle(color: _text, fontWeight: FontWeight.w600)),
              onTap: () async {
                Navigator.pop(ctx);
                await ApiService.adminBanUser(authorId,
                    hours: 1, targetUsername: authorUsername);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('@$authorUsername baneado por 1 hora'),
                    backgroundColor: Colors.orange,
                    behavior: SnackBarBehavior.floating,
                  ));
                }
              },
            ),
            ListTile(
              leading: const AdaptiveIcon(Icons.warning_amber_rounded,
                  color: Colors.redAccent),
              title: const Text('Banear por 24 horas',
                  style: TextStyle(color: _text, fontWeight: FontWeight.w600)),
              onTap: () async {
                Navigator.pop(ctx);
                await ApiService.adminBanUser(authorId,
                    hours: 24, targetUsername: authorUsername);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('@$authorUsername baneado por 24 horas'),
                    backgroundColor: Colors.redAccent,
                    behavior: SnackBarBehavior.floating,
                  ));
                }
              },
            ),
            ListTile(
              leading: const AdaptiveIcon(Icons.block_rounded, color: Colors.red),
              title: const Text('Ban permanente',
                  style: TextStyle(
                      color: Colors.red, fontWeight: FontWeight.w700)),
              onTap: () async {
                Navigator.pop(ctx);
                await ApiService.adminBanUser(authorId,
                    hours: 999999, targetUsername: authorUsername);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content:
                        Text('@$authorUsername baneado permanentemente'),
                    backgroundColor: Colors.red,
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
          backgroundColor: _surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Row(
            children: [
              AdaptiveIcon(Icons.delete_forever_rounded,
                  color: Colors.redAccent, size: 22),
              SizedBox(width: 8),
              Text('Eliminar Publicación',
                  style: TextStyle(
                      color: _text,
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                  'Selecciona el motivo de eliminación para el registro de auditoría:',
                  style: TextStyle(color: _sub, fontSize: 13)),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: selectedReason,
                    isExpanded: true,
                    dropdownColor: _surface,
                    icon: const AdaptiveIcon(Icons.arrow_drop_down,
                        color: AppTheme.primaryColor),
                    items: reasons
                        .map((r) => DropdownMenuItem(
                              value: r,
                              child: Text(r,
                                  style: const TextStyle(
                                      color: _text, fontSize: 13)),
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
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogCtx, true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Eliminar y Registrar Log'),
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
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Publicación eliminada y registrada en auditoría'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
      _load();
    }
  }

  void _showPostDetails(Map<String, dynamic> p) {
    final user = (p['profiles'] as Map?) ?? {};
    final rawContent = p['content']?.toString() ?? '';
    final cleanedContent = _cleanContent(rawContent);
    final imageUrl = p['image_url']?.toString();
    final postId = p['id'].toString();
    final authorUsername = user['username']?.toString() ?? 'usuario';
    final authorId = p['user_id']?.toString() ?? '';
    final likes = p['likeCount'] ?? 0;
    final comments = p['commentCount'] ?? 0;
    final createdAt = p['created_at'] != null
        ? DateTime.tryParse(p['created_at'].toString())
        : null;
    final hasPollContent = _hasPoll(p);
    final isAnon = _isAnonymous(p);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: _border, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isAnon
                          ? Colors.grey.shade800
                          : AppTheme.primaryColor.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        isAnon ? '?' : authorUsername[0].toUpperCase(),
                        style: TextStyle(
                          color: isAnon ? Colors.grey : AppTheme.primaryColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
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
                          isAnon ? 'Anónimo' : '@$authorUsername',
                          style: TextStyle(
                            color: isAnon ? _sub : _text,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        if (createdAt != null)
                          Text(
                            _formatFullDate(createdAt),
                            style:
                                const TextStyle(color: _sub, fontSize: 11),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const AdaptiveIcon(Icons.copy_rounded,
                        color: AppTheme.primaryColor, size: 18),
                    tooltip: 'Copiar ID del Post',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: postId));
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('ID del post copiado'),
                          behavior: SnackBarBehavior.floating));
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                children: [
                  if (imageUrl != null && imageUrl.isNotEmpty)
                    _typeBadge('📸 Foto', const Color(0xFF007AFF)),
                  if (hasPollContent)
                    _typeBadge('📊 Encuesta', const Color(0xFF8B5CF6)),
                  if (isAnon)
                    _typeBadge('🎭 Anónimo', const Color(0xFF94A3B8)),
                ],
              ),
              if (cleanedContent.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _border),
                  ),
                  child: Text(cleanedContent,
                      style: const TextStyle(
                          color: _text, fontSize: 14, height: 1.4)),
                ),
              ],
              if (imageUrl != null && imageUrl.isNotEmpty) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _statItem(Icons.favorite_rounded, Colors.redAccent,
                        '$likes', 'Likes'),
                    Container(width: 1, height: 30, color: _border),
                    _statItem(Icons.chat_bubble_rounded, Colors.blueAccent,
                        '$comments', 'Comentarios'),
                    Container(width: 1, height: 30, color: _border),
                    _statItem(Icons.tag_rounded, _sub, '#${postId.substring(0, 8)}', 'Post ID'),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showCommentsModal(postId,
                            cleanedContent.isNotEmpty ? cleanedContent : '@$authorUsername');
                      },
                      icon: const AdaptiveIcon(Icons.chat_bubble_outline_rounded,
                          size: 16),
                      label: const Text('Comentarios'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primaryColor,
                        side: const BorderSide(color: AppTheme.primaryColor),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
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
                        icon: const AdaptiveIcon(Icons.person_rounded, size: 16),
                        label: const Text('Autor'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF007AFF),
                          side: const BorderSide(color: Color(0xFF007AFF)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showDeleteWithReason(
                            postId, authorUsername, rawContent);
                      },
                      icon: const AdaptiveIcon(Icons.delete_outline_rounded, size: 16),
                      label: const Text('Eliminar'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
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

  Widget _typeBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }

  Widget _statItem(IconData icon, Color color, String value, String label) {
    return Column(
      children: [
        Row(children: [
          AdaptiveIcon(icon, color: color, size: 14),
          const SizedBox(width: 4),
          Text(value,
              style: TextStyle(
                  color: color, fontWeight: FontWeight.w800, fontSize: 14)),
        ]),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: _sub, fontSize: 10)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final list = _filteredPosts;

    final int totalPhotos = _posts.where(_hasImage).length;
    final int totalPolls = _posts.where(_hasPoll).length;
    final int totalAnon = _posts.where(_isAnonymous).length;
    final int totalLikes = _posts.fold<int>(
        0, (sum, p) => sum + ((p['likeCount'] as int?) ?? 0));
    final int totalComments = _posts.fold<int>(
        0, (sum, p) => sum + ((p['commentCount'] as int?) ?? 0));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Resumen de publicaciones',
                  style: TextStyle(
                      color: _sub,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5)),
              const SizedBox(height: 8),
              Row(
                children: [
                  _statCard('Posts', '${_posts.length}',
                      Icons.article_rounded, AppTheme.primaryColor),
                  const SizedBox(width: 6),
                  _statCard('Fotos', '$totalPhotos',
                      Icons.image_rounded, const Color(0xFF007AFF)),
                  const SizedBox(width: 6),
                  _statCard('Encuestas', '$totalPolls',
                      Icons.poll_rounded, const Color(0xFF8B5CF6)),
                  const SizedBox(width: 6),
                  _statCard('Anónimos', '$totalAnon',
                      Icons.visibility_off_rounded, const Color(0xFF94A3B8)),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  _statCard('Likes totales', '$totalLikes',
                      Icons.favorite_rounded, Colors.redAccent),
                  const SizedBox(width: 6),
                  _statCard('Comentarios', '$totalComments',
                      Icons.chat_bubble_rounded, Colors.blueAccent),
                ],
              ),
            ],
          ),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
          child: TextField(
            controller: _searchCtrl,
            style: const TextStyle(color: _text),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Buscar por contenido, @usuario o ID...',
              hintStyle: const TextStyle(color: _sub, fontSize: 13),
              prefixIcon: const AdaptiveIcon(Icons.search, color: _sub, size: 20),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const AdaptiveIcon(Icons.clear, color: _sub, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                      })
                  : null,
              filled: true,
              fillColor: _surface,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _border)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _border)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide:
                      const BorderSide(color: AppTheme.primaryColor)),
            ),
          ),
        ),

        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Row(
            children: [
              _filterChip('Todos (${_posts.length})', 'all',
                  Icons.apps_rounded),
              const SizedBox(width: 6),
              _filterChip('📸 Fotos ($totalPhotos)', 'photos',
                  Icons.image_rounded),
              const SizedBox(width: 6),
              _filterChip('📊 Encuestas ($totalPolls)', 'polls',
                  Icons.poll_rounded),
              const SizedBox(width: 6),
              _filterChip('🎭 Anónimos ($totalAnon)', 'anonymous',
                  Icons.visibility_off_rounded),
              const SizedBox(width: 6),
              _filterChip('🔥 Más Likes', 'most_liked',
                  Icons.favorite_rounded),
              const SizedBox(width: 6),
              _filterChip('💬 Más Comentados', 'most_commented',
                  Icons.chat_bubble_rounded),
              const SizedBox(width: 6),
              _filterChip('⚡ Más Recientes', 'newest',
                  Icons.bolt_rounded),
              const SizedBox(width: 6),
              _filterChip('🕰️ Más Antiguos', 'oldest',
                  Icons.history_rounded),
            ],
          ),
        ),

        if (!_isLoading)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Row(
              children: [
                Text(
                  '${list.length} ${list.length == 1 ? 'resultado' : 'resultados'}',
                  style: const TextStyle(
                      color: _sub, fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: _load,
                  child: const Row(
                    children: [
                      AdaptiveIcon(Icons.refresh_rounded, color: _sub, size: 14),
                      SizedBox(width: 4),
                      Text('Actualizar',
                          style: TextStyle(color: _sub, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),

        Expanded(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(
                      color: AppTheme.primaryColor))
              : RefreshIndicator(
                  onRefresh: _load,
                  color: AppTheme.primaryColor,
                  child: list.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AdaptiveIcon(Icons.inbox_rounded,
                                  color: _sub.withValues(alpha: 0.5),
                                  size: 48),
                              const SizedBox(height: 12),
                              const Text(
                                  'No hay publicaciones que coincidan',
                                  style: TextStyle(color: _sub)),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                          itemCount: list.length,
                          itemBuilder: (_, i) {
                            return _PostCard(
                              post: list[i],
                              onTap: () => _showPostDetails(list[i]),
                              onComments: () {
                                final p = list[i];
                                final content = _cleanContent(
                                    p['content']?.toString() ?? '');
                                final user = (p['profiles'] as Map?) ?? {};
                                final uname =
                                    user['username']?.toString() ??
                                        'usuario';
                                _showCommentsModal(p['id'].toString(),
                                    content.isNotEmpty ? content : '@$uname');
                              },
                              onAuthor: () {
                                final p = list[i];
                                final user = (p['profiles'] as Map?) ?? {};
                                final authorId =
                                    p['user_id']?.toString() ?? '';
                                final uname =
                                    user['username']?.toString() ??
                                        'usuario';
                                if (authorId.isNotEmpty) {
                                  _showAuthorOptionsModal(authorId, uname);
                                }
                              },
                              onDelete: () {
                                final p = list[i];
                                final user = (p['profiles'] as Map?) ?? {};
                                final uname =
                                    user['username']?.toString();
                                _showDeleteWithReason(p['id'].toString(),
                                    uname, p['content']?.toString());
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

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            AdaptiveIcon(icon, color: color, size: 16),
            const SizedBox(height: 4),
            Text(value,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.w900, fontSize: 16)),
            Text(label,
                style: const TextStyle(
                    color: _sub, fontSize: 9, fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String label, String key, IconData icon) {
    final active = _postFilter == key;
    return GestureDetector(
      onTap: () => setState(() => _postFilter = key),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? AppTheme.primaryColor.withValues(alpha: 0.15)
              : _surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: active ? AppTheme.primaryColor : _border, width: 1.5),
        ),
        child: Text(
          label,
          style: TextStyle(
              color: active ? AppTheme.primaryColor : _sub,
              fontSize: 11,
              fontWeight: active ? FontWeight.w800 : FontWeight.w600),
        ),
      ),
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

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: anonymous
                          ? Colors.grey.shade800
                          : AppTheme.primaryColor.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        anonymous ? '?' : authorUsername[0].toUpperCase(),
                        style: TextStyle(
                          color: anonymous
                              ? Colors.grey
                              : AppTheme.primaryColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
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
                          style: TextStyle(
                            color: anonymous ? _sub : _text,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            if (createdAt != null)
                              Text(
                                _relativeTime(createdAt),
                                style: const TextStyle(
                                    color: _sub, fontSize: 11),
                              ),
                            const SizedBox(width: 6),
                            if (hasImg)
                              _miniTag('📸', const Color(0xFF007AFF)),
                            if (hasPollContent) ...[
                              const SizedBox(width: 4),
                              _miniTag('📊', const Color(0xFF8B5CF6)),
                            ],
                            if (anonymous) ...[
                              const SizedBox(width: 4),
                              _miniTag('🎭', const Color(0xFF94A3B8)),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  _iconBtn(Icons.chat_bubble_outline_rounded, _sub,
                      'Comentarios', onComments),
                  if (!anonymous && authorId.isNotEmpty)
                    _iconBtn(Icons.person_outline_rounded, const Color(0xFF007AFF),
                        'Autor', onAuthor),
                  _iconBtn(Icons.delete_outline_rounded, Colors.redAccent,
                      'Eliminar', onDelete),
                ],
              ),
            ),

            if (clean.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Text(
                  clean.length > 200 ? '${clean.substring(0, 200)}…' : clean,
                  style: const TextStyle(
                      color: Color(0xFFCBD5E1), fontSize: 13, height: 1.5),
                ),
              ),

            if (imageUrl != null && imageUrl.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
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
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8B5CF6).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.3)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AdaptiveIcon(Icons.poll_rounded,
                          size: 14, color: Color(0xFF8B5CF6)),
                      SizedBox(width: 6),
                      Text('Esta publicación contiene una encuesta',
                          style: TextStyle(
                              color: Color(0xFF8B5CF6),
                              fontSize: 11,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),

            Container(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.15),
                borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(16)),
              ),
              child: Row(
                children: [
                  const AdaptiveIcon(Icons.favorite_rounded,
                      size: 13, color: Colors.redAccent),
                  const SizedBox(width: 4),
                  Text('$likes',
                      style: const TextStyle(
                          color: _sub,
                          fontSize: 12,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(width: 14),
                  const AdaptiveIcon(Icons.chat_bubble_rounded,
                      size: 13, color: Colors.blueAccent),
                  const SizedBox(width: 4),
                  Text('$comments',
                      style: const TextStyle(
                          color: _sub,
                          fontSize: 12,
                          fontWeight: FontWeight.w600)),
                  const Spacer(),
                  Text(
                    'Ver detalles →',
                    style: TextStyle(
                        color: AppTheme.primaryColor.withValues(alpha: 0.7),
                        fontSize: 11,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniTag(String emoji, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(emoji, style: const TextStyle(fontSize: 10)),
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
  const _AdminCommentsSheet(
      {required this.postId, required this.postTitle});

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
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Eliminar comentario',
            style: TextStyle(color: _text, fontWeight: FontWeight.bold)),
        content: const Text(
            '¿Estás seguro de que deseas eliminar este comentario? Esta acción no se puede deshacer.',
            style: TextStyle(color: _sub)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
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
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Comentario eliminado correctamente 🗑️'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _comments = backup);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error al eliminar: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: _border, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const AdaptiveIcon(Icons.chat_bubble_rounded,
                  color: AppTheme.primaryColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Comentarios (${_comments.length})',
                    style: const TextStyle(
                        color: _text,
                        fontWeight: FontWeight.w800,
                        fontSize: 16)),
              ),
              IconButton(
                icon: const AdaptiveIcon(Icons.refresh_rounded, color: _sub, size: 18),
                onPressed: _loadComments,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                        color: AppTheme.primaryColor))
                : _comments.isEmpty
                    ? const Center(
                        child: Text('Esta publicación no tiene comentarios',
                            style: TextStyle(color: _sub)))
                    : ListView.builder(
                        itemCount: _comments.length,
                        itemBuilder: (ctx, i) {
                          final c = _comments[i];
                          final username = c.username.isNotEmpty
                              ? c.username
                              : 'usuario';
                          final text = c.content;
                          final commentId = c.id;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _border),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 14,
                                  backgroundColor: AppTheme.primaryColor
                                      .withValues(alpha: 0.2),
                                  child: Text(
                                      username[0].toUpperCase(),
                                      style: const TextStyle(
                                          color: AppTheme.primaryColor,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11)),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text('@$username',
                                          style: const TextStyle(
                                              color: AppTheme.primaryColor,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12)),
                                      const SizedBox(height: 2),
                                      Text(text,
                                          style: const TextStyle(
                                              color: _text, fontSize: 12)),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const AdaptiveIcon(
                                      Icons.delete_outline_rounded,
                                      color: Colors.redAccent,
                                      size: 18),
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

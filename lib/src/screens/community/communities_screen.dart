import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/community/community_model.dart';
import '../../models/user/user_model.dart';
import '../../services/api/api_service.dart';
import '../../services/auth/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';
import '../../widgets/community/community_visuals.dart';
import '../../widgets/dialogs/profile_media_cropper_dialog.dart';
import '../search/search_screen.dart';
import 'community_detail_screen.dart';

class CommunitiesScreen extends StatefulWidget {
  const CommunitiesScreen({super.key});

  @override
  State<CommunitiesScreen> createState() => _CommunitiesScreenState();
}

class _CommunitiesScreenState extends State<CommunitiesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _communityScrollCtrl = ScrollController();
  Timer? _searchDebounce;

  static const int _communityPageSize = 40;

  List<CommunityModel> _communities = [];
  UserModel? _currentUser;
  String? _currentUserId;
  String? _joiningCommunityId;
  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _isLoadingMore = false;
  bool _hasMoreCommunities = true;
  int _communityOffset = 0;
  int _communityLoadGeneration = 0;
  String _activeFilter = 'all'; // 'all', 'mine', 'created', or category id

  final List<Map<String, dynamic>> _filterPills = const [
    {'id': 'all', 'label': 'Todas', 'icon': Icons.apps_rounded},
    {'id': 'mine', 'label': 'Mis Comunidades', 'icon': Icons.star_rounded},
    {
      'id': 'created',
      'label': 'Creadas por mí',
      'icon': Icons.workspace_premium_rounded
    },
    {'id': 'tecnologia', 'label': 'Tecnología', 'icon': Icons.memory_rounded},
    {'id': 'gaming', 'label': 'Gaming', 'icon': Icons.sports_esports_rounded},
    {'id': 'arte', 'label': 'Arte y Foto', 'icon': Icons.palette_rounded},
    {'id': 'musica', 'label': 'Música', 'icon': Icons.music_note_rounded},
    {
      'id': 'memes',
      'label': 'Humor',
      'icon': Icons.sentiment_very_satisfied_rounded
    },
    {
      'id': 'deportes',
      'label': 'Deportes',
      'icon': Icons.sports_soccer_rounded
    },
    {'id': 'anime', 'label': 'Anime', 'icon': Icons.auto_stories_rounded},
    {'id': 'general', 'label': 'General', 'icon': Icons.public_rounded},
  ];

  String? get _currentUid =>
      _currentUserId ?? _currentUser?.id ?? AuthService.instance?.currentUserId;

  @override
  void initState() {
    super.initState();
    _communityScrollCtrl.addListener(_onCommunityScroll);
    _loadUser();
    _loadCommunities();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    _communityScrollCtrl
      ..removeListener(_onCommunityScroll)
      ..dispose();
    super.dispose();
  }

  Future<void> _loadUser() async {
    try {
      final auth = AuthService.instance;
      if (auth?.currentUserId != null) {
        _currentUserId = auth!.currentUserId;
        if (auth.user != null) {
          _currentUser = UserModel.fromJson(auth.user!);
        }
      }
      final uid = await AuthService.getCurrentUserId();
      if (uid != null && uid.isNotEmpty) _currentUserId = uid;
      if (mounted) setState(() {});
    } catch (_) {}
  }

  void _onSearchChanged(String query) {
    _searchDebounce?.cancel();
    setState(() {});
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _loadCommunities();
    });
  }

  void _onCommunityScroll() {
    if (!_communityScrollCtrl.hasClients ||
        _communityScrollCtrl.position.extentAfter > 500) {
      return;
    }
    _loadCommunities(loadMore: true);
  }

  Future<void> _loadCommunities({bool loadMore = false}) async {
    if (loadMore &&
        (_isLoading ||
            _isRefreshing ||
            _isLoadingMore ||
            !_hasMoreCommunities)) {
      return;
    }

    final generation =
        loadMore ? _communityLoadGeneration : ++_communityLoadGeneration;
    final query = _searchCtrl.text.trim();
    final isMine = _activeFilter == 'mine';
    final isCreated = _activeFilter == 'created';
    final category =
        (isMine || isCreated || _activeFilter == 'all') ? null : _activeFilter;

    if (mounted) {
      setState(() {
        if (loadMore) {
          _isLoadingMore = true;
        } else {
          _communityOffset = 0;
          _hasMoreCommunities = true;
          _isLoading = _communities.isEmpty;
          _isRefreshing = _communities.isNotEmpty;
        }
      });
    }

    if (!loadMore &&
        _communities.isEmpty &&
        query.isEmpty &&
        category == null &&
        !isMine &&
        !isCreated) {
      final cached = await ApiService.getCachedCommunities();
      if (mounted &&
          generation == _communityLoadGeneration &&
          _communities.isEmpty &&
          cached.isNotEmpty) {
        setState(() {
          _communities = cached;
          _isLoading = false;
          _isRefreshing = true;
        });
      }
    }

    try {
      final list = await ApiService.getCommunities(
        query: query,
        category: category,
        mine: isMine,
        created: isCreated,
        limit: _communityPageSize,
        offset: loadMore ? _communityOffset : 0,
      );

      if (mounted && generation == _communityLoadGeneration) {
        setState(() {
          if (loadMore) {
            final knownIds =
                _communities.map((community) => community.id).toSet();
            final added =
                list.where((community) => knownIds.add(community.id)).toList();
            _communities.addAll(added);
            _hasMoreCommunities =
                list.length >= _communityPageSize && added.isNotEmpty;
          } else {
            _communities = list;
            _hasMoreCommunities = list.length >= _communityPageSize;
          }
          _communityOffset =
              loadMore ? _communityOffset + list.length : list.length;
          _isLoading = false;
          _isRefreshing = false;
          _isLoadingMore = false;
        });
      }
    } catch (_) {
      if (mounted && generation == _communityLoadGeneration) {
        setState(() {
          _isLoading = false;
          _isRefreshing = false;
          _isLoadingMore = false;
        });
      }
    }
  }

  Future<void> _toggleJoin(CommunityModel comm) async {
    final token = await AuthService.getToken();
    if (!mounted) return;
    if (token == null || token.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Inicia sesión para unirte a comunidades')),
      );
      return;
    }

    final myUid = _currentUid;
    final isOwner = comm.isOwner ||
        (myUid != null && myUid.isNotEmpty && myUid == comm.creatorId);

    if (isOwner) {
      Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => CommunityDetailScreen(community: comm)),
      ).then((_) => _loadCommunities());
      return;
    }

    if (comm.isMember) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('¿Salir de ${comm.name}?'),
          content: const Text(
              'Dejarás de recibir publicaciones y novedades exclusivas de esta comunidad.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.of(ctx).error,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salir'),
            ),
          ],
        ),
      );
      if (!mounted || confirm != true) return;
    }

    setState(() => _joiningCommunityId = comm.id);

    Map<String, dynamic> res;
    try {
      res = comm.isMember
          ? await ApiService.leaveCommunity(comm.id)
          : await ApiService.joinCommunity(comm.id);
    } catch (_) {
      if (!mounted) return;
      setState(() => _joiningCommunityId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('No se pudo actualizar la comunidad. Inténtalo de nuevo.'),
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _joiningCommunityId = null);

    if (res['success'] == true) {
      final isJoined = res['is_member'] == true;
      final newCount = (res['members_count'] as int?) ??
          (isJoined
              ? comm.membersCount + 1
              : (comm.membersCount > 0 ? comm.membersCount - 1 : 0));

      setState(() {
        ++_communityLoadGeneration;
        _isLoading = false;
        _isRefreshing = false;
        _isLoadingMore = false;
        _communities = _communities
            .map((c) {
              if (c.id == comm.id) {
                return c.copyWith(
                  clearUserRole: !isJoined,
                  isAdminOrOwner: isJoined && c.isAdminOrOwner,
                  isMember: isJoined,
                  membersCount: newCount,
                  userRole:
                      isJoined ? (res['role']?.toString() ?? 'member') : null,
                );
              }
              return c;
            })
            .where((c) => _activeFilter != 'mine' || c.isMember || c.isOwner)
            .toList();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message']?.toString() ??
              (isJoined
                  ? '¡Te has unido a ${comm.name}!'
                  : 'Has salido de ${comm.name}')),
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              res['error']?.toString() ?? 'No se pudo actualizar la membresía'),
          backgroundColor: AppColors.of(context).error,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _openCreateCommunityDialog() {
    final colors = AppColors.of(context);
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final rulesCtrl = TextEditingController();
    String category = 'general';
    String liveSlug = '';
    bool isPrivate = false;
    String? avatarUrl;
    String? bannerUrl;
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              height: MediaQuery.of(ctx).size.height * 0.90,
              decoration: BoxDecoration(
                color: colors.bg,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Crear Comunidad',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: colors.text,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        // Nombre
                        TextField(
                          controller: nameCtrl,
                          onChanged: (val) {
                            setModalState(() {
                              liveSlug = val
                                  .toLowerCase()
                                  .trim()
                                  .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
                                  .replaceAll(RegExp(r'^-+|-+$'), '');
                            });
                          },
                          decoration: InputDecoration(
                            labelText: 'Nombre de la comunidad *',
                            hintText: 'Ej. Kirux Devs',
                            filled: true,
                            fillColor: colors.cardElevated,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                        if (liveSlug.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: Text(
                              'Identificador único: c/$liveSlug',
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),

                        // Categoría
                        DropdownButtonFormField<String>(
                          initialValue: category,
                          decoration: InputDecoration(
                            labelText: 'Categoría temática *',
                            filled: true,
                            fillColor: colors.cardElevated,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          dropdownColor: colors.cardElevated,
                          items: CommunityCategoryStyle.all
                              .where((c) => c.id != 'all')
                              .map((c) => DropdownMenuItem(
                                    value: c.id,
                                    child: Row(
                                      children: [
                                        Icon(c.icon,
                                            size: 18, color: colors.primary),
                                        const SizedBox(width: 8),
                                        Text(c.label,
                                            style:
                                                TextStyle(color: colors.text)),
                                      ],
                                    ),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setModalState(() => category = v);
                          },
                        ),
                        const SizedBox(height: 14),

                        // Descripción
                        TextField(
                          controller: descCtrl,
                          minLines: 2,
                          maxLines: 5,
                          keyboardType: TextInputType.multiline,
                          decoration: InputDecoration(
                            labelText: 'Descripción del espacio',
                            hintText:
                                '¿De qué trata esta comunidad y qué encontrarán los miembros?',
                            filled: true,
                            fillColor: colors.cardElevated,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Normas
                        TextField(
                          controller: rulesCtrl,
                          minLines: 2,
                          maxLines: 6,
                          keyboardType: TextInputType.multiline,
                          decoration: InputDecoration(
                            labelText: 'Normas y reglas de convivencia',
                            hintText:
                                '1. Respetar a todos los miembros\n2. Compartir contenido relevante',
                            filled: true,
                            fillColor: colors.cardElevated,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Subida de imagen
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  side: BorderSide(color: colors.border),
                                ),
                                icon: Icon(
                                  bannerUrl != null
                                      ? Icons.check_circle_rounded
                                      : Icons.image_rounded,
                                  size: 18,
                                  color:
                                      bannerUrl != null ? colors.primary : null,
                                ),
                                label: Text(
                                  bannerUrl != null
                                      ? 'Banner subido'
                                      : 'Subir banner',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: bannerUrl != null
                                        ? colors.primary
                                        : colors.text,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                onPressed: () async {
                                  final picker = ImagePicker();
                                  final img = await picker.pickImage(
                                      source: ImageSource.gallery,
                                      imageQuality: 90,
                                      maxWidth: 1400);
                                  if (img != null) {
                                    final bytes = await img.readAsBytes();
                                    if (!ctx.mounted) return;
                                    final cropped =
                                        await ProfileMediaCropperDialog.show(
                                      ctx,
                                      imageBytes: bytes,
                                      isAvatar: false,
                                    );
                                    if (cropped != null) {
                                      final croppedFile = XFile.fromData(
                                          cropped,
                                          name: 'comm_banner.png',
                                          mimeType: 'image/png');
                                      try {
                                        final up =
                                            await ApiService.uploadBanner(
                                          croppedFile,
                                          throwOnError: true,
                                        );
                                        if (up != null) {
                                          setModalState(() => bannerUrl = up);
                                        } else if (ctx.mounted) {
                                          ScaffoldMessenger.of(ctx)
                                              .showSnackBar(
                                            const SnackBar(
                                                content: Text(
                                                    'No se pudo subir el banner. Inténtalo de nuevo.')),
                                          );
                                        }
                                      } catch (error) {
                                        if (ctx.mounted) {
                                          ScaffoldMessenger.of(ctx)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                  'No se pudo subir el banner: $error'),
                                            ),
                                          );
                                        }
                                      }
                                    }
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  side: BorderSide(color: colors.border),
                                ),
                                icon: Icon(
                                  avatarUrl != null
                                      ? Icons.check_circle_rounded
                                      : Icons.account_circle_rounded,
                                  size: 18,
                                  color:
                                      avatarUrl != null ? colors.primary : null,
                                ),
                                label: Text(
                                  avatarUrl != null
                                      ? 'Icono subido'
                                      : 'Subir icono',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: avatarUrl != null
                                        ? colors.primary
                                        : colors.text,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                onPressed: () async {
                                  final picker = ImagePicker();
                                  final img = await picker.pickImage(
                                      source: ImageSource.gallery,
                                      imageQuality: 90,
                                      maxWidth: 800);
                                  if (img != null) {
                                    final bytes = await img.readAsBytes();
                                    if (!ctx.mounted) return;
                                    final cropped =
                                        await ProfileMediaCropperDialog.show(
                                      ctx,
                                      imageBytes: bytes,
                                      isAvatar: true,
                                    );
                                    if (cropped != null) {
                                      try {
                                        final up =
                                            await ApiService.uploadAvatar(
                                          cropped,
                                          throwOnError: true,
                                        );
                                        if (up != null) {
                                          setModalState(() => avatarUrl = up);
                                        } else if (ctx.mounted) {
                                          ScaffoldMessenger.of(ctx)
                                              .showSnackBar(
                                            const SnackBar(
                                                content: Text(
                                                    'No se pudo subir el icono. Inténtalo de nuevo.')),
                                          );
                                        }
                                      } catch (error) {
                                        if (ctx.mounted) {
                                          ScaffoldMessenger.of(ctx)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                  'No se pudo subir el icono: $error'),
                                            ),
                                          );
                                        }
                                      }
                                    }
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Switch privada
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Comunidad Privada',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text(
                            'Solo los miembros aprobados pueden ver publicaciones.',
                            style:
                                TextStyle(color: colors.subtext, fontSize: 12),
                          ),
                          value: isPrivate,
                          activeThumbColor: colors.primary,
                          onChanged: (val) =>
                              setModalState(() => isPrivate = val),
                        ),
                        const SizedBox(height: 24),

                        // Botón enviar
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colors.primary,
                              foregroundColor: colors.onPrimary,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              elevation: 0,
                            ),
                            onPressed: isSubmitting
                                ? null
                                : () async {
                                    final name = nameCtrl.text.trim();
                                    if (name.isEmpty) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                            content: Text(
                                                'Por favor indica un nombre para la comunidad')),
                                      );
                                      return;
                                    }
                                    final messenger =
                                        ScaffoldMessenger.of(context);
                                    final nav = Navigator.of(context);
                                    setModalState(() => isSubmitting = true);
                                    CommunityModel? created;
                                    try {
                                      created =
                                          await ApiService.createCommunity(
                                        name: name,
                                        description: descCtrl.text.trim(),
                                        category: category,
                                        rules: rulesCtrl.text.trim(),
                                        avatarUrl: avatarUrl,
                                        bannerUrl: bannerUrl,
                                        isPrivate: isPrivate,
                                      );
                                    } catch (e) {
                                      if (mounted) {
                                        final cleanMsg = e
                                            .toString()
                                            .replaceAll('Exception:', '')
                                            .trim();
                                        messenger.showSnackBar(
                                          SnackBar(
                                            content: Text(cleanMsg.isNotEmpty
                                                ? cleanMsg
                                                : 'Error al crear la comunidad'),
                                            backgroundColor: Colors.redAccent,
                                          ),
                                        );
                                      }
                                    }
                                    setModalState(() => isSubmitting = false);
                                    if (!mounted) return;
                                    if (created != null) {
                                      final newComm = created;
                                      if (ctx.mounted) Navigator.pop(ctx);
                                      _loadCommunities();
                                      nav
                                          .push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  CommunityDetailScreen(
                                                      community: newComm),
                                            ),
                                          )
                                          .then((_) => _loadCommunities());
                                      messenger.showSnackBar(
                                        SnackBar(
                                            content: Text(
                                                '¡Comunidad "${created.name}" creada con éxito!')),
                                      );
                                    } else {
                                      messenger.showSnackBar(
                                        const SnackBar(
                                            content: Text(
                                                'No se pudo crear la comunidad')),
                                      );
                                    }
                                  },
                            child: isSubmitting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        color: Colors.white, strokeWidth: 2),
                                  )
                                : const Text('Fundar Comunidad',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final compact = MediaQuery.sizeOf(context).width < 380;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        title: Text(
          'Comunidades',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            color: colors.text,
            fontSize: 20,
            letterSpacing: -0.3,
          ),
        ),
        backgroundColor: colors.bg,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded),
            color: colors.text,
            tooltip: 'Buscar en Kirux',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const SearchScreen(initialTab: 2)),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            color: colors.text,
            tooltip: 'Actualizar comunidades',
            onPressed: _loadCommunities,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Tooltip(
              message: 'Crear comunidad',
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.primary,
                  foregroundColor: colors.onPrimary,
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: compact
                    ? const SizedBox.shrink()
                    : const Text('Crear',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 13)),
                onPressed: _openCreateCommunityDialog,
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadCommunities,
        color: colors.primary,
        child: Column(
          children: [
            // Buscador moderno
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: TextField(
                controller: _searchCtrl,
                onChanged: _onSearchChanged,
                decoration: InputDecoration(
                  hintText: 'Buscar por nombre, tema o c/slug...',
                  prefixIcon: Icon(Icons.search_rounded,
                      color: colors.subtext, size: 20),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            _loadCommunities();
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: colors.cardElevated,
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(color: colors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide:
                        BorderSide(color: colors.border.withValues(alpha: 0.6)),
                  ),
                ),
              ),
            ),

            // Filtros horizontales
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Row(
                children: _filterPills.map((pill) {
                  final isSel = _activeFilter == pill['id'];
                  final label = pill['label'] as String;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Semantics(
                      button: true,
                      selected: isSel,
                      label: 'Filtrar comunidades: $label',
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(22),
                          onTap: () {
                            if (_activeFilter == pill['id']) return;
                            setState(
                                () => _activeFilter = pill['id'] as String);
                            _loadCommunities();
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            constraints: const BoxConstraints(minHeight: 44),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 9),
                            decoration: BoxDecoration(
                              color: isSel
                                  ? colors.primary
                                  : colors.cardElevated.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: isSel
                                    ? colors.primary
                                    : colors.border.withValues(alpha: 0.75),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  pill['icon'] as IconData,
                                  size: 15,
                                  color: isSel ? colors.onPrimary : colors.text,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: isSel
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color:
                                        isSel ? colors.onPrimary : colors.text,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),

            // Contenido principal
            if (_isRefreshing)
              LinearProgressIndicator(
                minHeight: 2,
                color: colors.primary,
                backgroundColor: Colors.transparent,
              ),
            Expanded(
              child: _isLoading && _communities.isEmpty
                  ? _buildCommunityListSkeleton(colors)
                  : _communities.isEmpty
                      ? _buildEmptyState(colors)
                      : ListView.builder(
                          controller: _communityScrollCtrl,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                          itemCount:
                              _communities.length + (_isLoadingMore ? 1 : 0),
                          itemBuilder: (ctx, i) {
                            if (i >= _communities.length) {
                              return const Padding(
                                padding: EdgeInsets.symmetric(vertical: 18),
                                child: Center(
                                  child: SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                ),
                              );
                            }
                            return _buildCommunityCard(_communities[i], colors);
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommunityListSkeleton(AppColors colors) {
    Widget block(double width, double height, {double radius = 10}) =>
        Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: colors.border.withValues(alpha: 0.34),
            borderRadius: BorderRadius.circular(radius),
          ),
        );

    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: 3,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (_, __) => Container(
        decoration: BoxDecoration(
          color: colors.cardElevated,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: colors.border.withValues(alpha: 0.7)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            block(double.infinity, 112, radius: 0),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      block(48, 48, radius: 15),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            block(150, 15),
                            const SizedBox(height: 8),
                            block(100, 12),
                          ],
                        ),
                      ),
                      block(86, 44, radius: 14),
                    ],
                  ),
                  const SizedBox(height: 14),
                  block(double.infinity, 12),
                  const SizedBox(height: 8),
                  block(210, 12),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [block(104, 12), block(112, 12)],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(AppColors colors) {
    String title = 'No se encontraron comunidades';
    String message =
        'Explora otras categorías o sé el primero en fundar una comunidad.';

    if (_activeFilter == 'mine') {
      title = 'Aún no te has unido a ninguna';
      message =
          'Explora los espacios disponibles y sé parte de tus comunidades favoritas.';
    } else if (_activeFilter == 'created') {
      title = 'No has creado comunidades';
      message =
          '¡Funda un nuevo espacio y reúne a personas con tus mismos intereses!';
    } else if (_searchCtrl.text.isNotEmpty) {
      title = 'Sin resultados para "${_searchCtrl.text}"';
      message = 'Prueba con otra palabra clave o revisa la ortografía.';
    }

    return ListView(
      padding: const EdgeInsets.all(40),
      children: [
        const SizedBox(height: 40),
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.groups_outlined, size: 38, color: colors.primary),
          ),
        ),
        const SizedBox(height: 18),
        Center(
          child: Text(
            title,
            style: TextStyle(
                color: colors.text, fontSize: 17, fontWeight: FontWeight.w900),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            message,
            style: TextStyle(color: colors.subtext, fontSize: 13, height: 1.4),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 22),
        Center(
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.onPrimary,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
            ),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Crear Comunidad',
                style: TextStyle(fontWeight: FontWeight.w800)),
            onPressed: _openCreateCommunityDialog,
          ),
        ),
      ],
    );
  }

  Widget _buildCommunityCard(CommunityModel comm, AppColors colors) {
    final catStyle = CommunityCategoryStyle.of(comm.category);
    final myUid = _currentUid;
    final isOwner = comm.isOwner ||
        (myUid != null && myUid.isNotEmpty && myUid == comm.creatorId);

    final bannerUrl =
        (comm.bannerUrl != null && comm.bannerUrl!.trim().isNotEmpty)
            ? UrlHelper.fixMediaUrl(comm.bannerUrl)
            : '';
    final avatarUrl =
        (comm.avatarUrl != null && comm.avatarUrl!.trim().isNotEmpty)
            ? UrlHelper.fixMediaUrl(comm.avatarUrl)
            : '';
    final bannerHeight =
        (MediaQuery.sizeOf(context).width * 0.29).clamp(96.0, 132.0).toDouble();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: colors.cardElevated,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.border.withValues(alpha: 0.7)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CommunityDetailScreen(community: comm),
              ),
            ).then((_) => _loadCommunities());
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Banner superior con badges
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(22)),
                child: SizedBox(
                  height: bannerHeight,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (bannerUrl.isNotEmpty)
                        Image.network(
                          bannerUrl,
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, progress) =>
                              progress == null
                                  ? child
                                  : Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: catStyle.gradient,
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                    ),
                          errorBuilder: (_, __, ___) => Container(
                            decoration: BoxDecoration(
                              gradient:
                                  LinearGradient(colors: catStyle.gradient),
                            ),
                          ),
                        )
                      else
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: catStyle.gradient,
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                        ),

                      // Overlay suave para contraste
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.black.withValues(alpha: 0.45),
                              Colors.transparent,
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),

                      // Badges sobre el banner
                      Positioned(
                        top: 10,
                        left: 12,
                        child: Row(
                          children: [
                            // Categoría — solo icono
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                    color:
                                        Colors.white.withValues(alpha: 0.15)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(catStyle.icon,
                                      size: 13, color: Colors.white),
                                  const SizedBox(width: 5),
                                  Text(
                                    catStyle.label,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            if (isOwner) ...[
                              const SizedBox(width: 5),
                              Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B)
                                      .withValues(alpha: 0.85),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                    Icons.workspace_premium_rounded,
                                    size: 13,
                                    color: Colors.white),
                              ),
                            ],
                            if (comm.isPrivate) ...[
                              const SizedBox(width: 5),
                              Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.lock_rounded,
                                    size: 13, color: Color(0xFFFBBF24)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Cuerpo de la tarjeta
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Fila Avatar + Botón Acción
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Avatar
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(15),
                            gradient: LinearGradient(colors: catStyle.gradient),
                            boxShadow: [
                              BoxShadow(
                                color: catStyle.gradient.first
                                    .withValues(alpha: 0.35),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(15),
                            child: avatarUrl.isNotEmpty
                                ? Image.network(
                                    avatarUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Center(
                                      child: Icon(catStyle.icon,
                                          size: 24, color: Colors.white),
                                    ),
                                  )
                                : Center(
                                    child: Icon(catStyle.icon,
                                        size: 24, color: Colors.white),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Título y slug
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                comm.name,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: colors.text,
                                  letterSpacing: -0.2,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Text(
                                    'c/${comm.slug}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: colors.primary,
                                    ),
                                  ),
                                  if (comm.creatorUsername != null) ...[
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'por @${comm.creatorUsername}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: colors.subtext,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),

                        // Botón de Unirse o Gestionar
                        SizedBox(
                          height: 44,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: comm.isMember && !isOwner
                                  ? colors.cardElevated
                                  : colors.primary,
                              foregroundColor: comm.isMember && !isOwner
                                  ? colors.text
                                  : colors.onPrimary,
                              elevation: 0,
                              side: BorderSide(
                                color: comm.isMember && !isOwner
                                    ? colors.border
                                    : colors.primary,
                              ),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: _joiningCommunityId == comm.id
                                ? null
                                : () => _toggleJoin(comm),
                            child: _joiningCommunityId == comm.id
                                ? SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: isOwner || !comm.isMember
                                          ? colors.onPrimary
                                          : colors.primary,
                                    ),
                                  )
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        isOwner
                                            ? Icons.settings_rounded
                                            : comm.isMember
                                                ? Icons.check_rounded
                                                : Icons.add_rounded,
                                        size: 14,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        isOwner
                                            ? 'Gestionar'
                                            : comm.isMember
                                                ? 'Miembro'
                                                : 'Unirme',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ],
                    ),

                    // Descripción
                    if (comm.description.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        comm.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: colors.subtext,
                          height: 1.4,
                        ),
                      ),
                    ],

                    const SizedBox(height: 12),

                    // Fila inferior estadísticas
                    Row(
                      children: [
                        Expanded(
                          child: _communityStat(
                            Icons.people_alt_rounded,
                            comm.membersCount,
                            comm.membersCount == 1 ? 'miembro' : 'miembros',
                            colors,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _communityStat(
                            Icons.chat_bubble_outline_rounded,
                            comm.postsCount,
                            comm.postsCount == 1
                                ? 'publicación'
                                : 'publicaciones',
                            colors,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _communityStat(
      IconData icon, int count, String label, AppColors colors) {
    return Container(
      constraints: const BoxConstraints(minHeight: 38),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colors.bg.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: colors.subtext),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '$count $label',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: colors.subtext,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

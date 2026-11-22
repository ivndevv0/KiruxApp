import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'package:image_picker/image_picker.dart';
import '../../models/community/community_model.dart';
import '../../models/post/post_model.dart';
import '../../models/user/user_model.dart';
import '../../services/api/api_service.dart';
import '../../services/auth/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';
import '../../widgets/post/post_card.dart';
import '../../widgets/community/community_post_bottom_sheet.dart';
import '../../widgets/common/user_avatar.dart';
import '../../widgets/common/sponsor_role_mark.dart';
import '../../widgets/community/community_visuals.dart';
import '../../widgets/dialogs/profile_media_cropper_dialog.dart';
import '../profile/profile_screen.dart';

class CommunityDetailScreen extends StatefulWidget {
  final CommunityModel community;
  const CommunityDetailScreen({super.key, required this.community});

  @override
  State<CommunityDetailScreen> createState() => _CommunityDetailScreenState();
}

class _CommunityDetailScreenState extends State<CommunityDetailScreen>
    with SingleTickerProviderStateMixin {
  static const int _communityPostsPageSize = 20;

  late CommunityModel _comm;
  late TabController _tabController;
  late List<String> _tabIds;
  final TextEditingController _memberSearchCtrl = TextEditingController();

  List<PostModel> _posts = [];
  List<PostModel> _newsPosts = [];
  final Set<String> _likingPostIds = <String>{};
  List<CommunityMemberModel> _members = [];
  List<CommunityMemberModel> _filteredMembers = [];
  UserModel? _currentUser;

  bool _isLoading = true;
  bool _isLoadingMorePosts = false;
  bool _hasMorePosts = true;
  bool _isLoadingMembers = false;
  bool _isToggling = false;
  int _communityLoadGeneration = 0;
  String? _loadError;
  String? _membersLoadError;

  @override
  void initState() {
    super.initState();
    _comm = widget.community;
    _tabIds = _communityTabIds;
    _tabController = TabController(length: _tabIds.length, vsync: this);
    _memberSearchCtrl.addListener(_onSearchMembersChanged);
    _loadUserAndData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _memberSearchCtrl.removeListener(_onSearchMembersChanged);
    _memberSearchCtrl.dispose();
    super.dispose();
  }

  List<String> get _communityTabIds => [
        'posts',
        if (_comm.newsEnabled) 'news',
        if (_comm.chatEnabled) 'chat',
        'members',
        'rules',
      ];

  void _syncCommunityTabs() {
    final nextIds = _communityTabIds;
    if (nextIds.length == _tabIds.length &&
        List.generate(nextIds.length, (index) => index)
            .every((index) => nextIds[index] == _tabIds[index])) {
      return;
    }

    final oldIndex = _tabController.index.clamp(0, _tabIds.length - 1).toInt();
    final selectedId = _tabIds[oldIndex];
    final selectedIndex = nextIds.indexOf(selectedId);
    final nextIndex = selectedIndex >= 0
        ? selectedIndex
        : oldIndex.clamp(0, nextIds.length - 1).toInt();
    final previousController = _tabController;
    _tabIds = nextIds;
    _tabController = TabController(
      length: nextIds.length,
      vsync: this,
      initialIndex: nextIndex,
    );
    previousController.dispose();
  }

  void _onSearchMembersChanged() {
    final query = _memberSearchCtrl.text.trim().toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredMembers = List.from(_members);
      } else {
        _filteredMembers = _members.where((m) {
          final usernameMatch = m.username.toLowerCase().contains(query);
          final nameMatch = (m.fullName ?? '').toLowerCase().contains(query);
          return usernameMatch || nameMatch;
        }).toList();
      }
    });
  }

  Future<void> _loadUserAndData() async {
    final auth = AuthService.instance;
    if (auth?.currentUserId != null) _currentUserId = auth!.currentUserId;
    if (auth?.user != null) _currentUser = UserModel.fromJson(auth!.user!);

    String? uid = _currentUid;
    try {
      uid ??= await AuthService.getCurrentUserId();
    } catch (_) {}

    _currentUserId = uid;
    if (!mounted) return;
    await Future.wait([
      _loadData(),
      _loadMembers(),
      if (uid != null && uid.isNotEmpty) _loadCurrentUser(uid),
    ]);
  }

  Future<void> _loadCurrentUser(String uid) async {
    try {
      final user = await ApiService.getProfile(uid);
      if (mounted) setState(() => _currentUser = user);
    } catch (_) {}
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    final generation = ++_communityLoadGeneration;
    final communityId = _comm.id;
    if (_posts.isEmpty) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }
    try {
      final communityFuture = ApiService.getCommunity(_comm.id);
      final postsFuture = ApiService.getCommunityPosts(
        _comm.id,
        limit: _communityPostsPageSize,
        offset: 0,
      );
      final results = await Future.wait<dynamic>([
        communityFuture,
        postsFuture,
      ]);
      final fresh = results[0] as CommunityModel?;
      final posts = results[1] as List<PostModel>;
      final effectiveCommunity = fresh ?? _comm;
      var news = <PostModel>[];
      if (effectiveCommunity.newsEnabled) {
        try {
          news = await ApiService.getCommunityPosts(
            communityId,
            limit: 50,
            newsOnly: true,
          );
        } catch (error) {
          debugPrint('Community news could not be loaded: $error');
        }
      }
      if (!mounted ||
          generation != _communityLoadGeneration ||
          _comm.id != communityId) {
        return;
      }
      if (mounted) {
        setState(() {
          if (fresh != null) {
            _comm = fresh;
            _syncCommunityTabs();
          }
          _posts = posts;
          _newsPosts = news;
          _hasMorePosts = posts.length >= _communityPostsPageSize;
          _isLoadingMorePosts = false;
          _isLoading = false;
          _loadError = null;
        });
      }
    } catch (_) {
      if (mounted && generation == _communityLoadGeneration) {
        setState(() {
          _isLoading = false;
          _loadError =
              'No se pudo cargar la comunidad. Comprueba tu conexión e inténtalo de nuevo.';
        });
      }
    }
  }

  Future<void> _loadMoreCommunityPosts() async {
    if (_isLoading || _isLoadingMorePosts || !_hasMorePosts) return;
    setState(() => _isLoadingMorePosts = true);
    try {
      final lastPost = _posts.last;
      final page = await ApiService.getCommunityPosts(
        _comm.id,
        limit: _communityPostsPageSize,
        before: lastPost.createdAt.toUtc().toIso8601String(),
        beforeId: lastPost.id,
      );
      if (!mounted) return;
      setState(() {
        final knownIds = _posts.map((post) => post.id).toSet();
        final added = page.where((post) => knownIds.add(post.id)).toList();
        _posts.addAll(added);
        _hasMorePosts =
            page.length >= _communityPostsPageSize && added.isNotEmpty;
        _isLoadingMorePosts = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingMorePosts = false);
    }
  }

  Future<void> _toggleCommunityPostLike(PostModel post) async {
    if (!_likingPostIds.add(post.id)) return;
    final postsIndex = _posts.indexWhere((item) => item.id == post.id);
    final newsIndex = _newsPosts.indexWhere((item) => item.id == post.id);
    if (postsIndex < 0 && newsIndex < 0) {
      _likingPostIds.remove(post.id);
      return;
    }

    final original =
        postsIndex >= 0 ? _posts[postsIndex] : _newsPosts[newsIndex];
    final liked = !original.userHasLiked;
    PostModel reconcileLike(PostModel current, bool serverLiked) {
      if (current.userHasLiked == serverLiked) return current;
      return current.copyWith(
        userHasLiked: serverLiked,
        likeCount: (current.likeCount + (serverLiked ? 1 : -1))
            .clamp(0, 0x7fffffff)
            .toInt(),
      );
    }

    final updated = original.copyWith(
      userHasLiked: liked,
      likeCount:
          (original.likeCount + (liked ? 1 : -1)).clamp(0, 0x7fffffff).toInt(),
    );
    setState(() {
      if (postsIndex >= 0) _posts[postsIndex] = updated;
      if (newsIndex >= 0) _newsPosts[newsIndex] = updated;
    });

    try {
      final serverLiked = await ApiService.toggleLike(post.id);
      if (!mounted) return;
      setState(() {
        final currentPostsIndex =
            _posts.indexWhere((item) => item.id == post.id);
        final currentNewsIndex =
            _newsPosts.indexWhere((item) => item.id == post.id);
        if (currentPostsIndex >= 0) {
          _posts[currentPostsIndex] =
              reconcileLike(_posts[currentPostsIndex], serverLiked);
        }
        if (currentNewsIndex >= 0) {
          _newsPosts[currentNewsIndex] =
              reconcileLike(_newsPosts[currentNewsIndex], serverLiked);
        }
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          final currentPostsIndex =
              _posts.indexWhere((item) => item.id == post.id);
          final currentNewsIndex =
              _newsPosts.indexWhere((item) => item.id == post.id);
          if (currentPostsIndex >= 0) _posts[currentPostsIndex] = original;
          if (currentNewsIndex >= 0) _newsPosts[currentNewsIndex] = original;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.toString().replaceFirst(RegExp(r'^Exception:\s*'), ''),
            ),
            behavior: SnackBarBehavior.floating,
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    } finally {
      _likingPostIds.remove(post.id);
    }
  }

  Future<void> _loadMembers() async {
    if (!mounted) return;
    setState(() {
      _isLoadingMembers = true;
      _membersLoadError = null;
    });
    try {
      final res = await ApiService.getCommunityMembers(_comm.id);
      if (mounted) {
        final rawList = (res['members'] as List?)
                ?.whereType<CommunityMemberModel>()
                .toList() ??
            [];
        final list = List<CommunityMemberModel>.from(rawList);
        final creatorId = _comm.creatorId;
        if (creatorId != null &&
            creatorId.isNotEmpty &&
            !list.any((m) => m.id == creatorId)) {
          list.insert(
              0,
              CommunityMemberModel(
                id: creatorId,
                username: _comm.creatorUsername ?? 'creador',
                fullName: _comm.creatorFullName,
                avatarUrl: _comm.creatorAvatar,
                role: 'owner',
              ));
        }
        final currentUid = _currentUid;
        if (_isMember &&
            currentUid != null &&
            currentUid.isNotEmpty &&
            !list.any((m) => m.id == currentUid)) {
          list.add(CommunityMemberModel(
            id: currentUid,
            username: _currentUser?.username ?? 'yo',
            fullName: _currentUser?.fullName,
            avatarUrl: _currentUser?.avatarUrl,
            role: _comm.userRole ?? 'member',
            isVerified: _currentUser?.isVerified ?? false,
          ));
        }
        setState(() {
          _members = list;
          _filteredMembers = list;
          _isLoadingMembers = false;
          _membersLoadError = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingMembers = false;
          _membersLoadError = 'No se pudieron cargar los miembros.';
        });
      }
    }
  }

  String? _currentUserId;
  String? get _currentUid =>
      _currentUserId ?? _currentUser?.id ?? AuthService.instance?.currentUserId;
  bool get _isOwner =>
      (_currentUid != null &&
          _currentUid!.isNotEmpty &&
          _currentUid == _comm.creatorId) ||
      _comm.userRole == 'owner';
  bool get _isMember => _comm.isMember || _isOwner;
  bool get _canManage =>
      _isOwner ||
      (_isMember &&
          (_comm.userRole == 'admin' || _comm.normalizedRole == 'admin'));
  bool get _canModerateMembers =>
      _isOwner ||
      (_isMember &&
          const {'admin', 'moderator', 'mod'}.contains(_comm.normalizedRole));

  bool _canModerateTarget(CommunityMemberModel member) {
    int rank(String role) {
      switch (role.toLowerCase().trim()) {
        case 'owner':
          return 4;
        case 'admin':
          return 3;
        case 'moderator':
        case 'mod':
          return 2;
        case 'member':
          return 1;
        default:
          return 0;
      }
    }

    final actorRole = _isOwner ? 'owner' : _comm.normalizedRole;
    final targetRole = member.isOwner || member.id == _comm.creatorId
        ? 'owner'
        : member.normalizedRole;
    return rank(actorRole) >= 2 && rank(actorRole) > rank(targetRole);
  }

  Future<void> _toggleJoin() async {
    if (_isToggling) return;
    final token = await AuthService.getToken();
    if (!mounted) return;
    if (token == null || token.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Inicia sesión para unirte a comunidades')),
      );
      return;
    }

    // Si es el dueño, abre el panel de gestión
    if (_isOwner) {
      _openManageCommunitySheet();
      return;
    }

    // Si ya es miembro, pedir confirmación antes de salir
    if (_comm.isMember) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.of(ctx).cardElevated,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('¿Dejar comunidad?',
              style: TextStyle(fontWeight: FontWeight.w800)),
          content:
              Text('¿Estás seguro de que deseas salir de "${_comm.name}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.of(ctx).error,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salir'),
            ),
          ],
        ),
      );
      if (!mounted || confirm != true) return;
    }

    setState(() => _isToggling = true);
    final res = await ApiService.joinCommunity(_comm.id);
    if (!mounted) return;
    setState(() => _isToggling = false);

    if (res['success'] == true) {
      final isJoined = res['is_member'] == true;
      final newCount = (res['members_count'] as int?) ??
          (isJoined
              ? _comm.membersCount + 1
              : (_comm.membersCount > 0 ? _comm.membersCount - 1 : 0));
      setState(() {
        _comm = _comm.copyWith(
          isMember: isJoined,
          membersCount: newCount,
          userRole: isJoined ? (res['role']?.toString() ?? 'member') : null,
        );
      });
      _loadMembers();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message']?.toString() ??
              (isJoined
                  ? '¡Te has unido a ${_comm.name}!'
                  : 'Has salido de ${_comm.name}')),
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

  void _shareCommunity() {
    final link = 'https://kirux.eu/c/${_comm.slug}';
    Clipboard.setData(ClipboardData(text: link));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded,
                color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Expanded(
                child: Text(
                    '¡Enlace de c/${_comm.slug} copiado al portapapeles!')),
          ],
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _openCreatePost() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CommunityPostBottomSheet(
        community: _comm,
        currentUser: _currentUser,
        onPosted: () {
          _loadData();
        },
      ),
    );
  }

  void _openManageCommunitySheet() {
    final colors = AppColors.of(context);
    final nameCtrl = TextEditingController(text: _comm.name);
    final descCtrl = TextEditingController(text: _comm.description);
    final rulesCtrl = TextEditingController(text: _comm.rules ?? '');
    String selectedCategory = _comm.category;
    bool isPrivate = _comm.isPrivate;
    bool chatEnabled = _comm.chatEnabled;
    bool newsEnabled = _comm.newsEnabled;
    String? currentAvatar = _comm.avatarUrl;
    String? currentBanner = _comm.bannerUrl;
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Container(
              height: MediaQuery.of(modalCtx).size.height * 0.88,
              decoration: BoxDecoration(
                color: colors.bg,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                children: [
                  // Handle
                  Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  // Header
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Ajustes de la Comunidad',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: colors.text,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(modalCtx),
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
                          decoration: InputDecoration(
                            labelText: 'Nombre de la comunidad *',
                            filled: true,
                            fillColor: colors.cardElevated,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Categoría
                        DropdownButtonFormField<String>(
                          initialValue: CommunityCategoryStyle.all
                                  .any((c) => c.id == selectedCategory)
                              ? selectedCategory
                              : 'general',
                          decoration: InputDecoration(
                            labelText: 'Categoría',
                            filled: true,
                            fillColor: colors.cardElevated,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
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
                          onChanged: (val) {
                            if (val != null) {
                              setModalState(() => selectedCategory = val);
                            }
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
                            labelText: 'Descripción',
                            hintText:
                                'Explica de qué trata este espacio temático...',
                            filled: true,
                            fillColor: colors.cardElevated,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Normas
                        TextField(
                          controller: rulesCtrl,
                          minLines: 3,
                          maxLines: 8,
                          keyboardType: TextInputType.multiline,
                          decoration: InputDecoration(
                            labelText: 'Normas de convivencia',
                            hintText:
                                '1. Respeto mutuo\n2. Sin spam ni acoso\n3. Contenido temático',
                            filled: true,
                            fillColor: colors.cardElevated,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Banner & Avatar upload buttons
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
                                icon: const Icon(Icons.image_rounded, size: 18),
                                label: const Text('Subir Banner',
                                    style: TextStyle(fontSize: 12.5)),
                                onPressed: () async {
                                  final picker = ImagePicker();
                                  final img = await picker.pickImage(
                                      source: ImageSource.gallery,
                                      imageQuality: 90,
                                      maxWidth: 1400);
                                  if (img != null) {
                                    final bytes = await img.readAsBytes();
                                    if (!modalCtx.mounted) return;
                                    final cropped =
                                        await ProfileMediaCropperDialog.show(
                                      modalCtx,
                                      imageBytes: bytes,
                                      isAvatar: false,
                                    );
                                    if (cropped != null) {
                                      final croppedFile = XFile.fromData(
                                          cropped,
                                          name: 'comm_banner.png',
                                          mimeType: 'image/png');
                                      try {
                                        final uploaded = await ApiService
                                            .uploadCommunityMedia(
                                          croppedFile,
                                          throwOnError: true,
                                        );
                                        if (uploaded != null) {
                                          setModalState(
                                              () => currentBanner = uploaded);
                                        } else if (modalCtx.mounted) {
                                          ScaffoldMessenger.of(modalCtx)
                                              .showSnackBar(const SnackBar(
                                            content: Text(
                                                'No se pudo subir el banner. Inténtalo de nuevo.'),
                                          ));
                                        }
                                      } catch (error) {
                                        if (modalCtx.mounted) {
                                          ScaffoldMessenger.of(modalCtx)
                                              .showSnackBar(SnackBar(
                                            content: Text(
                                                'No se pudo subir el banner: $error'),
                                          ));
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
                                icon: const Icon(Icons.account_circle_rounded,
                                    size: 18),
                                label: const Text('Subir Icono',
                                    style: TextStyle(fontSize: 12.5)),
                                onPressed: () async {
                                  final picker = ImagePicker();
                                  final img = await picker.pickImage(
                                      source: ImageSource.gallery,
                                      imageQuality: 90,
                                      maxWidth: 800);
                                  if (img != null) {
                                    final bytes = await img.readAsBytes();
                                    if (!modalCtx.mounted) return;
                                    final cropped =
                                        await ProfileMediaCropperDialog.show(
                                      modalCtx,
                                      imageBytes: bytes,
                                      isAvatar: true,
                                    );
                                    if (cropped != null) {
                                      try {
                                        final uploaded = await ApiService
                                            .uploadCommunityMedia(
                                          cropped,
                                          throwOnError: true,
                                        );
                                        if (uploaded != null) {
                                          setModalState(
                                              () => currentAvatar = uploaded);
                                        } else if (modalCtx.mounted) {
                                          ScaffoldMessenger.of(modalCtx)
                                              .showSnackBar(const SnackBar(
                                            content: Text(
                                                'No se pudo subir el icono. Inténtalo de nuevo.'),
                                          ));
                                        }
                                      } catch (error) {
                                        if (modalCtx.mounted) {
                                          ScaffoldMessenger.of(modalCtx)
                                              .showSnackBar(SnackBar(
                                            content: Text(
                                                'No se pudo subir el icono: $error'),
                                          ));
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
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            'Requiere aprobación o invitación para ver publicaciones',
                            style:
                                TextStyle(color: colors.subtext, fontSize: 12),
                          ),
                          value: isPrivate,
                          activeThumbColor: colors.primary,
                          onChanged: (val) =>
                              setModalState(() => isPrivate = val),
                        ),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          secondary: const Icon(Icons.campaign_outlined),
                          title: const Text('Apartado de noticias',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            'Añade una pestaña para anuncios de la comunidad.',
                            style:
                                TextStyle(color: colors.subtext, fontSize: 12),
                          ),
                          value: newsEnabled,
                          activeThumbColor: colors.primary,
                          onChanged: (value) =>
                              setModalState(() => newsEnabled = value),
                        ),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          secondary: const Icon(Icons.forum_outlined),
                          title: const Text('Chat de la comunidad',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            'Añade un chat visible solo para miembros.',
                            style:
                                TextStyle(color: colors.subtext, fontSize: 12),
                          ),
                          value: chatEnabled,
                          activeThumbColor: colors.primary,
                          onChanged: (value) =>
                              setModalState(() => chatEnabled = value),
                        ),
                        const SizedBox(height: 24),

                        // Botón Guardar
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colors.primary,
                              foregroundColor: colors.onPrimary,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              elevation: 0,
                            ),
                            onPressed: isSaving
                                ? null
                                : () async {
                                    final newName = nameCtrl.text.trim();
                                    if (newName.isEmpty) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                            content: Text(
                                                'El nombre no puede estar vacío')),
                                      );
                                      return;
                                    }
                                    final messenger =
                                        ScaffoldMessenger.of(context);
                                    setModalState(() => isSaving = true);
                                    final updated =
                                        await ApiService.updateCommunity(
                                      idOrSlug: _comm.id,
                                      name: newName,
                                      description: descCtrl.text.trim(),
                                      category: selectedCategory,
                                      rules: rulesCtrl.text.trim(),
                                      isPrivate: isPrivate,
                                      avatarUrl: currentAvatar,
                                      bannerUrl: currentBanner,
                                      chatEnabled: chatEnabled,
                                      newsEnabled: newsEnabled,
                                    );
                                    setModalState(() => isSaving = false);
                                    if (!mounted) return;
                                    if (updated != null) {
                                      // Ignore any older initial/refresh request so
                                      // it cannot restore stale feature flags.
                                      _communityLoadGeneration++;
                                      setState(() {
                                        _comm = updated;
                                        _syncCommunityTabs();
                                      });
                                      if (modalCtx.mounted) {
                                        Navigator.pop(modalCtx);
                                      }
                                      messenger.showSnackBar(
                                        const SnackBar(
                                            content: Text(
                                                '¡Comunidad actualizada con éxito!')),
                                      );
                                      unawaited(_loadData());
                                    } else {
                                      messenger.showSnackBar(
                                        const SnackBar(
                                            content: Text(
                                                'Error al guardar cambios de la comunidad')),
                                      );
                                    }
                                  },
                            child: isSaving
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        color: Colors.white, strokeWidth: 2),
                                  )
                                : const Text('Guardar Cambios',
                                    style:
                                        TextStyle(fontWeight: FontWeight.w800)),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Eliminar comunidad (Owner)
                        if (_isOwner) ...[
                          Center(
                            child: TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: colors.error,
                              ),
                              icon: const Icon(Icons.delete_forever_rounded,
                                  size: 18),
                              label: const Text(
                                  'Eliminar comunidad permanentemente',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w800)),
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                final nav = Navigator.of(context);
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (dCtx) => AlertDialog(
                                    backgroundColor: colors.cardElevated,
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(16)),
                                    title: const Text('¿Eliminar Comunidad?',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            color: Colors.red)),
                                    content: Text(
                                        'Esta acción es irreversible y eliminará definitivamente "${_comm.name}".'),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(dCtx, false),
                                        child: const Text('Cancelar'),
                                      ),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: colors.error,
                                          foregroundColor: Colors.white,
                                        ),
                                        onPressed: () =>
                                            Navigator.pop(dCtx, true),
                                        child: const Text('Eliminar'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirm == true && mounted) {
                                  if (modalCtx.mounted) Navigator.pop(modalCtx);
                                  final ok = await ApiService.deleteCommunity(
                                      _comm.id);
                                  if (!mounted) return;
                                  if (ok) {
                                    messenger.showSnackBar(
                                      const SnackBar(
                                          content: Text(
                                              'Comunidad eliminada permanentemente')),
                                    );
                                    nav.pop(true);
                                  } else {
                                    messenger.showSnackBar(
                                      const SnackBar(
                                          content: Text(
                                              'No se pudo eliminar la comunidad')),
                                    );
                                  }
                                }
                              },
                            ),
                          ),
                        ],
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

  void _showMemberActionSheet(CommunityMemberModel member) {
    if (!_canModerateMembers || !_canModerateTarget(member)) return;
    final colors = AppColors.of(context);
    final isTargetOwner = member.isOwner || member.id == _comm.creatorId;

    if (isTargetOwner) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'No se pueden modificar los permisos del dueño principal.')),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colors.cardElevated,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Gestionar a @${member.username}',
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: colors.text),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(Icons.volume_off_rounded, color: colors.warning),
                title: const Text('Silenciar temporalmente',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text(
                    'No podrá publicar, comentar ni escribir en el chat'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showCommunitySanctionDialog(member, 'mute');
                },
              ),
              ListTile(
                leading: Icon(Icons.gavel_rounded, color: colors.error),
                title: const Text('Banear de la comunidad',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text(
                    'Se quitará de la comunidad y no podrá volver a entrar'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showCommunitySanctionDialog(member, 'ban');
                },
              ),
              const Divider(),
              if (_canManage)
                ListTile(
                  leading: const Icon(Icons.shield_rounded,
                      color: Color(0xFF8B5CF6)),
                  title: const Text('Nombrar Administrador',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Control de ajustes y moderación'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final ok = await ApiService.updateCommunityMemberRole(
                        _comm.id, member.id, 'admin');
                    if (ok && mounted) {
                      _loadMembers();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text(
                                '@${member.username} es ahora Administrador')),
                      );
                    }
                  },
                ),
              if (_canManage)
                ListTile(
                  leading:
                      const Icon(Icons.gavel_rounded, color: Color(0xFF06B6D4)),
                  title: const Text('Nombrar Moderador',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Moderación de contenido'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final ok = await ApiService.updateCommunityMemberRole(
                        _comm.id, member.id, 'moderator');
                    if (ok && mounted) {
                      _loadMembers();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content:
                                Text('@${member.username} es ahora Moderador')),
                      );
                    }
                  },
                ),
              if (_canManage)
                ListTile(
                  leading: const Icon(Icons.person_rounded, color: Colors.grey),
                  title: const Text('Degradar a Miembro normal',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final ok = await ApiService.updateCommunityMemberRole(
                        _comm.id, member.id, 'member');
                    if (ok && mounted) {
                      _loadMembers();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text(
                                '@${member.username} es ahora Miembro regular')),
                      );
                    }
                  },
                ),
              const Divider(),
              ListTile(
                leading: Icon(Icons.person_remove_rounded, color: colors.error),
                title: Text('Expulsar de la comunidad',
                    style: TextStyle(
                        fontWeight: FontWeight.w800, color: colors.error)),
                onTap: () async {
                  Navigator.pop(ctx);
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (dCtx) => AlertDialog(
                      backgroundColor: colors.cardElevated,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      title: const Text('¿Expulsar miembro?',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                      content: Text(
                          '¿Deseas expulsar a @${member.username} de la comunidad?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dCtx, false),
                          child: const Text('Cancelar'),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: colors.error),
                          onPressed: () => Navigator.pop(dCtx, true),
                          child: const Text('Expulsar',
                              style: TextStyle(color: Colors.white)),
                        ),
                      ],
                    ),
                  );
                  if (confirm == true && mounted) {
                    final ok = await ApiService.kickCommunityMember(
                        _comm.id, member.id);
                    if (ok && mounted) {
                      _loadMembers();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content:
                                Text('@${member.username} ha sido expulsado.')),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _showCommunitySanctionDialog(CommunityMemberModel member, String type) {
    final colors = AppColors.of(context);
    final durationCtrl = TextEditingController(text: '7d');
    final reasonCtrl = TextEditingController();
    var permanent = false;
    final isBan = type == 'ban';

    showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: colors.cardElevated,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
              isBan
                  ? 'Banear a @${member.username}'
                  : 'Silenciar a @${member.username}',
              style: const TextStyle(fontWeight: FontWeight.w800)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isBan
                    ? 'El baneo le quitará el acceso a esta comunidad.'
                    : 'Mientras dure, no podrá publicar, comentar ni enviar mensajes en el chat.'),
                if (isBan)
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: permanent,
                    title: const Text('Baneo permanente'),
                    onChanged: (value) =>
                        setDialogState(() => permanent = value),
                  ),
                if (!permanent) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: durationCtrl,
                    enabled: !permanent,
                    textCapitalization: TextCapitalization.none,
                    decoration: const InputDecoration(
                      labelText: 'Duración',
                      hintText: 'Ejemplo: 1d, 2m o 1a',
                      prefixIcon: Icon(Icons.schedule_rounded),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final duration in const ['1d', '7d', '30d', '2m'])
                        ActionChip(
                          label: Text(duration),
                          onPressed: () => setDialogState(
                              () => durationCtrl.text = duration),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLength: 500,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Motivo (opcional)',
                    prefixIcon: Icon(Icons.notes_rounded),
                  ),
                ),
                Text('d = días · m = meses · a = años',
                    style: TextStyle(color: colors.subtext, fontSize: 12)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: isBan ? colors.error : colors.warning),
              onPressed: () {
                if (!permanent &&
                    !RegExp(r'^[1-9][0-9]{0,3}[dma]$', caseSensitive: false)
                        .hasMatch(durationCtrl.text.trim())) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Usa un formato como 1d, 2m o 1a')),
                  );
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              icon:
                  Icon(isBan ? Icons.gavel_rounded : Icons.volume_off_rounded),
              label: Text(isBan ? 'Aplicar baneo' : 'Silenciar'),
            ),
          ],
        ),
      ),
    ).then((confirmed) async {
      final duration = durationCtrl.text.trim();
      durationCtrl.dispose();
      final reason = reasonCtrl.text.trim();
      reasonCtrl.dispose();
      if (confirmed != true || !mounted) return;
      try {
        await ApiService.applyCommunitySanction(
          idOrSlug: _comm.id,
          memberId: member.id,
          type: type,
          duration: duration,
          reason: reason,
          permanent: permanent,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(isBan
                ? '@${member.username} ha sido baneado de la comunidad.'
                : '@${member.username} ha sido silenciado.')));
        await _loadMembers();
        await _loadData();
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', ''))));
      }
    });
  }

  void _showActiveCommunitySanctions() {
    final colors = AppColors.of(context);
    final messenger = ScaffoldMessenger.of(context);
    var sanctionsFuture = ApiService.getCommunitySanctions(_comm.id);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Container(
          height: MediaQuery.sizeOf(sheetContext).height * 0.72,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
          decoration: BoxDecoration(
            color: colors.cardElevated,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            children: [
              Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(3))),
              const SizedBox(height: 14),
              Row(children: [
                const Icon(Icons.shield_moon_rounded),
                const SizedBox(width: 10),
                const Expanded(
                    child: Text('Sanciones activas',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w800))),
                IconButton(
                    onPressed: () => setSheetState(() => sanctionsFuture =
                        ApiService.getCommunitySanctions(_comm.id)),
                    icon: const Icon(Icons.refresh_rounded)),
              ]),
              const SizedBox(height: 8),
              Expanded(
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: sanctionsFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(
                          child: Text(snapshot.error
                              .toString()
                              .replaceFirst('Exception: ', '')));
                    }
                    final sanctions = snapshot.data ?? const [];
                    if (sanctions.isEmpty) {
                      return Center(
                          child: Text('No hay sanciones activas',
                              style: TextStyle(color: colors.subtext)));
                    }
                    return ListView.separated(
                      itemCount: sanctions.length,
                      separatorBuilder: (_, __) =>
                          Divider(color: colors.border),
                      itemBuilder: (context, index) {
                        final sanction = sanctions[index];
                        final type = sanction['type']?.toString() ?? 'mute';
                        final userId = sanction['user_id']?.toString() ?? '';
                        final expiry = sanction['expires_at'] == null
                            ? 'Permanente'
                            : 'Hasta ${sanction['expires_at']}';
                        return ListTile(
                          leading: Icon(
                              type == 'ban'
                                  ? Icons.gavel_rounded
                                  : Icons.volume_off_rounded,
                              color: type == 'ban'
                                  ? colors.error
                                  : colors.warning),
                          title: Text(
                              '@${sanction['username'] ?? 'usuario'} · ${type == 'ban' ? 'Baneo' : 'Silencio'}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                              '$expiry${(sanction['reason']?.toString().isNotEmpty ?? false) ? '\n${sanction['reason']}' : ''}',
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis),
                          trailing: IconButton(
                            tooltip: type == 'ban'
                                ? 'Retirar baneo'
                                : 'Retirar silencio',
                            icon: const Icon(Icons.undo_rounded),
                            onPressed: () async {
                              try {
                                await ApiService.revokeCommunitySanction(
                                  idOrSlug: _comm.id,
                                  memberId: userId,
                                  type: type,
                                );
                                if (!sheetContext.mounted) return;
                                setSheetState(() => sanctionsFuture =
                                    ApiService.getCommunitySanctions(_comm.id));
                                if (mounted) {
                                  messenger.showSnackBar(SnackBar(
                                      content: Text(
                                          'Se retiró el ${type == 'ban' ? 'baneo' : 'silencio'} de @${sanction['username']}')));
                                  _loadMembers();
                                  _loadData();
                                }
                              } catch (error) {
                                if (mounted) {
                                  messenger.showSnackBar(SnackBar(
                                      content: Text(error
                                          .toString()
                                          .replaceFirst('Exception: ', ''))));
                                }
                              }
                            },
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final catStyle = CommunityCategoryStyle.of(_comm.category);
    final communityTabs = _communityTabs(colors, catStyle);
    final expandedBannerHeight = (MediaQuery.sizeOf(context).width * 0.43)
        .clamp(150.0, 190.0)
        .toDouble();

    final bannerUrl =
        (_comm.bannerUrl != null && _comm.bannerUrl!.trim().isNotEmpty)
            ? UrlHelper.fixMediaUrl(_comm.bannerUrl)
            : '';
    final avatarUrl =
        (_comm.avatarUrl != null && _comm.avatarUrl!.trim().isNotEmpty)
            ? UrlHelper.fixMediaUrl(_comm.avatarUrl)
            : '';

    return Scaffold(
      backgroundColor: colors.bg,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            SliverAppBar(
              expandedHeight: expandedBannerHeight,
              pinned: true,
              backgroundColor: colors.bg,
              elevation: 0,
              leading: IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.arrow_back_rounded,
                      color: Colors.white, size: 20),
                ),
                onPressed: () => Navigator.pop(context),
              ),
              actions: [
                IconButton(
                  tooltip: 'Compartir comunidad',
                  icon: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.share_rounded,
                        color: Colors.white, size: 19),
                  ),
                  onPressed: _shareCommunity,
                ),
                if (_canManage)
                  IconButton(
                    tooltip: 'Ajustes de la comunidad',
                    icon: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.settings_rounded,
                          color: colors.primary, size: 19),
                    ),
                    onPressed: _openManageCommunitySheet,
                  ),
                const SizedBox(width: 4),
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Banner Image or Gradient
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
                            gradient: LinearGradient(
                              colors: catStyle.gradient,
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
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

                    // Dark gradient overlays
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.black.withValues(alpha: 0.6),
                            Colors.transparent,
                            colors.bg,
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.0, 0.5, 1.0],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Info Header Card
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Avatar & Join/Action Button
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // Avatar
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            gradient: LinearGradient(colors: catStyle.gradient),
                            border: Border.all(color: colors.bg, width: 3.5),
                            boxShadow: [
                              BoxShadow(
                                color: catStyle.gradient.first
                                    .withValues(alpha: 0.4),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(17),
                            child: avatarUrl.isNotEmpty
                                ? Image.network(
                                    avatarUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Center(
                                      child: Icon(catStyle.icon,
                                          size: 36, color: Colors.white),
                                    ),
                                  )
                                : Center(
                                    child: Icon(catStyle.icon,
                                        size: 36, color: Colors.white),
                                  ),
                          ),
                        ),
                        const Spacer(),

                        // Button row: Publish & Join
                        Row(
                          children: [
                            if (_isMember) ...[
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: colors.primary,
                                  foregroundColor: colors.onPrimary,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 10),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16)),
                                ),
                                icon: const Icon(Icons.edit_rounded, size: 15),
                                label: const Text('Publicar',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13)),
                                onPressed: _openCreatePost,
                              ),
                              const SizedBox(width: 8),
                            ],
                            if (!_isOwner)
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: _comm.isMember
                                      ? colors.cardElevated
                                      : colors.primary,
                                  foregroundColor: _comm.isMember
                                      ? colors.text
                                      : colors.onPrimary,
                                  side: BorderSide(
                                    color: _comm.isMember
                                        ? colors.border
                                        : colors.primary,
                                    width: 1.5,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 10),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16)),
                                ),
                                onPressed: _isToggling ? null : _toggleJoin,
                                child: _isToggling
                                    ? SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: _comm.isMember
                                              ? colors.text
                                              : colors.onPrimary,
                                        ),
                                      )
                                    : Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            _comm.isMember
                                                ? Icons.check_rounded
                                                : Icons.add_rounded,
                                            size: 15,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            _comm.isMember
                                                ? 'Miembro'
                                                : 'Unirme',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13),
                                          ),
                                        ],
                                      ),
                              )
                            else
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: colors.primary,
                                  foregroundColor: colors.onPrimary,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 10),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16)),
                                ),
                                icon: const Icon(Icons.settings_rounded,
                                    size: 15),
                                label: const Text('Gestionar',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13)),
                                onPressed: _openManageCommunitySheet,
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Nombre y Badges
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            _comm.name,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: colors.text,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color:
                                catStyle.gradient.first.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: catStyle.gradient.first
                                    .withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(catStyle.icon,
                                  size: 12, color: catStyle.gradient.first),
                              const SizedBox(width: 4),
                              Text(
                                catStyle.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: catStyle.gradient.first,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_comm.isPrivate) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color: Colors.amber.withValues(alpha: 0.4)),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.lock_rounded,
                                    size: 11, color: Colors.amber),
                                SizedBox(width: 4),
                                Text('Privada',
                                    style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.amber)),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),

                    // Slug
                    Text(
                      'c/${_comm.slug}',
                      style: TextStyle(
                        fontSize: 13,
                        color: colors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Descripción
                    if (_comm.description.isNotEmpty)
                      Text(
                        _comm.description,
                        style: TextStyle(
                            fontSize: 13.5,
                            color: colors.subtext,
                            height: 1.45),
                      ),
                    const SizedBox(height: 10),

                    // Estadísticas y Creador
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _communityMetric(
                          Icons.people_alt_rounded,
                          _comm.membersCount,
                          _comm.membersCount == 1 ? 'miembro' : 'miembros',
                          colors,
                        ),
                        _communityMetric(
                          Icons.chat_bubble_outline_rounded,
                          _comm.postsCount,
                          _comm.postsCount == 1
                              ? 'publicación'
                              : 'publicaciones',
                          colors,
                        ),
                        if (_comm.creatorUsername != null &&
                            _comm.creatorId != null)
                          ActionChip(
                            avatar: Icon(Icons.workspace_premium_rounded,
                                size: 15, color: colors.primary),
                            label: Text('Por @${_comm.creatorUsername}'),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    ProfileScreen(userId: _comm.creatorId),
                              ),
                            ),
                            backgroundColor:
                                colors.primary.withValues(alpha: 0.08),
                            side: BorderSide(
                                color: colors.primary.withValues(alpha: 0.18)),
                            labelStyle: TextStyle(
                              color: colors.primary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
            ),

            // Tab bar adherente moderna estilo pill
            SliverPersistentHeader(
              pinned: true,
              delegate: _SliverTabBarDelegate(
                Container(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: colors.cardElevated,
                    borderRadius: BorderRadius.circular(16),
                    border:
                        Border.all(color: colors.border.withValues(alpha: 0.6)),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    tabAlignment: TabAlignment.center,
                    labelColor: colors.onPrimary,
                    unselectedLabelColor: colors.subtext,
                    indicator: BoxDecoration(
                      color: colors.primary,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: colors.primary.withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    indicatorSize: TabBarIndicatorSize.tab,
                    dividerColor: Colors.transparent,
                    labelStyle: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13),
                    unselectedLabelStyle: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13),
                    tabs: communityTabs
                        .map((tab) => Tab(text: tab.title))
                        .toList(growable: false),
                  ),
                ),
                backgroundColor: colors.bg,
                height: 54,
              ),
            ),
          ];
        },
        body: TabBarView(
          controller: _tabController,
          children: communityTabs
              .map((tab) => KeyedSubtree(
                    key: ValueKey('community_${_comm.id}_${tab.id}'),
                    child: tab.page,
                  ))
              .toList(growable: false),
        ),
      ),
    );
  }

  Widget _communityMetric(
      IconData icon, int count, String label, AppColors colors) {
    return Container(
      constraints: const BoxConstraints(minHeight: 34),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: colors.cardElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: colors.primary),
          const SizedBox(width: 6),
          Text(
            '$count $label',
            style: TextStyle(
              fontSize: 11.5,
              color: colors.subtext,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  List<_CommunityTabSpec> _communityTabs(
          AppColors colors, CommunityCategoryStyle catStyle) =>
      [
        _CommunityTabSpec('posts', 'Publicaciones', _buildPostsTab(colors)),
        if (_comm.newsEnabled)
          _CommunityTabSpec('news', 'Noticias', _buildNewsTab(colors)),
        if (_comm.chatEnabled)
          _CommunityTabSpec(
            'chat',
            'Chat',
            CommunityChatTab(
              community: _comm,
              currentUser: _currentUser,
            ),
          ),
        _CommunityTabSpec('members', 'Miembros', _buildMembersTab(colors)),
        _CommunityTabSpec('rules', 'Reglas', _buildInfoTab(colors, catStyle)),
      ];

  Widget _buildNewsTab(AppColors colors) {
    final news = _newsPosts;
    return RefreshIndicator(
      onRefresh: _loadData,
      color: colors.primary,
      child: news.isEmpty
          ? ListView(
              primary: true,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(32),
              children: [
                const SizedBox(height: 56),
                Icon(Icons.campaign_outlined, size: 44, color: colors.primary),
                const SizedBox(height: 14),
                Text('Todavía no hay noticias',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: colors.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 17)),
                const SizedBox(height: 6),
                Text(
                  _comm.canModerate
                      ? 'Publica una noticia desde el botón Publicar.'
                      : 'Las noticias de la comunidad aparecerán aquí.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.subtext),
                ),
              ],
            )
          : ListView.builder(
              primary: true,
              padding: const EdgeInsets.only(top: 8, bottom: 80),
              itemCount: news.length,
              itemBuilder: (context, index) => PostCard(
                key: ValueKey('community_news_${news[index].id}'),
                post: news[index],
                currentUser: _currentUser,
                onLikeToggled: () => _toggleCommunityPostLike(news[index]),
                onDeleted: () {
                  setState(() {
                    _posts.removeWhere((post) => post.id == news[index].id);
                    _comm = _comm.copyWith(
                        postsCount: (_comm.postsCount - 1).clamp(0, 999999));
                  });
                },
              ),
            ),
    );
  }

  Widget _buildPostsTab(AppColors colors) {
    if (_isLoading) {
      return _buildPostsSkeleton(colors);
    }
    if (_loadError != null && _posts.isEmpty) {
      return _buildCommunityLoadError(colors, _loadError!, _loadData);
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      color: colors.primary,
      child: _posts.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(40),
              children: [
                const SizedBox(height: 30),
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.forum_outlined,
                        size: 32, color: colors.primary),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    'No hay publicaciones aún',
                    style: TextStyle(
                        color: colors.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    _isMember
                        ? 'Comparte ideas, imágenes o preguntas con la comunidad.'
                        : _comm.isPrivate
                            ? 'Únete para acceder a las publicaciones de esta comunidad privada.'
                            : 'Únete a la comunidad para compartir ideas, imágenes o preguntas.',
                    style: TextStyle(color: colors.subtext, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 20),
                Center(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                    ),
                    icon: Icon(
                        _isMember ? Icons.add_rounded : Icons.group_add_rounded,
                        size: 18),
                    label: Text(
                      _isMember ? 'Publicar en esta comunidad' : 'Unirme',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    onPressed: _isMember ? _openCreatePost : _toggleJoin,
                  ),
                ),
              ],
            )
          : NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification.depth == 0 &&
                    notification.metrics.extentAfter < 500) {
                  _loadMoreCommunityPosts();
                }
                return false;
              },
              child: ListView.builder(
                primary: true,
                padding: const EdgeInsets.only(top: 8, bottom: 80),
                itemCount: _posts.length + 1 + (_isLoadingMorePosts ? 1 : 0),
                itemBuilder: (ctx, i) {
                  if (i == 0) return _buildCommunityFeedHeader(colors);
                  final postIndex = i - 1;
                  if (postIndex >= _posts.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    );
                  }
                  final post = _posts[postIndex];
                  return PostCard(
                    key: ValueKey('comm_post_${post.id}'),
                    post: post,
                    currentUser: _currentUser,
                    onLikeToggled: () => _toggleCommunityPostLike(post),
                    onDeleted: () {
                      setState(() {
                        _posts.removeAt(postIndex);
                        _comm = _comm.copyWith(
                            postsCount:
                                (_comm.postsCount - 1).clamp(0, 999999));
                      });
                    },
                  );
                },
              )),
    );
  }

  Widget _buildCommunityFeedHeader(AppColors colors) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.primary.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Icon(
            _comm.isPrivate ? Icons.lock_outline_rounded : Icons.groups_rounded,
            size: 18,
            color: colors.primary,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Publicaciones de c/${_comm.slug}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _comm.isPrivate
                      ? 'Comunidad privada · solo miembros'
                      : 'Contenido compartido con esta comunidad',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: colors.subtext, fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${_comm.postsCount}',
            style: TextStyle(
              color: colors.primary,
              fontWeight: FontWeight.w900,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPostsSkeleton(AppColors colors) {
    Widget block(double width, double height, {double radius = 9}) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: colors.border.withValues(alpha: 0.34),
            borderRadius: BorderRadius.circular(radius),
          ),
        );

    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: List.generate(
        3,
        (_) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.cardElevated,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.border.withValues(alpha: 0.7)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  block(42, 42, radius: 21),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      block(120, 13),
                      const SizedBox(height: 7),
                      block(64, 10)
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 18),
              block(double.infinity, 13),
              const SizedBox(height: 8),
              block(210, 13),
              const SizedBox(height: 18),
              block(double.infinity, 150, radius: 14),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMembersSkeleton(AppColors colors) {
    Widget block(double width, double height, {double radius = 8}) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: colors.border.withValues(alpha: 0.34),
            borderRadius: BorderRadius.circular(radius),
          ),
        );

    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: 7,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, __) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            block(44, 44, radius: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  block(132, 13),
                  const SizedBox(height: 7),
                  block(88, 11)
                ],
              ),
            ),
            block(76, 28, radius: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildMembersTab(AppColors colors) {
    if (_isLoadingMembers) {
      return _buildMembersSkeleton(colors);
    }
    if (_membersLoadError != null) {
      return _buildCommunityLoadError(colors, _membersLoadError!, _loadMembers);
    }

    return Column(
      children: [
        if (_canModerateMembers)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _showActiveCommunitySanctions,
                icon: const Icon(Icons.shield_moon_rounded),
                label: const Text('Sanciones activas'),
              ),
            ),
          ),
        // Buscador de miembros
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _memberSearchCtrl,
            decoration: InputDecoration(
              hintText: 'Buscar miembro por usuario o nombre...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _memberSearchCtrl.text.isNotEmpty
                  ? IconButton(
                      tooltip: 'Borrar búsqueda',
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () => _memberSearchCtrl.clear(),
                    )
                  : null,
              filled: true,
              fillColor: colors.cardElevated,
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: colors.border),
              ),
            ),
          ),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
          child: Row(
            children: [
              Icon(Icons.people_alt_outlined, size: 15, color: colors.primary),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  _memberSearchCtrl.text.trim().isEmpty
                      ? '${_comm.membersCount} ${_comm.membersCount == 1 ? 'miembro' : 'miembros'}'
                      : '${_filteredMembers.length} resultados',
                  style: TextStyle(
                    color: colors.subtext,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (_comm.isPrivate)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: colors.cardElevated,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_outline_rounded,
                          size: 13, color: colors.subtext),
                      const SizedBox(width: 5),
                      Text('Privada',
                          style: TextStyle(
                              color: colors.subtext,
                              fontSize: 11,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
            ],
          ),
        ),

        if (_canManage)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.primary.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                Icon(Icons.shield_outlined, size: 16, color: colors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Como gestor puedes tocar los 3 puntos de cualquier miembro para asignar roles o expulsar.',
                    style: TextStyle(color: colors.subtext, fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ),

        Expanded(
          child: _filteredMembers.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.person_search_rounded,
                          size: 34, color: colors.subtext),
                      const SizedBox(height: 10),
                      Text(
                        _members.isEmpty
                            ? 'Aún no hay miembros para mostrar'
                            : 'No se encontraron miembros',
                        style: TextStyle(
                          color: colors.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (_members.isNotEmpty &&
                          _memberSearchCtrl.text.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _memberSearchCtrl.clear,
                          child: const Text('Limpiar búsqueda'),
                        ),
                      ],
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                  itemCount: _filteredMembers.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (ctx, i) {
                    final m = _filteredMembers[i];
                    final isTargetOwner = m.isOwner || m.id == _comm.creatorId;
                    final roleColor =
                        CommunityCategoryStyle.roleGradient(m.role).first;
                    final roleIcon = CommunityCategoryStyle.roleIcon(m.role);
                    final roleLabel = CommunityCategoryStyle.roleName(m.role);

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          vertical: 4, horizontal: 0),
                      leading: GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ProfileScreen(userId: m.id),
                            ),
                          );
                        },
                        child: UserAvatar(
                          imageUrl: m.avatarUrl,
                          username: m.username,
                          radius: 22,
                        ),
                      ),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              m.fullName != null && m.fullName!.isNotEmpty
                                  ? m.fullName!
                                  : '@${m.username}',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: colors.text,
                                  fontSize: 14),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (m.isVerified) ...[
                            const SizedBox(width: 4),
                            const Icon(Icons.verified_rounded,
                                size: 14, color: Color(0xFF007AFF)),
                          ],
                          if (m.isMod) ...[
                            const SizedBox(width: 4),
                            Icon(Icons.shield_rounded,
                                size: 13, color: colors.primary),
                          ],
                          if (m.isDev) ...[
                            const SizedBox(width: 4),
                            const Icon(Icons.code_rounded,
                                size: 13, color: Colors.purpleAccent),
                          ],
                          if (m.isSponsor) ...[
                            const SizedBox(width: 4),
                            const SponsorRoleMark(size: 10),
                          ],
                        ],
                      ),
                      subtitle: Text(
                        '@${m.username}',
                        style: TextStyle(color: colors.subtext, fontSize: 12),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Badge de rol
                          Semantics(
                            label: 'Rol: $roleLabel',
                            child: Tooltip(
                              message: roleLabel,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: roleColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: roleColor.withValues(alpha: 0.3)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(roleIcon, size: 12, color: roleColor),
                                    const SizedBox(width: 4),
                                    Text(
                                      roleLabel,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: roleColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          // Menú de gestión para admins/owners
                          if (_canModerateMembers &&
                              _canModerateTarget(m) &&
                              !isTargetOwner &&
                              m.id != _currentUid)
                            IconButton(
                              tooltip: 'Acciones para @${m.username}',
                              icon:
                                  const Icon(Icons.more_vert_rounded, size: 18),
                              color: colors.subtext,
                              onPressed: () => _showMemberActionSheet(m),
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

  Widget _buildCommunityLoadError(
      AppColors colors, String message, Future<void> Function() onRetry) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, color: colors.subtext, size: 32),
            const SizedBox(height: 10),
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.subtext, fontSize: 14)),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoTab(AppColors colors, CommunityCategoryStyle catStyle) {
    final rulesText = (_comm.rules != null && _comm.rules!.trim().isNotEmpty)
        ? _comm.rules!
        : '1. Respeta a todos los miembros de la comunidad.\n'
            '2. Comparte contenido relevante para la temática del grupo.\n'
            '3. No se permite spam, acoso ni contenido ilícito.\n'
            '4. Disfruta y participa libremente con la comunidad.';
    final rules = rulesText
        .split(RegExp(r'\r?\n'))
        .map((line) => line
            .replaceFirst(RegExp(r'^\s*(?:(?:\d+[.)])|[-*•])\s*'), '')
            .trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Tarjeta Normas
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colors.cardElevated,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.gavel_rounded,
                        color: colors.primary, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Normas de c/${_comm.slug}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: colors.text,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Column(
                children: [
                  for (var i = 0; i < rules.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              color: colors.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              rules[i],
                              style: TextStyle(
                                fontSize: 13.5,
                                color: colors.subtext,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Tarjeta Detalles
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colors.cardElevated,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Información del Espacio',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: colors.text),
              ),
              const SizedBox(height: 16),
              _buildInfoRow(
                Icons.calendar_today_rounded,
                'Fecha de creación',
                _comm.createdAt != null
                    ? '${_comm.createdAt!.day}/${_comm.createdAt!.month}/${_comm.createdAt!.year}'
                    : 'Reciente',
                colors,
              ),
              const SizedBox(height: 12),
              _buildInfoRow(
                Icons.lock_outline_rounded,
                'Tipo de acceso',
                _comm.isPrivate
                    ? 'Privada (Solo miembros)'
                    : 'Pública (Acceso libre)',
                colors,
              ),
              const SizedBox(height: 12),
              _buildInfoRow(
                Icons.category_rounded,
                'Categoría oficial',
                catStyle.label,
                colors,
              ),
              if (_comm.creatorUsername != null) ...[
                const SizedBox(height: 12),
                InkWell(
                  onTap: () {
                    if (_comm.creatorId != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              ProfileScreen(userId: _comm.creatorId),
                        ),
                      );
                    }
                  },
                  child: _buildInfoRow(
                    Icons.workspace_premium_rounded,
                    'Fundador',
                    '@${_comm.creatorUsername}',
                    colors,
                    highlight: true,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInfoRow(
      IconData icon, String title, String value, AppColors colors,
      {bool highlight = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon,
            size: 18, color: highlight ? colors.primary : colors.subtext),
        const SizedBox(width: 10),
        Text(title,
            style: TextStyle(
                fontSize: 13,
                color: colors.subtext,
                fontWeight: FontWeight.w600)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: highlight ? colors.primary : colors.text,
            ),
          ),
        ),
      ],
    );
  }
}

class _CommunityTabSpec {
  final String id;
  final String title;
  final Widget page;

  const _CommunityTabSpec(this.id, this.title, this.page);
}

class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final Color backgroundColor;
  final double height;

  _SliverTabBarDelegate(this.child,
      {required this.backgroundColor, this.height = 48.0});

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: backgroundColor,
      alignment: Alignment.center,
      child: child,
    );
  }

  @override
  bool shouldRebuild(_SliverTabBarDelegate oldDelegate) {
    return false;
  }
}

class CommunityChatTab extends StatefulWidget {
  final CommunityModel community;
  final UserModel? currentUser;

  const CommunityChatTab({
    super.key,
    required this.community,
    required this.currentUser,
  });

  @override
  State<CommunityChatTab> createState() => _CommunityChatTabState();
}

class _CommunityChatTabState extends State<CommunityChatTab>
    with WidgetsBindingObserver {
  final _messageController = TextEditingController();
  final _sendingKey = GlobalKey<FormState>();
  List<Map<String, dynamic>> _messages = [];
  Timer? _pollTimer;
  bool _loading = true;
  bool _loadingMessages = false;
  bool _loadingOlder = false;
  bool _hasOlderMessages = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
    _startPolling();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _load(silent: true),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
      unawaited(_load(silent: true));
    } else {
      _pollTimer?.cancel();
      _pollTimer = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (_loadingMessages || _loadingOlder) return;
    _loadingMessages = true;
    if (!silent && mounted) setState(() => _loading = true);
    try {
      final messages = await ApiService.getCommunityChatMessages(
        widget.community.id,
      );
      if (!mounted) return;
      final merged = <String, Map<String, dynamic>>{};
      for (final message in messages) {
        final id = message['id']?.toString();
        if (id != null && id.isNotEmpty) merged[id] = message;
      }
      for (final message in _messages) {
        final id = message['id']?.toString();
        if (id != null && id.isNotEmpty) merged.putIfAbsent(id, () => message);
      }
      setState(() {
        _messages = merged.values.toList();
        _hasOlderMessages = _hasOlderMessages || messages.length >= 60;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      _loadingMessages = false;
    }
  }

  Future<void> _loadOlder() async {
    if (_loadingMessages ||
        _loadingOlder ||
        !_hasOlderMessages ||
        _messages.isEmpty) {
      return;
    }
    final beforeId = _messages.last['id']?.toString();
    if (beforeId == null || beforeId.isEmpty) {
      setState(() => _hasOlderMessages = false);
      return;
    }
    setState(() => _loadingOlder = true);
    try {
      final older = await ApiService.getCommunityChatMessages(
        widget.community.id,
        beforeId: beforeId,
      );
      if (!mounted) return;
      final knownIds = _messages
          .map((message) => message['id']?.toString())
          .whereType<String>()
          .toSet();
      setState(() {
        _messages.addAll(older.where((message) {
          final id = message['id']?.toString();
          return id != null && id.isNotEmpty && knownIds.add(id);
        }));
        _hasOlderMessages = older.length >= 60;
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text('No se pudieron cargar mensajes anteriores: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  Future<void> _send() async {
    final content = _messageController.text.trim();
    if (_sending || content.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ApiService.sendCommunityChatMessage(widget.community.id, content);
      _messageController.clear();
      await _load(silent: true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _timeLabel(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final currentId = widget.currentUser?.id;
    return Column(
      children: [
        Expanded(
          child: _loading && _messages.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : _error != null && _messages.isEmpty
                  ? ListView(
                      primary: true,
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 56),
                        Icon(Icons.cloud_off_rounded,
                            size: 40, color: colors.subtext),
                        const SizedBox(height: 12),
                        Text(_error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: colors.subtext)),
                        TextButton(
                          onPressed: _load,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    )
                  : _messages.isEmpty
                      ? ListView(
                          primary: true,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(32),
                          children: [
                            const SizedBox(height: 50),
                            Icon(Icons.forum_outlined,
                                size: 42, color: colors.primary),
                            const SizedBox(height: 12),
                            Text('Empieza la conversación',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: colors.text,
                                    fontWeight: FontWeight.w800)),
                          ],
                        )
                      : ListView.builder(
                          primary: true,
                          reverse: true,
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
                          itemCount: _messages.length +
                              (_hasOlderMessages || _loadingOlder ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index == _messages.length) {
                              return Center(
                                child: TextButton.icon(
                                  onPressed: _loadingOlder ? null : _loadOlder,
                                  icon: _loadingOlder
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2),
                                        )
                                      : const Icon(Icons.history_rounded),
                                  label: Text(_loadingOlder
                                      ? 'Cargando…'
                                      : 'Cargar mensajes anteriores'),
                                ),
                              );
                            }
                            final message = _messages[index];
                            final own = currentId != null &&
                                message['user_id']?.toString() == currentId;
                            return Align(
                              alignment: own
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                constraints: BoxConstraints(
                                  maxWidth:
                                      MediaQuery.sizeOf(context).width * 0.78,
                                ),
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 13, vertical: 9),
                                decoration: BoxDecoration(
                                  color: own
                                      ? colors.primary.withValues(alpha: 0.18)
                                      : colors.cardElevated,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                      color: own
                                          ? colors.primary
                                              .withValues(alpha: 0.35)
                                          : colors.border
                                              .withValues(alpha: 0.6)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (!own)
                                      Text(
                                        '@${message['username'] ?? 'miembro'}',
                                        style: TextStyle(
                                            color: colors.primary,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12),
                                      ),
                                    Text(message['content']?.toString() ?? '',
                                        style: TextStyle(color: colors.text)),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        _timeLabel(message['created_at']),
                                        style: TextStyle(
                                            color: colors.subtext,
                                            fontSize: 10),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Form(
              key: _sendingKey,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 1000,
                      decoration: InputDecoration(
                        hintText: 'Escribe al chat de la comunidad…',
                        counterText: '',
                        filled: true,
                        fillColor: colors.inputBg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    tooltip: 'Enviar mensaje',
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

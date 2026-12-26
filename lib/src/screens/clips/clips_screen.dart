import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/system/visible_refresh.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../models/post/clip_model.dart';
import '../../services/api/api_service.dart';
import '../../services/api/clips_api.dart';
import '../../services/auth/auth_service.dart';
import '../../services/media/clip_upload_service.dart';
import '../../widgets/chat/send_to_kirux_sheet.dart';
import '../../widgets/common/adaptive_icon.dart';
import '../../widgets/common/badge_icon.dart';
import '../../widgets/common/kirux_options_sheet.dart';
import '../../widgets/common/sponsor_role_mark.dart';
import '../../widgets/media/clip_player.dart';
import '../../widgets/post/comments_sheet.dart';
import '../profile/profile_screen.dart';

class ClipsScreen extends StatefulWidget {
  final bool active;
  final String? initialClipId;
  final String? userId;
  const ClipsScreen({
    super.key,
    required this.active,
    this.initialClipId,
    this.userId,
  });

  @override
  State<ClipsScreen> createState() => _ClipsScreenState();
}

class _ClipInteractionState {
  final bool liked;
  final int likes;
  final bool bookmarked;
  final int bookmarks;
  const _ClipInteractionState({
    required this.liked,
    required this.likes,
    required this.bookmarked,
    required this.bookmarks,
  });
}

class _ClipsScreenState extends State<ClipsScreen>
    with VisibleRefresh<ClipsScreen> {
  static final Map<String, _ClipInteractionState> _interactionCache = {};

  final _pages = PageController();
  final List<ClipModel> _clips = [];
  final Set<String> _recordedViews = <String>{};
  Timer? _viewTimer;
  bool _showViewedClips = false;
  bool get _hasHistory => widget.initialClipId == null && widget.userId == null;
  String? get _history =>
      _hasHistory ? (_showViewedClips ? 'seen' : 'unseen') : null;

  void _scheduleView() {
    _viewTimer?.cancel();
    if (!widget.active ||
        !_visible ||
        _overlayOpen ||
        _current < 0 ||
        _current >= _clips.length) return;
    final id = _clips[_current].id;
    if (_recordedViews.contains(id)) return;
    _viewTimer = Timer(const Duration(milliseconds: 800), () async {
      if (!mounted ||
          !widget.active ||
          !_visible ||
          _overlayOpen ||
          ModalRoute.of(context)?.isCurrent == false ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
          !_recordedViews.add(id)) return;
      try {
        await ApiService.recordPostView(id);
      } catch (_) {
        _recordedViews.remove(id);
      }
    });
  }

  void _toggleViewedClips() {
    if (_loading) return;
    setState(() => _showViewedClips = !_showViewedClips);
    unawaited(_load(refresh: true));
  }

  Widget _historyButton() => TextButton(
        onPressed: _loading ? null : _toggleViewedClips,
        child: Text(
            _showViewedClips ? 'Volver a clips nuevos' : 'Ver clips vistos',
            style: const TextStyle(color: Colors.white)),
      );

  ClipModel _applyCachedInteraction(ClipModel clip) {
    final cached = _interactionCache[clip.id];
    if (cached == null) return clip;
    return clip.copyWith(
      liked: cached.liked,
      likes: cached.likes,
      bookmarked: cached.bookmarked,
      bookmarkCount: cached.bookmarks,
    );
  }

  void _updateClipState(ClipModel updated) {
    _interactionCache[updated.id] = _ClipInteractionState(
      liked: updated.liked,
      likes: updated.likes,
      bookmarked: updated.bookmarked,
      bookmarks: updated.bookmarkCount,
    );
    final idx = _clips.indexWhere((c) => c.id == updated.id);
    if (idx >= 0 && mounted) {
      setState(() {
        _clips[idx] = updated;
      });
    }
  }
  bool _loading = false,
      _bgFetching = false,
      _started = false,
      _overlayOpen = false,
      _visible = false;
  String? _next, _error;
  int _current = 0;
  int _lastUploadCounter = 0;
  DateTime _lastBgCheck = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  Future<void> refreshVisibleContent() async {
    if (!widget.active || !_hasHistory || _showViewedClips || _overlayOpen)
      return;
    _scheduleView();
    if (_clips.isEmpty) {
      await _load(refresh: true);
    } else {
      await _fetchFreshSilently();
    }
  }

  @override
  void initState() {
    super.initState();
    _lastUploadCounter = ClipUploadService.instance.completedCounter;
    ClipUploadService.instance.addListener(_onUploadStatusChanged);
    if (widget.active) _load(refresh: true);
  }

  void _onUploadStatusChanged() {
    final counter = ClipUploadService.instance.completedCounter;
    if (counter != _lastUploadCounter) {
      _lastUploadCounter = counter;
      if (mounted) {
        if (!_showViewedClips) unawaited(_load(refresh: true));
      }
    }
  }

  @override
  void didUpdateWidget(covariant ClipsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _scheduleView();
    if (widget.active && !_started) {
      _load(refresh: true);
    } else if (widget.active && !oldWidget.active) {
      if (_hasHistory || _clips.isEmpty) {
        _load(refresh: true);
      } else {
        unawaited(_fetchFreshSilently(force: true));
      }
    }
  }

  @override
  void dispose() {
    _viewTimer?.cancel();
    ClipUploadService.instance.removeListener(_onUploadStatusChanged);
    _pages.dispose();
    super.dispose();
  }

  Future<void> _load({bool refresh = false}) async {
    if (_loading) return;
    if (refresh) _viewTimer?.cancel();
    if (_started && _next == null && !refresh) return;
    _started = true;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ClipsApi.feed(
        before: refresh ? null : _next,
        postId: refresh ? widget.initialClipId : null,
        userId: widget.userId,
        history: _history,
      );
      if (mounted) {
        setState(() {
          if (refresh) {
            _clips.clear();
            _current = 0;
            if (_pages.hasClients) _pages.jumpToPage(0);
          }
          final ids = _clips.map((c) => c.id).toSet();
          final additions = page.clips
              .where((c) => !ids.contains(c.id))
              .map(_applyCachedInteraction)
              .toList();
          _clips.addAll(additions);
          _next = page.next;
        });
        _scheduleView();
        if (_clips.isEmpty && _next != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && widget.active && _clips.isEmpty) unawaited(_load());
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _fetchFreshSilently({bool force = false}) async {
    if (_bgFetching || _loading || _showViewedClips || !_hasHistory) return;
    final now = DateTime.now();
    if (!force && now.difference(_lastBgCheck) < const Duration(seconds: 4)) {
      return;
    }
    _lastBgCheck = now;
    _bgFetching = true;
    try {
      final page = await ClipsApi.feed(
        userId: widget.userId,
        history: _history,
        limit: 12,
      );
      if (!mounted || _showViewedClips || _loading || page.clips.isEmpty)
        return;
      final existingIds = _clips.map((c) => c.id).toSet();
      final fresh = page.clips
          .where((c) => !existingIds.contains(c.id))
          .map(_applyCachedInteraction)
          .toList();
      if (fresh.isEmpty || (_clips.isNotEmpty && _current >= _clips.length))
        return;
      setState(() {
        final insertAt = _clips.isEmpty
            ? 0
            : (_current + 1).clamp(0, _clips.length);
        _clips.insertAll(insertAt, fresh);
        if (_next == null && insertAt + fresh.length == _clips.length)
          _next = page.next;
      });
    } catch (_) {
      // Silent background check
    } finally {
      _bgFetching = false;
    }
  }

  Future<void> _open(Future<void> Function() action) async {
    setState(() => _overlayOpen = true);
    _scheduleView();
    try {
      await action();
    } finally {
      if (mounted) {
        setState(() => _overlayOpen = false);
        _scheduleView();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isStandalone = widget.initialClipId != null || widget.userId != null;
    return VisibilityDetector(
      key: Key(
          'clips-visibility-${widget.userId ?? 'feed'}-${widget.initialClipId ?? 'all'}'),
      onVisibilityChanged: (info) {
        final visible = info.visibleFraction > .5;
        if (mounted && visible != _visible) {
          setState(() => _visible = visible);
          _scheduleView();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: EdgeInsets.only(bottom: isStandalone ? 0 : 88),
              child: _clips.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: _loading
                            ? const CircularProgressIndicator(
                                color: Color(0xFF10D466),
                              )
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const AdaptiveIcon(
                                    Icons.video_library_outlined,
                                    color: Colors.white70,
                                    size: 44,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    _error == null
                                        ? (_hasHistory
                                            ? (_showViewedClips
                                                ? 'Aún no has visto clips'
                                                : 'Estás al día')
                                            : 'Todavía no hay clips')
                                        : 'No se pudieron cargar los clips',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  if (_error == null && _hasHistory)
                                    _historyButton(),
                                  if (_error != null) ...[
                                    const SizedBox(height: 12),
                                    TextButton(
                                      onPressed: () => _load(refresh: true),
                                      child: const Text('Reintentar'),
                                    ),
                                  ],
                                ],
                              ),
                      ),
                    )
                  : Stack(
                      children: [
                        PageView.builder(
                          controller: _pages,
                          scrollDirection: Axis.vertical,
                          itemCount: _clips.length +
                              (_hasHistory && _next == null && !_loading
                                  ? 1
                                  : 0),
                          onPageChanged: (index) {
                            setState(() => _current = index);
                            _scheduleView();
                            if (index >= _clips.length) return;
                            if (index >= _clips.length - 3) {
                              unawaited(_load());
                            }
                            unawaited(_fetchFreshSilently());
                          },
                          itemBuilder: (_, index) => index == _clips.length
                              ? Center(child: _historyButton())
                              : _ClipPage(
                                  key: ValueKey(_clips[index].id),
                                  clip: _clips[index],
                                  active: widget.active &&
                                      _visible &&
                                      !_overlayOpen &&
                                      index == _current,
                                  open: _open,
                                  onUpdated: _updateClipState,
                                  onDeleted: () {
                                    setState(() {
                                      _clips.removeAt(index);
                                      _current = _current.clamp(
                                        0,
                                        _clips.isEmpty ? 0 : _clips.length - 1,
                                      );
                                    });
                                    WidgetsBinding.instance
                                        .addPostFrameCallback((_) {
                                      if (mounted &&
                                          _pages.hasClients &&
                                          _clips.isNotEmpty) {
                                        _pages.jumpToPage(_current);
                                      }
                                    });
                                  },
                                ),
                        ),
                        if (_loading)
                          const Align(
                            alignment: Alignment.topCenter,
                            child: LinearProgressIndicator(
                              color: Color(0xFF10D466),
                            ),
                          ),
                        if (_error != null)
                          Align(
                            alignment: Alignment.topCenter,
                            child: TextButton(
                              onPressed: _load,
                              child: const Text(
                                'No se cargaron más clips. Reintentar',
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
            if (isStandalone)
              Positioned(
                top: MediaQuery.paddingOf(context).top + 8,
                left: 12,
                child: Material(
                  color: Colors.black.withValues(alpha: 0.45),
                  shape: const CircleBorder(),
                  child: IconButton(
                    icon: const AdaptiveIcon(
                      Icons.arrow_back_ios_new_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    onPressed: () => Navigator.of(context).maybePop(),
                    tooltip: 'Volver',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ClipPage extends StatefulWidget {
  final ClipModel clip;
  final bool active;
  final Future<void> Function(Future<void> Function()) open;
  final ValueChanged<ClipModel> onUpdated;
  final VoidCallback onDeleted;
  const _ClipPage({
    super.key,
    required this.clip,
    required this.active,
    required this.open,
    required this.onUpdated,
    required this.onDeleted,
  });

  @override
  State<_ClipPage> createState() => _ClipPageState();
}

class _ClipPageState extends State<_ClipPage> {
  late bool _liked = widget.clip.liked;
  late int _likes = widget.clip.likes;
  late bool _bookmarked = widget.clip.bookmarked;
  late int _bookmarks = widget.clip.bookmarkCount;
  bool _busy = false, _bookmarkBusy = false, _menuOpen = false;
  Offset? _heartOffset;
  bool _showHeart = false;
  Timer? _heartTimer;

  @override
  void dispose() {
    _heartTimer?.cancel();
    super.dispose();
  }

  void _handleDoubleTapLike() {
    HapticFeedback.mediumImpact();
    _heartTimer?.cancel();
    setState(() => _showHeart = true);
    _heartTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _showHeart = false);
    });
    if (!_liked) {
      _like();
    }
  }

  @override
  void didUpdateWidget(covariant _ClipPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clip.id != widget.clip.id ||
        oldWidget.clip.liked != widget.clip.liked ||
        oldWidget.clip.likes != widget.clip.likes) {
      _liked = widget.clip.liked;
      _likes = widget.clip.likes;
    }
    if (oldWidget.clip.id != widget.clip.id ||
        oldWidget.clip.bookmarked != widget.clip.bookmarked ||
        oldWidget.clip.bookmarkCount != widget.clip.bookmarkCount) {
      _bookmarked = widget.clip.bookmarked;
      _bookmarks = widget.clip.bookmarkCount;
    }
  }

  Future<void> _like() async {
    if (_busy) return;
    final prevLiked = _liked;
    final prevLikes = _likes;
    final optimisticLiked = !prevLiked;
    final optimisticLikes = (prevLikes + (optimisticLiked ? 1 : -1)).clamp(0, 999999999);
    setState(() {
      _busy = true;
      _liked = optimisticLiked;
      _likes = optimisticLikes;
    });
    widget.onUpdated(
      widget.clip.copyWith(liked: optimisticLiked, likes: optimisticLikes),
    );
    try {
      final serverLiked = await ApiService.toggleLike(widget.clip.id);
      if (mounted) {
        final finalLikes = serverLiked == optimisticLiked
            ? optimisticLikes
            : (prevLikes + (serverLiked == prevLiked ? 0 : (serverLiked ? 1 : -1)))
                .clamp(0, 999999999);
        setState(() {
          _liked = serverLiked;
          _likes = finalLikes;
        });
        widget.onUpdated(
          widget.clip.copyWith(liked: serverLiked, likes: finalLikes),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _liked = prevLiked;
          _likes = prevLikes;
        });
        widget.onUpdated(
          widget.clip.copyWith(liked: prevLiked, likes: prevLikes),
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo actualizar Me gusta.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleBookmark() async {
    if (_bookmarkBusy) return;
    final prevSaved = _bookmarked;
    final prevCount = _bookmarks;
    setState(() => _bookmarkBusy = true);
    try {
      final saved = await ApiService.toggleBookmark(widget.clip.id);
      if (mounted) {
        final nextCount = saved != prevSaved
            ? (prevCount + (saved ? 1 : -1)).clamp(0, 999999)
            : prevCount;
        setState(() {
          _bookmarks = nextCount;
          _bookmarked = saved;
        });
        widget.onUpdated(
          widget.clip.copyWith(bookmarked: saved, bookmarkCount: nextCount),
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saved ? 'Clip guardado en Guardados' : 'Quitado de Guardados',
            ),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo guardar el clip.')),
        );
      }
    } finally {
      if (mounted) setState(() => _bookmarkBusy = false);
    }
  }

  Future<void> _repostClip() async {
    final clip = widget.clip;
    final opinionCtrl = TextEditingController();
    final title = (clip.edit.title?.trim().isNotEmpty == true)
        ? clip.edit.title!.trim()
        : (clip.caption.trim().isNotEmpty ? clip.caption.trim() : 'Clip');
    await widget.open(() async {
      final result = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: const Color(0xFF101411),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            MediaQuery.viewInsetsOf(ctx).bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Responder al clip',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '@${clip.username} · $title',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white60, fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: opinionCtrl,
                maxLines: 3,
                maxLength: 400,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Añade tu opinión (opcional)…',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: const Color(0xFF181F1B),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, opinionCtrl.text.trim()),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF10D466),
                  foregroundColor: const Color(0xFF021208),
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Responder',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      );
      if (result == null || !mounted) return;
      try {
        final repostBody =
            result.isNotEmpty ? '[Repost opinion]: $result' : '';
        await ApiService.repostPost(clip.id, repostBody);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Respuesta publicada'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No se pudo publicar la respuesta.')),
          );
        }
      }
    });
    opinionCtrl.dispose();
  }

  Future<void> _openOptionsSheet(bool canDelete) async {
    final clip = widget.clip;
    setState(() => _menuOpen = true);
    final value = await showKiruxOptionsSheet<String>(
      context,
      title: 'Opciones del clip',
      options: [
        const KiruxSheetOption<String>(
          value: 'repost',
          label: 'Responder al clip',
          subtitle: 'Compártelo en tu perfil o añade tu opinión',
          icon: Icons.reply_rounded,
        ),
        const KiruxSheetOption<String>(
          value: 'send',
          label: 'Enviar por mensajes',
          subtitle: 'Compártelo en un chat de Kirux',
          icon: Icons.send_rounded,
        ),
        KiruxSheetOption<String>(
          value: 'bookmark',
          label: _bookmarked ? 'Quitar de guardados' : 'Guardar clip',
          icon: _bookmarked
              ? Icons.bookmark_rounded
              : Icons.bookmark_border_rounded,
          color: _bookmarked ? const Color(0xFF10D466) : null,
        ),
        if (canDelete)
          const KiruxSheetOption<String>(
            value: 'delete',
            label: 'Eliminar clip',
            icon: Icons.delete_outline_rounded,
            destructive: true,
          ),
      ],
    );
    if (!mounted) return;
    setState(() => _menuOpen = false);
    if (value == null) return;

    await widget.open(() async {
      if (value == 'repost') {
        await _repostClip();
      } else if (value == 'send') {
        await showSendToKiruxSheet(
          context,
          postId: clip.id,
          isClip: true,
          preview: clip.edit.title ?? clip.caption,
        );
      } else if (value == 'bookmark') {
        await _toggleBookmark();
      } else if (value == 'delete' && canDelete) {
        final messenger = ScaffoldMessenger.of(context);
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('¿Eliminar clip?'),
            content: const Text(
              'El clip dejará de estar disponible en Kirux.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Eliminar'),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
        try {
          await ApiService.deletePost(clip.id);
          if (mounted) widget.onDeleted();
        } catch (_) {
          if (mounted) {
            messenger.showSnackBar(
              const SnackBar(content: Text('No se pudo eliminar el clip.')),
            );
          }
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final clip = widget.clip;
    final auth = context.watch<AuthService>();
    final canDelete = auth.currentUserId == clip.userId ||
        auth.isAdmin ||
        auth.isMod ||
        auth.isDev ||
        auth.isCeo;
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final title = clip.edit.title?.trim() ?? '';
    var bodyCaption = clip.caption.trim();
    if (title.isNotEmpty && bodyCaption.startsWith(title)) {
      bodyCaption = bodyCaption.substring(title.length).trim();
    }
    final displayTags = clip.edit.hashtags;
    if (displayTags.isNotEmpty) {
      final tagsLine = displayTags.join(' ');
      if (bodyCaption.endsWith(tagsLine)) {
        bodyCaption = bodyCaption
            .substring(0, bodyCaption.length - tagsLine.length)
            .trim();
      }
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onDoubleTapDown: (details) => _heartOffset = details.localPosition,
          onDoubleTap: _handleDoubleTapLike,
          child: ClipPlayer(
            source: clip.videoUrl,
            edit: clip.edit,
            active: widget.active && !_menuOpen,
          ),
        ),
        if (_heartOffset != null)
          Positioned(
            left: _heartOffset!.dx - 46,
            top: _heartOffset!.dy - 46,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _showHeart ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 220),
                child: AnimatedScale(
                  scale: _showHeart ? 1.12 : 0.45,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutBack,
                  child: const Icon(
                    Icons.favorite_rounded,
                    size: 92,
                    color: Color(0xFFFF3B6B),
                    shadows: [
                      Shadow(
                        color: Colors.black54,
                        blurRadius: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [.55, 1],
                colors: [Colors.transparent, Colors.black87],
              ),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 84,
          bottom: 24 + bottomSafe * 0.25,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => widget.open(() async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProfileScreen(userId: clip.userId),
                    ),
                  );
                }),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipOval(
                      child: clip.avatarUrl.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: clip.avatarUrl,
                              width: 36,
                              height: 36,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => Container(
                                width: 36,
                                height: 36,
                                color: const Color(0xFF1B2B21),
                                alignment: Alignment.center,
                                child: Text(
                                  clip.username.isNotEmpty
                                      ? clip.username[0].toUpperCase()
                                      : 'K',
                                  style: const TextStyle(
                                    color: Color(0xFF10D466),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            )
                          : Container(
                              width: 36,
                              height: 36,
                              color: const Color(0xFF1B2B21),
                              alignment: Alignment.center,
                              child: Text(
                                clip.username.isNotEmpty
                                    ? clip.username[0].toUpperCase()
                                    : 'K',
                                style: const TextStyle(
                                  color: Color(0xFF10D466),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  clip.fullName.isNotEmpty
                                      ? clip.fullName
                                      : '@${clip.username}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15.5,
                                    color: Colors.white,
                                    shadows: [
                                      Shadow(
                                        color: Colors.black87,
                                        blurRadius: 6,
                                        offset: Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (clip.isVerified) ...[
                                const SizedBox(width: 4),
                                const AdaptiveIcon(
                                  Icons.verified_rounded,
                                  size: 16,
                                  color: Color(0xFF007AFF),
                                ),
                              ],
                              if (clip.isCeo) ...[
                                const SizedBox(width: 3),
                                const AdaptiveIcon(
                                  Icons.star_rounded,
                                  size: 15,
                                  color: Colors.amber,
                                ),
                              ],
                              if (clip.isDev) ...[
                                const SizedBox(width: 3),
                                const AdaptiveIcon(
                                  Icons.code_rounded,
                                  size: 15,
                                  color: Colors.purpleAccent,
                                ),
                              ],
                              if (clip.isMod) ...[
                                const SizedBox(width: 3),
                                const AdaptiveIcon(
                                  Icons.shield_rounded,
                                  size: 15,
                                  color: Color(0xFF10D466),
                                ),
                              ],
                              if (clip.isBetaTester) ...[
                                const SizedBox(width: 3),
                                const AdaptiveIcon(
                                  Icons.science_rounded,
                                  size: 15,
                                  color: Color(0xFF06B6D4),
                                ),
                              ],
                              if (clip.isSponsor) ...[
                                const SizedBox(width: 3),
                                const SponsorRoleMark(size: 11),
                              ],
                              if (clip.equippedBadgeId != null &&
                                  clip.equippedBadgeId!.trim().isNotEmpty) ...[
                                const SizedBox(width: 4),
                                BadgeIcon(
                                  badgeId: clip.equippedBadgeId,
                                  size: 15,
                                  simple: true,
                                  showTooltip: false,
                                ),
                              ],
                            ],
                          ),
                          if (clip.fullName.isNotEmpty &&
                              clip.fullName.toLowerCase() !=
                                  clip.username.toLowerCase())
                            Text(
                              '@${clip.username}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (title.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    height: 1.15,
                    shadows: [
                      Shadow(
                        color: Colors.black87,
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ],
              if (bodyCaption.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  bodyCaption,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    height: 1.25,
                  ),
                ),
              ],
              if (displayTags.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  children: displayTags
                      .map((tag) => Text(
                            tag,
                            style: const TextStyle(
                              color: Color(0xFF10D466),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ))
                      .toList(),
                ),
              ],
              if (clip.edit.musicTitle != null &&
                  clip.edit.musicTitle!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (clip.edit.musicCover != null &&
                          clip.edit.musicCover!.isNotEmpty) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.network(
                            clip.edit.musicCover!,
                            width: 22,
                            height: 22,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const AdaptiveIcon(
                              Icons.music_note_rounded,
                              size: 16,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          '♫ ${clip.edit.musicTitle}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        // Keep clip actions above the bottom safe area and beside the caption.
        Positioned(
          right: 12,
          bottom: 32 + bottomSafe,
          child: Column(
            children: [
              IconButton(
                onPressed: _busy ? null : _like,
                icon: AdaptiveIcon(
                  _liked ? Icons.favorite : Icons.favorite_border,
                  color: _liked ? Colors.redAccent : Colors.white,
                  size: 32,
                ),
                tooltip: _liked ? 'Quitar Me gusta' : 'Me gusta',
              ),
              Text(
                '$_likes',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              IconButton(
                onPressed: () => widget.open(() async {
                  await showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => CommentsSheet(
                      postId: clip.id,
                      postAuthorId: clip.userId,
                    ),
                  );
                }),
                icon: const AdaptiveIcon(
                  Icons.chat_bubble_outline,
                  color: Colors.white,
                  size: 30,
                ),
                tooltip: 'Comentarios',
              ),
              if (clip.commentCount > 0)
                Text(
                  '${clip.commentCount}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              const SizedBox(height: 14),
              IconButton(
                onPressed: _repostClip,
                icon: const AdaptiveIcon(
                  Icons.reply_rounded,
                  color: Colors.white,
                  size: 30,
                ),
                tooltip: 'Responder al clip',
              ),
              const SizedBox(height: 14),
              IconButton(
                onPressed: _bookmarkBusy ? null : _toggleBookmark,
                icon: AdaptiveIcon(
                  _bookmarked
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: _bookmarked ? const Color(0xFF10D466) : Colors.white,
                  size: 31,
                ),
                tooltip: _bookmarked ? 'Guardado' : 'Guardar clip',
              ),
              if (_bookmarks > 0)
                Text(
                  '$_bookmarks',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              const SizedBox(height: 14),
              IconButton(
                onPressed: () => _openOptionsSheet(canDelete),
                icon: const AdaptiveIcon(
                  Icons.more_horiz_rounded,
                  color: Colors.white,
                  size: 30,
                ),
                tooltip: 'Opciones del clip',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

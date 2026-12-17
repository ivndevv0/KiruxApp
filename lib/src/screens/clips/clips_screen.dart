import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:visibility_detector/visibility_detector.dart';
import '../../models/post/clip_model.dart';
import '../../services/api/api_service.dart';
import '../../services/api/clips_api.dart';
import '../../services/auth/auth_service.dart';
import '../../widgets/chat/send_to_kirux_sheet.dart';
import '../../widgets/common/adaptive_icon.dart';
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

class _ClipsScreenState extends State<ClipsScreen> {
  final _pages = PageController();
  final List<ClipModel> _clips = [];
  final Set<String> _seenIds = <String>{};
  bool _loading = false,
      _bgFetching = false,
      _started = false,
      _overlayOpen = false,
      _visible = false;
  String? _next, _error;
  int _current = 0;
  DateTime _lastBgCheck = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    if (widget.active) _load(refresh: true);
  }

  @override
  void didUpdateWidget(covariant ClipsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_started) {
      _load(refresh: true);
    } else if (widget.active && !oldWidget.active && _clips.isNotEmpty) {
      unawaited(_fetchFreshSilently(force: true));
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _load({bool refresh = false}) async {
    if (_loading) return;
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
        seen: refresh ? null : _seenIds,
      );
      if (mounted) {
        setState(() {
          if (refresh) {
            _clips.clear();
            _current = 0;
            if (_pages.hasClients) _pages.jumpToPage(0);
          }
          final ids = _clips.map((c) => c.id).toSet();
          final additions =
              page.clips.where((c) => !ids.contains(c.id)).toList();
          _clips.addAll(additions);
          _next = page.next;
          if (_clips.isNotEmpty) {
            _seenIds.add(_clips[_current.clamp(0, _clips.length - 1)].id);
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _fetchFreshSilently({bool force = false}) async {
    if (_bgFetching || _loading) return;
    final now = DateTime.now();
    if (!force && now.difference(_lastBgCheck) < const Duration(seconds: 4)) {
      return;
    }
    _lastBgCheck = now;
    _bgFetching = true;
    try {
      final page = await ClipsApi.feed(
        userId: widget.userId,
        seen: _seenIds,
        limit: 12,
      );
      if (!mounted || page.clips.isEmpty) return;
      final existingIds = _clips.map((c) => c.id).toSet();
      final fresh =
          page.clips.where((c) => !existingIds.contains(c.id)).toList();
      if (fresh.isEmpty) return;
      setState(() {
        // Insert new unseen clips right after the next upcoming clip so swiping discovers new uploads immediately
        final insertAt = (_current + 2).clamp(0, _clips.length);
        _clips.insertAll(insertAt, fresh);
        if (page.next != null) _next = page.next;
      });
    } catch (_) {
      // Silent background check; never interrupt playback
    } finally {
      _bgFetching = false;
    }
  }

  Future<void> _open(Future<void> Function() action) async {
    setState(() => _overlayOpen = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _overlayOpen = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isStandalone = widget.initialClipId != null || widget.userId != null;
    return VisibilityDetector(
      key: Key('clips-visibility-${widget.userId ?? 'feed'}-${widget.initialClipId ?? 'all'}'),
      onVisibilityChanged: (info) {
        final visible = info.visibleFraction > .5;
        if (mounted && visible != _visible) {
          setState(() => _visible = visible);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          elevation: 0,
          title: const Text(
            'Clips',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        body: Padding(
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
                                    ? 'Todavía no hay clips'
                                    : 'No se pudieron cargar los clips',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                                textAlign: TextAlign.center,
                              ),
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
                      itemCount: _clips.length,
                      onPageChanged: (index) {
                        setState(() => _current = index);
                        if (index >= 0 && index < _clips.length) {
                          _seenIds.add(_clips[index].id);
                        }
                        if (index >= _clips.length - 3) {
                          unawaited(_load());
                        }
                        unawaited(_fetchFreshSilently());
                      },
                      itemBuilder: (_, index) => _ClipPage(
                        key: ValueKey(_clips[index].id),
                        clip: _clips[index],
                        active: widget.active &&
                            _visible &&
                            !_overlayOpen &&
                            index == _current,
                        open: _open,
                        onDeleted: () {
                          setState(() {
                            _clips.removeAt(index);
                            _current = _current.clamp(
                              0,
                              _clips.isEmpty ? 0 : _clips.length - 1,
                            );
                          });
                          WidgetsBinding.instance.addPostFrameCallback((_) {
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
      ),
    );
  }
}

class _ClipPage extends StatefulWidget {
  final ClipModel clip;
  final bool active;
  final Future<void> Function(Future<void> Function()) open;
  final VoidCallback onDeleted;
  const _ClipPage({
    super.key,
    required this.clip,
    required this.active,
    required this.open,
    required this.onDeleted,
  });

  @override
  State<_ClipPage> createState() => _ClipPageState();
}

class _ClipPageState extends State<_ClipPage> {
  late bool _liked = widget.clip.liked;
  late int _likes = widget.clip.likes;
  bool _busy = false, _menuOpen = false;

  Future<void> _like() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final liked = await ApiService.toggleLike(widget.clip.id);
      if (mounted) {
        setState(() {
          if (liked != _liked) _likes += liked ? 1 : -1;
          _liked = liked;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo actualizar Me gusta.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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

    return Stack(
      fit: StackFit.expand,
      children: [
        ClipPlayer(
          source: clip.videoUrl,
          edit: clip.edit,
          active: widget.active && !_menuOpen,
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
              TextButton(
                onPressed: () => widget.open(() async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProfileScreen(userId: clip.userId),
                    ),
                  );
                }),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  '@${clip.username}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
              ),
              if (clip.caption.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  clip.caption,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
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
        // Raised right-side action buttons so they sit comfortably higher up
        Positioned(
          right: 12,
          bottom: 96 + bottomSafe * 0.35,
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
              const SizedBox(height: 16),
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
              const SizedBox(height: 16),
              PopupMenuButton<String>(
                tooltip: 'Opciones del clip',
                onOpened: () => setState(() => _menuOpen = true),
                onCanceled: () => setState(() => _menuOpen = false),
                icon: const AdaptiveIcon(
                  Icons.more_horiz_rounded,
                  color: Colors.white,
                  size: 30,
                ),
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'send',
                    child: Row(
                      children: [
                        AdaptiveIcon(Icons.send_rounded),
                        SizedBox(width: 12),
                        Text('Enviar por mensajes'),
                      ],
                    ),
                  ),
                  if (canDelete)
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          AdaptiveIcon(
                            Icons.delete_outline_rounded,
                            color: Colors.redAccent,
                          ),
                          SizedBox(width: 12),
                          Text('Eliminar clip'),
                        ],
                      ),
                    ),
                ],
                onSelected: (value) {
                  setState(() => _menuOpen = false);
                  widget.open(() async {
                    if (value == 'send') {
                      await showSendToKiruxSheet(
                        context,
                        postId: clip.id,
                        isClip: true,
                        preview: clip.caption,
                      );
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
                            const SnackBar(
                              content: Text('No se pudo eliminar el clip.'),
                            ),
                          );
                        }
                      }
                    }
                  });
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

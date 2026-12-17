import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:visibility_detector/visibility_detector.dart';
import '../../models/post/clip_model.dart';
import '../../services/api/api_service.dart';
import '../../services/api/clips_api.dart';
import '../../widgets/media/clip_player.dart';
import '../../widgets/post/comments_sheet.dart';
import '../profile/profile_screen.dart';
import 'clip_editor_screen.dart';

class ClipsScreen extends StatefulWidget {
  final bool active;
  const ClipsScreen({super.key, required this.active});
  @override
  State<ClipsScreen> createState() => _ClipsScreenState();
}

class _ClipsScreenState extends State<ClipsScreen> {
  final _pages = PageController();
  final List<ClipModel> _clips = [];
  bool _loading = false,
      _started = false,
      _overlayOpen = false,
      _visible = false;
  String? _next, _error;
  int _current = 0;
  @override
  void initState() {
    super.initState();
    if (widget.active) _load(refresh: true);
  }

  @override
  void didUpdateWidget(covariant ClipsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_started) _load(refresh: true);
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
      final page = await ClipsApi.feed(before: refresh ? null : _next);
      if (mounted)
        setState(() {
          if (refresh) {
            _clips.clear();
            _current = 0;
            if (_pages.hasClients) _pages.jumpToPage(0);
          }
          final ids = _clips.map((c) => c.id).toSet();
          _clips.addAll(page.clips.where((c) => !ids.contains(c.id)));
          _next = page.next;
        });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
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
  Widget build(BuildContext context) => VisibilityDetector(
        key: const Key('clips-visibility'),
        onVisibilityChanged: (info) {
          final visible = info.visibleFraction > .5;
          if (mounted && visible != _visible)
            setState(() => _visible = visible);
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
              title: const Text('Clips'),
              actions: [
                IconButton(
                    onPressed: _loading ? null : () => _load(refresh: true),
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Actualizar clips'),
                IconButton(
                    onPressed: () => _open(() async {
                          if (await openClipEditor(context) == true)
                            await _load(refresh: true);
                        }),
                    icon: const Icon(Icons.add),
                    tooltip: 'Crear clip'),
              ]),
          body: Padding(
              padding: const EdgeInsets.only(bottom: 88),
              child: _clips.isEmpty
                  ? Center(
                      child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: _loading
                              ? const CircularProgressIndicator()
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                      const Icon(Icons.video_library_outlined,
                                          color: Colors.white70, size: 44),
                                      const SizedBox(height: 16),
                                      Text(
                                          _error == null
                                              ? 'Todavía no hay clips'
                                              : 'No se pudieron cargar los clips',
                                          style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 20),
                                          textAlign: TextAlign.center),
                                      const SizedBox(height: 12),
                                      TextButton(
                                          onPressed: _error == null
                                              ? () => _open(() async {
                                                    if (await openClipEditor(
                                                            context) ==
                                                        true)
                                                      await _load(
                                                          refresh: true);
                                                  })
                                              : () => _load(refresh: true),
                                          child: Text(_error == null
                                              ? 'Crear el primer clip'
                                              : 'Reintentar')),
                                    ])))
                  : Stack(children: [
                      PageView.builder(
                          controller: _pages,
                          scrollDirection: Axis.vertical,
                          itemCount: _clips.length,
                          onPageChanged: (index) {
                            setState(() => _current = index);
                            if (index >= _clips.length - 3) _load();
                          },
                          itemBuilder: (_, index) => _ClipPage(
                              key: ValueKey(_clips[index].id),
                              clip: _clips[index],
                              active: widget.active &&
                                  _visible &&
                                  !_overlayOpen &&
                                  index == _current,
                              open: _open)),
                      if (_loading)
                        const Align(
                            alignment: Alignment.topCenter,
                            child: LinearProgressIndicator()),
                      if (_error != null)
                        Align(
                            alignment: Alignment.topCenter,
                            child: TextButton(
                                onPressed: _load,
                                child: const Text(
                                    'No se cargaron más clips. Reintentar'))),
                    ])),
        ),
      );
}

class _ClipPage extends StatefulWidget {
  final ClipModel clip;
  final bool active;
  final Future<void> Function(Future<void> Function()) open;
  const _ClipPage(
      {super.key,
      required this.clip,
      required this.active,
      required this.open});
  @override
  State<_ClipPage> createState() => _ClipPageState();
}

class _ClipPageState extends State<_ClipPage> {
  late bool _liked = widget.clip.liked;
  late int _likes = widget.clip.likes;
  bool _busy = false;
  Future<void> _like() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final liked = await ApiService.toggleLike(widget.clip.id);
      if (mounted)
        setState(() {
          if (liked != _liked) _likes += liked ? 1 : -1;
          _liked = liked;
        });
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No se pudo actualizar Me gusta.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final clip = widget.clip;
    return Stack(fit: StackFit.expand, children: [
      ClipPlayer(source: clip.videoUrl, edit: clip.edit, active: widget.active),
      const IgnorePointer(
          child: DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [.55, 1],
                      colors: [Colors.transparent, Colors.black87])))),
      Positioned(
          left: 16,
          right: 76,
          bottom: 20,
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                    onPressed: () => widget.open(() async {
                          await Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      ProfileScreen(userId: clip.userId)));
                        }),
                    style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.zero),
                    child: Text('@${clip.username}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 17))),
                if (clip.caption.isNotEmpty)
                  Text(clip.caption,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 15)),
                if (clip.edit.musicTitle != null)
                  Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text('♫ ${clip.edit.musicTitle}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70))),
              ])),
      Positioned(
          right: 12,
          bottom: 20,
          child: Column(children: [
            IconButton(
                onPressed: _busy ? null : _like,
                icon: Icon(_liked ? Icons.favorite : Icons.favorite_border,
                    color: _liked ? Colors.redAccent : Colors.white, size: 32),
                tooltip: _liked ? 'Quitar Me gusta' : 'Me gusta'),
            Text('$_likes', style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 16),
            IconButton(
                onPressed: () => widget.open(() async {
                      await showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          useSafeArea: true,
                          builder: (_) => CommentsSheet(
                              postId: clip.id, postAuthorId: clip.userId));
                    }),
                icon: const Icon(Icons.chat_bubble_outline,
                    color: Colors.white, size: 30),
                tooltip: 'Comentarios'),
            const SizedBox(height: 16),
            IconButton(
                onPressed: () => widget.open(() async {
                      await SharePlus.instance.share(ShareParams(
                          text:
                              'https://backend.kirux.eu/share/post/${clip.id}'));
                    }),
                icon:
                    const Icon(Icons.ios_share, color: Colors.white, size: 30),
                tooltip: 'Compartir clip'),
          ])),
    ]);
  }
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:video_player/video_player.dart';
import 'package:visibility_detector/visibility_detector.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';
import '../../models/post/post_model.dart';
import '../../services/api/api_service.dart';
import '../../services/auth/auth_service.dart';

class VideoAudioManager {
  VideoAudioManager._();

  static final ValueNotifier<bool> isMutedNotifier = ValueNotifier<bool>(true);

  static bool get isMuted => isMutedNotifier.value;

  static void toggleMute() {
    isMutedNotifier.value = !isMutedNotifier.value;
  }

  static void setMuted(bool muted) {
    if (isMutedNotifier.value != muted) {
      isMutedNotifier.value = muted;
    }
  }
}

class PostVideoPlayer extends StatefulWidget {
  final String videoUrl;
  final String? thumbnailUrl;
  final String? postId;
  final Map<String, String>? httpHeaders;
  final bool initiallyLiked;
  final VoidCallback? onDoubleTapLike;
  const PostVideoPlayer({
    super.key,
    required this.videoUrl,
    this.thumbnailUrl,
    this.postId,
    this.httpHeaders,
    this.initiallyLiked = false,
    this.onDoubleTapLike,
  });

  @override
  State<PostVideoPlayer> createState() => _PostVideoPlayerState();
}

class _PostVideoPlayerState extends State<PostVideoPlayer> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _hasError = false;
  bool _showControls = false;
  bool _isVisible = false;
  bool _userPaused = false;
  bool _isInitializing = false;
  int _initializationGeneration = 0;
  Timer? _hideTimer;
  Timer? _controllerUiUpdateTimer;
  Timer? _releaseTimer;

  @override
  void initState() {
    super.initState();
    VideoAudioManager.isMutedNotifier.addListener(_onGlobalMuteChanged);
  }

  @override
  void dispose() {
    VideoAudioManager.isMutedNotifier.removeListener(_onGlobalMuteChanged);
    _hideTimer?.cancel();
    _releaseTimer?.cancel();
    _controllerUiUpdateTimer?.cancel();
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      controller.removeListener(_onControllerChanged);
      unawaited(controller.dispose());
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant PostVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl == widget.videoUrl) return;
    _hideTimer?.cancel();
    final previous = _controller;
    _initializationGeneration++;
    _isInitializing = false;
    _controller = null;
    _isInitialized = false;
    _hasError = false;
    _showControls = false;
    _userPaused = false;
    if (previous != null) {
      previous.removeListener(_onControllerChanged);
      unawaited(previous.dispose());
    }
    if (_isVisible) unawaited(_initializePlayer());
  }

  void _onGlobalMuteChanged() {
    if (_controller != null && _isInitialized) {
      _controller!.setVolume(VideoAudioManager.isMuted ? 0.0 : 1.0);
    }
    if (mounted) setState(() {});
  }

  void _onControllerChanged() {
    if (!mounted || _controllerUiUpdateTimer?.isActive == true) return;
    _controllerUiUpdateTimer = Timer(const Duration(milliseconds: 200), () {
      _controllerUiUpdateTimer = null;
      if (mounted) setState(() {});
    });
  }

  void _startHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && (_controller?.value.isPlaying ?? false)) {
        setState(() => _showControls = false);
      }
    });
  }

  void _onVisibilityChanged(VisibilityInfo info) {
    final visible = info.visibleFraction >= 0.65;
    if (visible == _isVisible) return;
    _isVisible = visible;
    if (visible && !_userPaused) {
      _initializationGeneration++;
      _isInitializing = false;
      _releaseTimer?.cancel();
      _releaseTimer = null;
      unawaited(_initializePlayer());
    } else if (!visible) {
      _initializationGeneration++;
      _isInitializing = false;
      _userPaused = false;
      _controller?.pause();
      _releaseTimer?.cancel();
      _releaseTimer =
          Timer(const Duration(seconds: 6), _releaseOffscreenController);
    }
  }

  void _releaseOffscreenController() {
    if (!mounted || _isVisible) return;
    final controller = _controller;
    _controller = null;
    _isInitialized = false;
    if (controller != null) {
      controller.removeListener(_onControllerChanged);
      unawaited(controller.dispose());
    }
  }

  Future<void> _initializePlayer() async {
    if (_controller != null && _isInitialized) {
      await _controller!.play();
      _hideTimer?.cancel();
      if (mounted) setState(() => _showControls = false);
      return;
    }
    if (_isInitializing) return;
    final fixedUrl = UrlHelper.fixMediaUrl(widget.videoUrl);
    final uri = Uri.tryParse(fixedUrl);
    if (uri == null) {
      setState(() => _hasError = true);
      return;
    }

    _isInitializing = true;
    final generation = ++_initializationGeneration;
    VideoPlayerController? ctrl;
    try {
      ctrl = VideoPlayerController.networkUrl(
        uri,
        httpHeaders: widget.httpHeaders ?? const <String, String>{},
      );
      _controller = ctrl;
      await ctrl.initialize();
      if (!mounted || generation != _initializationGeneration || !_isVisible) {
        await ctrl.dispose();
        if (identical(_controller, ctrl)) _controller = null;
        return;
      }
      ctrl.setLooping(true);
      await ctrl.setVolume(VideoAudioManager.isMuted ? 0.0 : 1.0);
      if (!mounted || generation != _initializationGeneration || !_isVisible) {
        await ctrl.dispose();
        if (identical(_controller, ctrl)) _controller = null;
        return;
      }
      await ctrl.play();

      ctrl.addListener(_onControllerChanged);

      if (mounted) {
        setState(() {
          _isInitialized = true;
          _hasError = false;
          _showControls = false;
        });
      }
    } catch (e) {
      if (identical(_controller, ctrl)) {
        _controller = null;
        unawaited(ctrl?.dispose());
      }
      if (mounted && generation == _initializationGeneration) {
        setState(() {
          _hasError = true;
          _isInitialized = false;
        });
      }
    } finally {
      if (generation == _initializationGeneration) _isInitializing = false;
    }
  }

  void _togglePlayPause() {
    if (_controller == null || !_isInitialized) {
      _userPaused = false;
      unawaited(_initializePlayer());
      return;
    }

    if (_controller!.value.isPlaying) {
      _userPaused = true;
      _controller!.pause();
      _hideTimer?.cancel();
      setState(() => _showControls = true);
    } else {
      _userPaused = false;
      _controller!.play();
      setState(() => _showControls = true);
      _startHideTimer();
    }
  }

  void _toggleMute() {
    VideoAudioManager.toggleMute();
  }

  void _openFullscreen() {
    if (_controller == null || !_isInitialized) return;
    final wasPlaying = _controller!.value.isPlaying;
    _controller!.pause();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullscreenVideoFeedViewer(
          videoUrl: widget.videoUrl,
          postId: widget.postId,
          initiallyLiked: widget.initiallyLiked,
          onDoubleTapLike: widget.onDoubleTapLike,
          initialPosition: _controller!.value.position,
        ),
      ),
    ).then((retPos) {
      if (retPos is Duration && _controller != null) {
        _controller!.seekTo(retPos);
        if (wasPlaying) _controller!.play();
      }
    });
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return VisibilityDetector(
      key: ValueKey('kirux-video-${widget.postId ?? widget.videoUrl}'),
      onVisibilityChanged: _onVisibilityChanged,
      child: _buildPlayer(context),
    );
  }

  Widget _buildPlayer(BuildContext context) {
    final colors = AppColors.of(context);

    if (!_isInitialized || _controller == null) {
      if (_hasError) {
        return Container(
          height: 180,
          width: double.infinity,
          decoration: BoxDecoration(
            color: colors.cardElevated,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const AdaptiveIcon(Icons.error_outline_rounded,
                  color: AppTheme.errorColor, size: 36),
              const SizedBox(height: 8),
              Text(
                'No se pudo cargar el vídeo',
                style: TextStyle(
                    color: colors.text,
                    fontSize: 13,
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _hasError = false;
                        _controller?.dispose();
                        _controller = null;
                      });
                      _initializePlayer();
                    },
                    icon: const AdaptiveIcon(Icons.refresh_rounded, size: 16),
                    label: const Text('Reintentar'),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () => UrlHelper.openUrl(widget.videoUrl),
                    icon: const AdaptiveIcon(Icons.open_in_browser_rounded, size: 16),
                    label: const Text('Navegador'),
                  ),
                ],
              ),
            ],
          ),
        );
      }

      return Container(
        height: 220,
        width: double.infinity,
        decoration: BoxDecoration(
          color: colors.cardElevated,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (widget.thumbnailUrl != null &&
                  widget.thumbnailUrl!.trim().isNotEmpty)
                Positioned.fill(
                  child: Image.network(
                    UrlHelper.fixMediaUrl(widget.thumbnailUrl),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        colors.surface,
                        colors.cardElevated,
                      ],
                    ),
                  ),
                ),
              Positioned.fill(
                child: Container(
                  color: Colors.black.withValues(alpha: 0.25),
                ),
              ),
              GestureDetector(
                onTap: _initializePlayer,
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3), width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const AdaptiveIcon(Icons.play_arrow_rounded,
                      color: Colors.white, size: 34),
                ),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(20),
                    border:
                        Border.all(color: Colors.white.withValues(alpha: 0.15)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AdaptiveIcon(Icons.videocam_rounded,
                          color: AppTheme.primaryColor, size: 14),
                      SizedBox(width: 5),
                      Text(
                        'VÍDEO',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final rawRatio = _controller!.value.aspectRatio;
    final aspect = rawRatio > 0 ? rawRatio.clamp(0.65, 1.9) : 16 / 9;
    final isPlaying = _controller!.value.isPlaying;
    final position = _controller!.value.position;
    final duration = _controller!.value.duration;

    return Container(
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border.withValues(alpha: 0.5)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(
          aspectRatio: aspect,
          child: GestureDetector(
            onTap: () {
              setState(() => _showControls = !_showControls);
              if (_showControls && isPlaying) _startHideTimer();
            },
            child: Stack(
              alignment: Alignment.center,
              children: [
                Center(
                  child: AspectRatio(
                    aspectRatio: _controller!.value.aspectRatio,
                    child: VideoPlayer(_controller!),
                  ),
                ),
                AnimatedOpacity(
                  opacity: _showControls ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: IgnorePointer(
                    ignoring: !_showControls,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.5),
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.75),
                          ],
                          stops: const [0.0, 0.5, 1.0],
                        ),
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            top: 8,
                            right: 8,
                            child: IconButton(
                              icon: const AdaptiveIcon(Icons.fullscreen_rounded,
                                  color: Colors.white, size: 26),
                              onPressed: _openFullscreen,
                            ),
                          ),
                          Center(
                            child: GestureDetector(
                              onTap: _togglePlayPause,
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.2)),
                                ),
                                child: AdaptiveIcon(
                                  isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: 34,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 6,
                            left: 10,
                            right: 10,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                VideoProgressIndicator(
                                  _controller!,
                                  allowScrubbing: true,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 4),
                                  colors: VideoProgressColors(
                                    playedColor: AppTheme.primaryColor,
                                    bufferedColor:
                                        Colors.white.withValues(alpha: 0.3),
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.15),
                                  ),
                                ),
                                Row(
                                  children: [
                                    GestureDetector(
                                      onTap: _togglePlayPause,
                                      child: AdaptiveIcon(
                                        isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${_formatDuration(position)} / ${_formatDuration(duration)}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const Spacer(),
                                    GestureDetector(
                                      onTap: _openFullscreen,
                                      child: const AdaptiveIcon(
                                        Icons.fullscreen_rounded,
                                        color: Colors.white,
                                        size: 20,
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
                ),
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: Material(
                    color: Colors.black.withValues(alpha: 0.68),
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: VideoAudioManager.isMuted
                          ? 'Activar sonido'
                          : 'Silenciar vídeo',
                      visualDensity: VisualDensity.compact,
                      constraints:
                          const BoxConstraints.tightFor(width: 40, height: 40),
                      icon: AdaptiveIcon(
                        VideoAudioManager.isMuted
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      onPressed: _toggleMute,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FullscreenVideoViewer extends StatefulWidget {
  final String videoUrl;
  final Duration initialPosition;
  const FullscreenVideoViewer({
    super.key,
    required this.videoUrl,
    required this.initialPosition,
  });

  @override
  State<FullscreenVideoViewer> createState() => _FullscreenVideoViewerState();
}

class FullscreenVideoFeedViewer extends StatefulWidget {
  final String videoUrl;
  final String? postId;
  final bool initiallyLiked;
  final VoidCallback? onDoubleTapLike;
  final Duration initialPosition;

  const FullscreenVideoFeedViewer({
    super.key,
    required this.videoUrl,
    required this.initialPosition,
    this.postId,
    this.initiallyLiked = false,
    this.onDoubleTapLike,
  });

  @override
  State<FullscreenVideoFeedViewer> createState() =>
      _FullscreenVideoFeedViewerState();
}

class _FullscreenClip {
  final String id;
  final String url;
  final bool isLiked;

  const _FullscreenClip({
    required this.id,
    required this.url,
    this.isLiked = false,
  });
}

class _FullscreenVideoFeedViewerState extends State<FullscreenVideoFeedViewer>
    with WidgetsBindingObserver {
  late final List<_FullscreenClip> _clips;
  VideoPlayerController? _controller;
  int _activeIndex = 0;
  int _feedOffset = 0;
  int _controllerGeneration = 0;
  bool _isInitialized = false;
  bool _showControls = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  bool _loadFailed = false;
  bool _waitingAtEnd = false;
  bool _showLikedHeart = false;
  final Set<String> _likedClipIds = <String>{};
  Duration _originPosition = Duration.zero;
  Timer? _hideTimer;
  Timer? _likedHeartTimer;
  Timer? _controllerUiUpdateTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    VideoAudioManager.isMutedNotifier.addListener(_onMuteChanged);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _clips = [
      _FullscreenClip(
        id: widget.postId ?? widget.videoUrl,
        url: UrlHelper.fixMediaUrl(widget.videoUrl),
        isLiked: widget.initiallyLiked,
      ),
    ];
    if (widget.initiallyLiked && widget.postId != null) {
      _likedClipIds.add(widget.postId!);
    }
    _originPosition = widget.initialPosition;
    unawaited(_initializeActiveClip());
    unawaited(_loadMoreClips());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    VideoAudioManager.isMutedNotifier.removeListener(_onMuteChanged);
    _hideTimer?.cancel();
    _likedHeartTimer?.cancel();
    _controllerUiUpdateTimer?.cancel();
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      controller.removeListener(_onControllerChanged);
      unawaited(controller.dispose());
    }
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      if (controller?.value.isPlaying == true) unawaited(controller!.pause());
    } else if (state == AppLifecycleState.resumed &&
        _isInitialized &&
        !_waitingAtEnd) {
      unawaited(_controller?.play());
    }
  }

  void _onMuteChanged() {
    final controller = _controller;
    if (controller != null && _isInitialized) {
      unawaited(controller.setVolume(VideoAudioManager.isMuted ? 0 : 1));
    }
    if (mounted) setState(() {});
  }

  void _onControllerChanged() {
    final controller = _controller;
    if (controller == null || !mounted) return;
    if (_activeIndex == 0 && controller.value.isInitialized) {
      _originPosition = controller.value.position;
    }
    if (_controllerUiUpdateTimer?.isActive == true) return;
    _controllerUiUpdateTimer = Timer(const Duration(milliseconds: 200), () {
      _controllerUiUpdateTimer = null;
      if (mounted) setState(() {});
    });
  }

  Future<void> _initializeActiveClip() async {
    final generation = ++_controllerGeneration;
    final previous = _controller;
    _controller = null;
    _isInitialized = false;
    if (mounted) setState(() {});
    await previous?.dispose();

    final clip = _clips[_activeIndex];
    final uri = Uri.tryParse(clip.url);
    if (uri == null || !uri.hasScheme) return;
    final controller = VideoPlayerController.networkUrl(uri);
    _controller = controller;
    controller.addListener(_onControllerChanged);
    try {
      await controller.initialize();
      if (!mounted || generation != _controllerGeneration) {
        await controller.dispose();
        return;
      }
      await controller.setLooping(true);
      await controller.setVolume(VideoAudioManager.isMuted ? 0 : 1);
      if (_activeIndex == 0 && widget.initialPosition > Duration.zero) {
        final start = widget.initialPosition > controller.value.duration
            ? controller.value.duration
            : widget.initialPosition;
        await controller.seekTo(start);
      }
      _isInitialized = true;
      await controller.play();
      if (mounted) {
        setState(() => _showControls = true);
        _startHideTimer();
      }
    } catch (error) {
      debugPrint('[FullscreenVideoFeed] No se pudo iniciar vídeo: $error');
      if (mounted && generation == _controllerGeneration) {
        setState(() => _isInitialized = false);
      }
    }
  }

  Future<void> _loadMoreClips() async {
    if (_loadingMore || !_hasMore) return;
    setState(() {
      _loadingMore = true;
      _loadFailed = false;
    });
    final clipCountBeforeLoad = _clips.length;
    const pageSize = 40;
    const maxPagesPerLoad = 4;
    try {
      final userId = await AuthService.getCurrentUserId() ?? '';
      var scannedPages = 0;
      while (_hasMore &&
          _clips.length == clipCountBeforeLoad &&
          scannedPages < maxPagesPerLoad) {
        final posts = await ApiService.getFeed(
          userId,
          filter: 'recientes',
          limit: pageSize,
          offset: _feedOffset,
        );
        scannedPages++;
        if (posts.isEmpty) {
          _hasMore = false;
          break;
        }

        _feedOffset += posts.length;
        if (posts.length < pageSize) _hasMore = false;

        final knownIds = _clips.map((clip) => clip.id).toSet();
        for (final PostModel post in posts) {
          final url = post.videoUrl?.trim();
          if (url == null || url.isEmpty || knownIds.contains(post.id)) {
            continue;
          }
          knownIds.add(post.id);
          _clips.add(_FullscreenClip(
            id: post.id,
            url: UrlHelper.fixMediaUrl(url),
            isLiked: post.userHasLiked,
          ));
          if (post.userHasLiked) _likedClipIds.add(post.id);
        }
      }
    } catch (error) {
      debugPrint(
          '[FullscreenVideoFeed] No se pudieron cargar más vídeos: $error');
      _loadFailed = true;
    } finally {
      _loadingMore = false;
      if (mounted) {
        final foundNewClip = _clips.length > clipCountBeforeLoad;
        final activateLoadedClip = foundNewClip && _waitingAtEnd;
        setState(() {
          if (activateLoadedClip) {
            _activeIndex = clipCountBeforeLoad;
            _waitingAtEnd = false;
            _showControls = true;
          }
        });
        if (activateLoadedClip) unawaited(_initializeActiveClip());
      }
    }
  }

  void _onPageChanged(int index) {
    if (index >= _clips.length) {
      _waitingAtEnd = true;
      _hideTimer?.cancel();
      if (_controller?.value.isPlaying == true) {
        unawaited(_controller!.pause());
      }
      if (!_loadingMore && _hasMore) unawaited(_loadMoreClips());
      if (mounted) setState(() => _showControls = false);
      return;
    }
    if (index == _activeIndex) return;
    _waitingAtEnd = false;
    setState(() {
      _activeIndex = index;
      _showControls = true;
    });
    unawaited(_initializeActiveClip());
    if (index >= _clips.length - 3) unawaited(_loadMoreClips());
  }

  void _togglePlay() {
    final controller = _controller;
    if (controller == null || !_isInitialized) return;
    if (controller.value.isPlaying) {
      unawaited(controller.pause());
      _hideTimer?.cancel();
      setState(() => _showControls = true);
    } else {
      unawaited(controller.play());
      setState(() => _showControls = true);
      _startHideTimer();
    }
  }

  Future<void> _likeActiveClip() async {
    if (_waitingAtEnd || _activeIndex >= _clips.length) return;
    final clip = _clips[_activeIndex];
    if (clip.isLiked || _likedClipIds.contains(clip.id)) {
      _showLikeAnimation();
      return;
    }

    _likedClipIds.add(clip.id);
    _showLikeAnimation();
    try {
      if (clip.id == widget.postId) {
        widget.onDoubleTapLike?.call();
      } else {
        await ApiService.toggleLike(clip.id);
      }
    } catch (error) {
      _likedClipIds.remove(clip.id);
      debugPrint('[FullscreenVideoFeed] No se pudo dar like: $error');
    }
  }

  void _showLikeAnimation() {
    _likedHeartTimer?.cancel();
    if (mounted) setState(() => _showLikedHeart = true);
    _likedHeartTimer = Timer(const Duration(milliseconds: 850), () {
      if (mounted) setState(() => _showLikedHeart = false);
    });
  }

  void _startHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && (_controller?.value.isPlaying ?? false)) {
        setState(() => _showControls = false);
      }
    });
  }

  void _close() => Navigator.of(context).pop(_originPosition);

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return duration.inHours > 0
        ? '${duration.inHours}:$minutes:$seconds'
        : '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return PopScope<Duration>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            PageView.builder(
              scrollDirection: Axis.vertical,
              onPageChanged: _onPageChanged,
              itemCount: _clips.length + (_hasMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index >= _clips.length) {
                  return ColoredBox(
                    color: Colors.black,
                    child: Center(
                      child: _loadFailed
                          ? FilledButton.icon(
                              onPressed: _loadMoreClips,
                              icon: const AdaptiveIcon(Icons.refresh_rounded),
                              label: const Text('Reintentar vídeos'),
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_loadingMore)
                                  const CircularProgressIndicator(
                                    color: AppTheme.primaryColor,
                                  )
                                else
                                  IconButton.filledTonal(
                                    onPressed: _loadMoreClips,
                                    icon: const AdaptiveIcon(Icons.expand_more_rounded),
                                    tooltip: 'Buscar más vídeos',
                                  ),
                                const SizedBox(height: 12),
                                Text(
                                  _loadingMore
                                      ? 'Buscando más vídeos…'
                                      : 'Desliza o pulsa para buscar más vídeos',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  );
                }
                if (index != _activeIndex ||
                    !_isInitialized ||
                    controller == null) {
                  return const ColoredBox(
                    color: Colors.black,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  );
                }
                return GestureDetector(
                  onTap: () {
                    setState(() => _showControls = !_showControls);
                    if (_showControls && controller.value.isPlaying) {
                      _startHideTimer();
                    }
                  },
                  onDoubleTap: () => unawaited(_likeActiveClip()),
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: controller.value.aspectRatio > 0
                          ? controller.value.aspectRatio
                          : 9 / 16,
                      child: VideoPlayer(controller),
                    ),
                  ),
                );
              },
            ),
            IgnorePointer(
              child: Center(
                child: AnimatedScale(
                  scale: _showLikedHeart ? 1 : 0.5,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutBack,
                  child: AnimatedOpacity(
                    opacity: _showLikedHeart ? 1 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: const AdaptiveIcon(
                      Icons.favorite_rounded,
                      color: Colors.white,
                      size: 104,
                      shadows: [Shadow(color: Colors.black54, blurRadius: 18)],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !_showControls,
                child: AnimatedOpacity(
                  opacity: _showControls ? 1 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.45),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.55),
                        ],
                        stops: const [0, 0.45, 1],
                      ),
                    ),
                    child: SafeArea(
                      child: Center(
                        child: IconButton(
                          iconSize: 70,
                          onPressed: _togglePlay,
                          icon: AdaptiveIcon(
                            controller?.value.isPlaying == true
                                ? Icons.pause_circle_filled_rounded
                                : Icons.play_circle_filled_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topLeft,
                child: IconButton(
                  tooltip: 'Volver',
                  onPressed: _close,
                  icon:
                      const AdaptiveIcon(Icons.arrow_back_rounded, color: Colors.white),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  tooltip: VideoAudioManager.isMuted
                      ? 'Activar sonido'
                      : 'Silenciar vídeo',
                  onPressed: VideoAudioManager.toggleMute,
                  icon: AdaptiveIcon(
                    VideoAudioManager.isMuted
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            if (controller != null && _isInitialized)
              SafeArea(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        VideoProgressIndicator(
                          controller,
                          allowScrubbing: true,
                          colors: const VideoProgressColors(
                            playedColor: AppTheme.primaryColor,
                            bufferedColor: Colors.white38,
                            backgroundColor: Colors.white24,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(_formatDuration(controller.value.position),
                                style: const TextStyle(color: Colors.white)),
                            Text(_formatDuration(controller.value.duration),
                                style: const TextStyle(color: Colors.white)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FullscreenVideoViewerState extends State<FullscreenVideoViewer> {
  late VideoPlayerController _controller;
  bool _isInitialized = false;
  bool _hasError = false;
  bool _showControls = true;
  Timer? _hideTimer;
  Timer? _controllerUiUpdateTimer;

  @override
  void initState() {
    super.initState();
    VideoAudioManager.isMutedNotifier.addListener(_onGlobalMuteChanged);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    _controller = VideoPlayerController.networkUrl(
      Uri.parse(UrlHelper.fixMediaUrl(widget.videoUrl)),
    );
    _controller.addListener(_onControllerChanged);
    unawaited(_initializeFullscreen());
  }

  Future<void> _initializeFullscreen() async {
    final controller = _controller;
    try {
      await controller.initialize();
      if (!mounted) return;
      if (!identical(_controller, controller)) return;
      await controller.seekTo(widget.initialPosition);
      await controller.setVolume(VideoAudioManager.isMuted ? 0.0 : 1.0);
      await controller.play();
      if (!mounted) return;
      if (!identical(_controller, controller)) return;
      setState(() {
        _isInitialized = true;
        _hasError = false;
      });
      _startHideTimer();
    } catch (e) {
      debugPrint('[Video] Fullscreen initialization failed: $e');
      if (mounted) setState(() => _hasError = true);
    }
  }

  Future<void> _retryFullscreen() async {
    final previous = _controller;
    previous.removeListener(_onControllerChanged);
    await previous.dispose();
    if (!mounted) return;
    _controller = VideoPlayerController.networkUrl(
      Uri.parse(UrlHelper.fixMediaUrl(widget.videoUrl)),
    )..addListener(_onControllerChanged);
    setState(() {
      _hasError = false;
      _isInitialized = false;
    });
    await _initializeFullscreen();
  }

  @override
  void dispose() {
    VideoAudioManager.isMutedNotifier.removeListener(_onGlobalMuteChanged);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _hideTimer?.cancel();
    _controllerUiUpdateTimer?.cancel();
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted || _controllerUiUpdateTimer?.isActive == true) return;
    _controllerUiUpdateTimer = Timer(const Duration(milliseconds: 200), () {
      _controllerUiUpdateTimer = null;
      if (mounted) setState(() {});
    });
  }

  void _onGlobalMuteChanged() {
    if (_isInitialized) {
      _controller.setVolume(VideoAudioManager.isMuted ? 0.0 : 1.0);
    }
    if (mounted) setState(() {});
  }

  void _startHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _controller.value.isPlaying) {
        setState(() => _showControls = false);
      }
    });
  }

  void _togglePlay() {
    if (!_isInitialized) return;
    if (_controller.value.isPlaying) {
      _controller.pause();
      _hideTimer?.cancel();
      setState(() => _showControls = true);
    } else {
      _controller.play();
      setState(() => _showControls = true);
      _startHideTimer();
    }
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (_isInitialized) {}
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: GestureDetector(
          onTap: () {
            setState(() => _showControls = !_showControls);
            if (_showControls && _controller.value.isPlaying) {
              _startHideTimer();
            }
          },
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (_isInitialized)
                Center(
                  child: AspectRatio(
                    aspectRatio: _controller.value.aspectRatio,
                    child: VideoPlayer(_controller),
                  ),
                )
              else if (_hasError)
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AdaptiveIcon(Icons.error_outline_rounded,
                          color: Colors.white70, size: 40),
                      const SizedBox(height: 12),
                      const Text('No se pudo cargar el vídeo',
                          style: TextStyle(color: Colors.white)),
                      TextButton(
                        onPressed: _retryFullscreen,
                        child: const Text('Reintentar'),
                      ),
                    ],
                  ),
                )
              else
                const Center(
                  child:
                      CircularProgressIndicator(color: AppTheme.primaryColor),
                ),
              AnimatedOpacity(
                opacity: _showControls ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 200),
                child: IgnorePointer(
                  ignoring: !_showControls,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.7),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.8),
                        ],
                        stops: const [0.0, 0.5, 1.0],
                      ),
                    ),
                    child: SafeArea(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                icon: const AdaptiveIcon(
                                    Icons.arrow_back_ios_new_rounded,
                                    color: Colors.white),
                                onPressed: () => Navigator.pop(
                                    context, _controller.value.position),
                              ),
                              const Spacer(),
                              IconButton(
                                icon: AdaptiveIcon(
                                  VideoAudioManager.isMuted
                                      ? Icons.volume_off_rounded
                                      : Icons.volume_up_rounded,
                                  color: Colors.white,
                                ),
                                onPressed: () => VideoAudioManager.toggleMute(),
                              ),
                              IconButton(
                                icon: const AdaptiveIcon(Icons.open_in_browser_rounded,
                                    color: Colors.white),
                                onPressed: () =>
                                    UrlHelper.openUrl(widget.videoUrl),
                              ),
                            ],
                          ),
                          Center(
                            child: IconButton(
                              iconSize: 64,
                              icon: AdaptiveIcon(
                                _controller.value.isPlaying
                                    ? Icons.pause_circle_filled_rounded
                                    : Icons.play_circle_filled_rounded,
                                color: Colors.white,
                              ),
                              onPressed: _togglePlay,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                VideoProgressIndicator(
                                  _controller,
                                  allowScrubbing: true,
                                  colors: VideoProgressColors(
                                    playedColor: AppTheme.primaryColor,
                                    bufferedColor:
                                        Colors.white.withValues(alpha: 0.3),
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.2),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      _formatDuration(
                                          _controller.value.position),
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      _formatDuration(
                                          _controller.value.duration),
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold),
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
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

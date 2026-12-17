import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../common/adaptive_icon.dart';
import '../../models/post/clip_model.dart';
import '../../services/media/clip_music_service.dart';
import '../../utils/url_helper.dart';

TextStyle clipTextStyle({
  required String font,
  required int color,
  required double size,
}) {
  final baseColor = Color(color);
  String? fontFamily;
  List<String>? fontFamilyFallback;
  FontWeight fontWeight = FontWeight.w800;
  FontStyle fontStyle = FontStyle.normal;
  double letterSpacing = 0;
  List<Shadow> shadows = const [
    Shadow(color: Colors.black87, blurRadius: 6, offset: Offset(0, 2)),
  ];

  if (font == 'italic') {
    fontFamily = 'cursive';
    fontFamilyFallback = const [
      'Snell Roundhand',
      'Bradley Hand',
      'Georgia',
      'serif',
    ];
    fontWeight = FontWeight.w600;
    fontStyle = FontStyle.italic;
    letterSpacing = 0.4;
  } else if (font == 'retro') {
    fontFamily = 'Courier';
    fontFamilyFallback = const ['Courier New', 'monospace'];
    fontWeight = FontWeight.w900;
    letterSpacing = 1.8;
    shadows = [
      const Shadow(color: Colors.black, blurRadius: 0, offset: Offset(3, 3)),
      Shadow(
        color: baseColor.withValues(alpha: 0.45),
        blurRadius: 8,
        offset: const Offset(0, 0),
      ),
    ];
  } else if (font == 'neon') {
    fontWeight = FontWeight.w700;
    letterSpacing = 1.4;
    shadows = [
      Shadow(color: baseColor, blurRadius: 10, offset: Offset.zero),
      Shadow(
        color: baseColor.withValues(alpha: 0.85),
        blurRadius: 24,
        offset: Offset.zero,
      ),
      const Shadow(color: Colors.black54, blurRadius: 4, offset: Offset(0, 2)),
    ];
  } else if (font == 'serif') {
    fontFamily = 'Georgia';
    fontFamilyFallback = const ['Times New Roman', 'serif'];
    fontWeight = FontWeight.w700;
    letterSpacing = 0.2;
  } else if (font == 'serif_italic') {
    fontFamily = 'Georgia';
    fontFamilyFallback = const ['Times New Roman', 'serif'];
    fontWeight = FontWeight.w600;
    fontStyle = FontStyle.italic;
    letterSpacing = 0.6;
  } else if (font == 'mono') {
    fontFamily = 'Courier New';
    fontFamilyFallback = const ['monospace'];
    fontWeight = FontWeight.w700;
    letterSpacing = 0.8;
  } else if (font == 'rounded') {
    fontWeight = FontWeight.w600;
    letterSpacing = 0.8;
  } else if (font == 'bold') {
    fontWeight = FontWeight.w900;
    letterSpacing = -0.5;
  } else if (font == 'poster' || font == 'condensed') {
    fontWeight = FontWeight.w800;
    letterSpacing = 3.0;
  } else if (font == 'outline') {
    fontWeight = FontWeight.w800;
    letterSpacing = 0.3;
    shadows = const [];
  }

  return TextStyle(
    color: baseColor,
    fontSize: size,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    height: 1.18,
    shadows: shadows,
  );
}

class ClipPlayer extends StatefulWidget {
  final String source;
  final bool local, active, forceContain, enableFramingGestures;
  final ClipEdit edit;
  final ClipText? hiddenText;
  final ValueChanged<Duration>? onDuration;
  final ValueChanged<Duration>? onPosition;
  final void Function(ClipText text, Offset position)? onTextMoved;
  final ValueChanged<ClipText>? onTextTap;
  final void Function(ClipText text, double size)? onTextResized;
  final void Function(double scale, double panX, double panY)? onFramingChanged;

  const ClipPlayer({
    super.key,
    required this.source,
    required this.edit,
    this.local = false,
    this.active = true,
    this.forceContain = false,
    this.enableFramingGestures = false,
    this.hiddenText,
    this.onDuration,
    this.onPosition,
    this.onTextMoved,
    this.onTextTap,
    this.onTextResized,
    this.onFramingChanged,
  });

  @override
  State<ClipPlayer> createState() => _ClipPlayerState();
}

class _ClipPlayerState extends State<ClipPlayer> with WidgetsBindingObserver {
  VideoPlayerController? _video, _audio;
  String? _error, _musicKey;
  bool _ready = false, _paused = false, _seeking = false, _foreground = true;
  int _audioGeneration = 0;
  int _lastStartMs = 0;
  int _lastEndMs = 0;
  double _gestureTextSize = 28;
  double _gestureScaleStart = 1.0;
  double _gesturePanXStart = 0.0;
  double _gesturePanYStart = 0.0;
  Offset _gestureFocalStart = Offset.zero;

  bool get _playing => widget.active && !_paused && _foreground;

  String _resolvedSource() {
    if (widget.local && !kIsWeb) return widget.source;
    final fixed = UrlHelper.fixMediaUrl(widget.source);
    return fixed.isNotEmpty ? fixed : widget.source;
  }

  @override
  void initState() {
    super.initState();
    _lastStartMs = widget.edit.startMs;
    _lastEndMs = widget.edit.endMs;
    WidgetsBinding.instance.addObserver(this);
    _initialize();
  }

  Future<void> _initialize() async {
    final resolved = _resolvedSource();
    if (resolved.isEmpty) {
      if (mounted) setState(() => _error = 'No se pudo reproducir el vídeo.');
      return;
    }
    final opts = VideoPlayerOptions(mixWithOthers: true);
    final controller = widget.local && !kIsWeb
        ? VideoPlayerController.file(File(resolved), videoPlayerOptions: opts)
        : VideoPlayerController.networkUrl(
            Uri.parse(resolved),
            videoPlayerOptions: opts,
          );
    _video = controller;
    try {
      await controller.initialize().timeout(const Duration(seconds: 25));
      if (!mounted) return;
      controller.addListener(_tick);
      if (widget.edit.startMs > 0) {
        await controller.seekTo(Duration(milliseconds: widget.edit.startMs));
      }
      setState(() => _ready = true);
      widget.onDuration?.call(controller.value.duration);
      _settings();
    } catch (e) {
      debugPrint('ClipPlayer video init error ($resolved): $e');
      if (mounted) setState(() => _error = 'No se pudo reproducir el vídeo.');
    }
  }

  Future<void> _loadAudio(String? id, String? previewUrl) async {
    final generation = ++_audioGeneration;
    final previous = _audio;
    _audio = null;
    await previous?.dispose();
    if (id == null || id.isEmpty) return;
    VideoPlayerController? controller;
    try {
      final uri = await ClipMusicService.resolve(id, previewUrl: previewUrl);
      if (!mounted || generation != _audioGeneration) return;
      controller = VideoPlayerController.networkUrl(
        uri,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      await controller.initialize().timeout(const Duration(seconds: 20));
      if (!mounted || generation != _audioGeneration) {
        await controller.dispose();
        return;
      }
      _audio = controller;
      await controller.setLooping(true);
      await controller.setVolume(widget.edit.musicVolume);
      await controller.setPlaybackSpeed(widget.edit.speed);
      await controller.seekTo(_audioPosition(controller));
      if (_playing) await controller.play();
    } catch (e) {
      debugPrint('ClipPlayer audio init error ($id): $e');
      await controller?.dispose();
      if (mounted && generation == _audioGeneration) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
            content: Text(
                'No se pudo cargar la música. Puedes elegir otra canción.')));
      }
    }
  }

  Duration _audioPosition([VideoPlayerController? audioCtrl]) {
    final ctrl = audioCtrl ?? _audio;
    final videoOffset =
        ((_video?.value.position.inMilliseconds ?? widget.edit.startMs) -
                widget.edit.startMs)
            .clamp(0, 3600000);
    var targetMs = widget.edit.musicOffsetMs + videoOffset;
    final audioDurMs = ctrl?.value.duration.inMilliseconds ?? 0;
    if (audioDurMs > 500) {
      targetMs = targetMs % audioDurMs;
    }
    return Duration(milliseconds: targetMs < 0 ? 0 : targetMs);
  }

  void _settings() {
    final controller = _video;
    if (!_ready || controller == null) return;
    unawaited(controller.setVolume(widget.edit.originalVolume));
    unawaited(controller.setPlaybackSpeed(widget.edit.speed));

    if (widget.edit.startMs != _lastStartMs) {
      _lastStartMs = widget.edit.startMs;
      unawaited(controller.seekTo(Duration(milliseconds: _lastStartMs)));
    } else if (widget.edit.endMs != _lastEndMs && widget.edit.endMs > 0) {
      _lastEndMs = widget.edit.endMs;
      final previewEnd = (widget.edit.endMs - 250)
          .clamp(widget.edit.startMs, widget.edit.endMs);
      unawaited(controller.seekTo(Duration(milliseconds: previewEnd)));
    }

    final nextKey = '${widget.edit.musicId ?? ''}|${widget.edit.musicUrl ?? ''}';
    if (_musicKey != nextKey) {
      _musicKey = nextKey;
      unawaited(_loadAudio(widget.edit.musicId, widget.edit.musicUrl));
    }

    final audio = _audio;
    if (audio != null && audio.value.isInitialized) {
      unawaited(audio.setVolume(widget.edit.musicVolume));
      unawaited(audio.setPlaybackSpeed(widget.edit.speed));
    }
    _playPause();
  }

  void _playPause() {
    if (!_ready) return;
    if (_playing) {
      unawaited(_video!.play());
      unawaited(_audio?.play());
    } else {
      unawaited(_video!.pause());
      unawaited(_audio?.pause());
    }
  }

  void _tick() {
    final video = _video;
    if (video == null) return;
    final value = video.value;
    widget.onPosition?.call(value.position);
    if (_seeking || !_playing) return;
    final end = widget.edit.endMs > 0
        ? widget.edit.endMs
        : value.duration.inMilliseconds;
    if (end > 0 &&
        (value.position.inMilliseconds >= end ||
            value.position.inMilliseconds < widget.edit.startMs - 120)) {
      _seeking = true;
      unawaited(() async {
        try {
          await _video?.seekTo(Duration(milliseconds: widget.edit.startMs));
          final audio = _audio;
          if (audio != null && audio.value.isInitialized) {
            final dur = audio.value.duration.inMilliseconds;
            final offset = dur > 500
                ? (widget.edit.musicOffsetMs % dur)
                : widget.edit.musicOffsetMs;
            await audio.seekTo(Duration(milliseconds: offset));
          }
          if (mounted && _playing) {
            await _video?.play();
            await _audio?.play();
          }
        } finally {
          _seeking = false;
        }
      }());
    }
  }

  @override
  void didUpdateWidget(covariant ClipPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.edit.musicOffsetMs != widget.edit.musicOffsetMs) {
      final audio = _audio;
      if (audio != null && audio.value.isInitialized) {
        unawaited(audio.seekTo(_audioPosition(audio)));
      }
    }
    _settings();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _playPause();
  }

  @override
  void dispose() {
    _audioGeneration++;
    WidgetsBinding.instance.removeObserver(this);
    _video?.removeListener(_tick);
    _video?.dispose();
    _audio?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AdaptiveIcon(
                Icons.videocam_off_outlined,
                color: Colors.white54,
                size: 40,
              ),
              const SizedBox(height: 10),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
            ],
          ),
        ),
      );
    }
    if (!_ready) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF10D466)),
      );
    }

    return LayoutBuilder(builder: (context, box) {
      final useContain = widget.forceContain || !widget.edit.cover;
      final effectiveScale =
          widget.forceContain ? 1.0 : widget.edit.scale.clamp(0.5, 4.0);
      final effectivePanX =
          widget.forceContain ? 0.0 : widget.edit.panX.clamp(-1.0, 1.0);
      final effectivePanY =
          widget.forceContain ? 0.0 : widget.edit.panY.clamp(-1.0, 1.0);
      final videoSize = _video!.value.size;
      final safeW = videoSize.width > 0 ? videoSize.width : 1080.0;
      final safeH = videoSize.height > 0 ? videoSize.height : 1920.0;

      Widget videoVisual = ClipRect(
        child: Transform.translate(
          offset: Offset(
            effectivePanX * box.maxWidth * 0.5,
            effectivePanY * box.maxHeight * 0.5,
          ),
          child: Transform.scale(
            scale: effectiveScale,
            child: FittedBox(
              fit: useContain ? BoxFit.contain : BoxFit.cover,
              child: SizedBox(
                width: safeW,
                height: safeH,
                child: VideoPlayer(_video!),
              ),
            ),
          ),
        ),
      );

      if (widget.enableFramingGestures && widget.onFramingChanged != null) {
        videoVisual = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: (details) {
            _gestureScaleStart = widget.edit.scale;
            _gesturePanXStart = widget.edit.panX;
            _gesturePanYStart = widget.edit.panY;
            _gestureFocalStart = details.focalPoint;
          },
          onScaleUpdate: (details) {
            final nextScale =
                (_gestureScaleStart * details.scale).clamp(0.5, 4.0);
            final delta = details.focalPoint - _gestureFocalStart;
            final dx = box.maxWidth > 0 ? delta.dx / (box.maxWidth * 0.5) : 0.0;
            final dy =
                box.maxHeight > 0 ? delta.dy / (box.maxHeight * 0.5) : 0.0;
            final nextPanX = (_gesturePanXStart + dx).clamp(-1.0, 1.0);
            final nextPanY = (_gesturePanYStart + dy).clamp(-1.0, 1.0);
            widget.onFramingChanged!(nextScale, nextPanX, nextPanY);
          },
          child: videoVisual,
        );
      } else {
        videoVisual = Semantics(
          button: true,
          label: _paused ? 'Reproducir clip' : 'Pausar clip',
          child: GestureDetector(
            onTap: () {
              setState(() => _paused = !_paused);
              _playPause();
            },
            child: videoVisual,
          ),
        );
      }

      return Stack(fit: StackFit.expand, children: [
        videoVisual,
        if (_paused && !widget.enableFramingGestures)
          const IgnorePointer(
            child: Center(
              child: AdaptiveIcon(
                Icons.play_arrow_rounded,
                color: Colors.white70,
                size: 72,
              ),
            ),
          ),
        ...widget.edit.texts
            .where((text) => !identical(text, widget.hiddenText))
            .map((text) => Positioned(
                  left: text.x * box.maxWidth,
                  top: text.y * box.maxHeight,
                  child: FractionalTranslation(
                    translation: const Offset(-.5, -.5),
                    child: GestureDetector(
                      onTap: widget.onTextTap == null
                          ? null
                          : () => widget.onTextTap!(text),
                      onScaleStart: widget.onTextMoved == null
                          ? null
                          : (_) => _gestureTextSize = text.size,
                      onScaleUpdate: widget.onTextMoved == null
                          ? null
                          : (details) {
                              widget.onTextMoved!(
                                text,
                                Offset(
                                  (text.x +
                                          details.focalPointDelta.dx /
                                              box.maxWidth)
                                      .clamp(.05, .95),
                                  (text.y +
                                          details.focalPointDelta.dy /
                                              box.maxHeight)
                                      .clamp(.05, .95),
                                ),
                              );
                              if (details.pointerCount > 1) {
                                widget.onTextResized?.call(
                                  text,
                                  (_gestureTextSize * details.scale)
                                      .clamp(12.0, 64.0),
                                );
                              }
                            },
                      child: ConstrainedBox(
                        constraints:
                            BoxConstraints(maxWidth: box.maxWidth * .9),
                        child: Container(
                          padding: text.font == 'outline'
                              ? const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6)
                              : EdgeInsets.zero,
                          decoration: text.font == 'outline'
                              ? BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(10),
                                )
                              : null,
                          child: Text(
                            text.text,
                            textAlign: TextAlign.center,
                            style: clipTextStyle(
                              font: text.font,
                              color: text.color,
                              size: text.size,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                )),
      ]);
    });
  }
}

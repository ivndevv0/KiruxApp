import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../common/adaptive_icon.dart';
import 'package:video_player/video_player.dart';
import '../../models/post/clip_model.dart';
import '../../services/media/clip_music_service.dart';

class ClipPlayer extends StatefulWidget {
  final String source;
  final bool local, active;
  final ClipEdit edit;
  final ValueChanged<Duration>? onDuration;
  final void Function(ClipText text, Offset position)? onTextMoved;
  final ValueChanged<ClipText>? onTextTap;
  final void Function(ClipText text, double size)? onTextResized;
  const ClipPlayer(
      {super.key,
      required this.source,
      required this.edit,
      this.local = false,
      this.active = true,
      this.onDuration,
      this.onTextMoved,
      this.onTextTap,
      this.onTextResized});
  @override
  State<ClipPlayer> createState() => _ClipPlayerState();
}

class _ClipPlayerState extends State<ClipPlayer> with WidgetsBindingObserver {
  VideoPlayerController? _video, _audio;
  String? _error, _musicId;
  bool _ready = false, _paused = false, _seeking = false, _foreground = true;
  int _audioGeneration = 0;
  double _gestureTextSize = 28;
  bool get _playing => widget.active && !_paused && _foreground;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initialize();
  }

  Future<void> _initialize() async {
    final controller = widget.local && !kIsWeb
        ? VideoPlayerController.file(File(widget.source))
        : VideoPlayerController.networkUrl(Uri.parse(widget.source));
    _video = controller;
    try {
      await controller.initialize().timeout(const Duration(seconds: 25));
      if (!mounted) return;
      controller.addListener(_tick);
      await controller.seekTo(Duration(milliseconds: widget.edit.startMs));
      setState(() => _ready = true);
      widget.onDuration?.call(controller.value.duration);
      _settings();
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo reproducir el vídeo.');
    }
  }

  Future<void> _loadAudio(String? id) async {
    final generation = ++_audioGeneration;
    final previous = _audio;
    _audio = null;
    await previous?.dispose();
    if (id == null) return;
    VideoPlayerController? controller;
    try {
      final uri = await ClipMusicService.resolve(id);
      if (!mounted || generation != _audioGeneration) return;
      controller = VideoPlayerController.networkUrl(uri);
      await controller.initialize().timeout(const Duration(seconds: 20));
      if (!mounted || generation != _audioGeneration) {
        await controller.dispose();
        return;
      }
      _audio = controller;
      await controller.setLooping(true);
      await controller.setVolume(widget.edit.musicVolume);
      await controller.setPlaybackSpeed(widget.edit.speed);
      await controller.seekTo(_audioPosition());
      if (_playing) await controller.play();
    } catch (_) {
      await controller?.dispose();
      if (mounted && generation == _audioGeneration) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
            content: Text(
                'No se pudo cargar la música. Puedes elegir otra canción.')));
      }
    }
  }

  Duration _audioPosition() => Duration(
      milliseconds: widget.edit.musicOffsetMs +
          ((_video?.value.position.inMilliseconds ?? widget.edit.startMs) -
                  widget.edit.startMs)
              .clamp(0, 3600000));

  void _settings() {
    final controller = _video;
    if (!_ready || controller == null) return;
    unawaited(controller.setVolume(widget.edit.originalVolume));
    unawaited(controller.setPlaybackSpeed(widget.edit.speed));
    if (_musicId != widget.edit.musicId) {
      _musicId = widget.edit.musicId;
      unawaited(_loadAudio(_musicId));
    }
    final audio = _audio;
    if (audio != null) {
      unawaited(audio.setVolume(widget.edit.musicVolume));
      unawaited(audio.setPlaybackSpeed(widget.edit.speed));
      unawaited(audio.seekTo(_audioPosition()));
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
    final value = _video!.value;
    if (_seeking || !_playing) return;
    final end = widget.edit.endMs > 0
        ? widget.edit.endMs
        : value.duration.inMilliseconds;
    if (value.position.inMilliseconds >= end ||
        value.position.inMilliseconds < widget.edit.startMs) {
      _seeking = true;
      unawaited(() async {
        try {
          await _video?.seekTo(Duration(milliseconds: widget.edit.startMs));
          await _audio
              ?.seekTo(Duration(milliseconds: widget.edit.musicOffsetMs));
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
    if (_error != null)
      return Center(
          child: Text(_error!, style: const TextStyle(color: Colors.white)));
    if (!_ready) return const Center(child: CircularProgressIndicator());
    return LayoutBuilder(
        builder: (context, box) => Stack(fit: StackFit.expand, children: [
              Semantics(
                  button: true,
                  label: _paused ? 'Reproducir clip' : 'Pausar clip',
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _paused = !_paused);
                      _playPause();
                    },
                    child: ClipRect(
                        child: FittedBox(
                            fit: widget.edit.cover
                                ? BoxFit.cover
                                : BoxFit.contain,
                            child: SizedBox(
                                width: _video!.value.size.width,
                                height: _video!.value.size.height,
                                child: VideoPlayer(_video!)))),
                  )),
              if (_paused)
                const IgnorePointer(
                    child: Center(
                        child: AdaptiveIcon(Icons.play_arrow_rounded,
                            color: Colors.white70, size: 72))),
              ...widget.edit.texts.map((text) => Positioned(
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
                                            .clamp(.05, .95)));
                                if (details.pointerCount > 1)
                                  widget.onTextResized?.call(
                                      text,
                                      (_gestureTextSize * details.scale)
                                          .clamp(12.0, 64.0));
                              },
                        child: ConstrainedBox(
                            constraints:
                                BoxConstraints(maxWidth: box.maxWidth * .9),
                            child: Text(text.text,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: Color(text.color),
                                    fontSize: text.size,
                                    fontWeight: FontWeight.w800,
                                    shadows: const [
                                      Shadow(
                                          color: Colors.black87,
                                          blurRadius: 5,
                                          offset: Offset(0, 2))
                                    ]))),
                      )))),
            ]));
  }
}

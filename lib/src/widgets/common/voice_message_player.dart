import 'dart:async';
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:video_player/video_player.dart';

class VoiceMessagePlayer extends StatefulWidget {
  final String audioUrl;
  final int durationSeconds;
  final bool isMine;
  final Color primaryColor;
  final Color textColor;
  final Map<String, String>? httpHeaders;

  const VoiceMessagePlayer({
    super.key,
    required this.audioUrl,
    this.durationSeconds = 0,
    required this.isMine,
    required this.primaryColor,
    required this.textColor,
    this.httpHeaders,
  });

  @override
  State<VoiceMessagePlayer> createState() => _VoiceMessagePlayerState();
}

class _VoiceMessagePlayerState extends State<VoiceMessagePlayer> {
  VideoPlayerController? _controller;
  bool _isInitializing = false;
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration _totalDuration = Duration.zero;

  @override
  void initState() {
    super.initState();
    if (widget.durationSeconds > 0) {
      _totalDuration = Duration(seconds: widget.durationSeconds);
    }
  }

  Future<void> _initAndToggle() async {
    if (_controller == null) {
      setState(() => _isInitializing = true);
      try {
        final uri = Uri.parse(widget.audioUrl);
        final ctrl = VideoPlayerController.networkUrl(
          uri,
          httpHeaders: widget.httpHeaders ?? const <String, String>{},
        );
        await ctrl.initialize();
        ctrl.addListener(_onControllerUpdate);
        if (mounted) {
          setState(() {
            _controller = ctrl;
            _totalDuration = ctrl.value.duration;
            _isInitializing = false;
          });
          await ctrl.play();
        }
      } catch (e) {
        if (mounted) {
          setState(() => _isInitializing = false);
        }
      }
    } else {
      if (_controller!.value.isPlaying) {
        await _controller!.pause();
      } else {
        if (_position >= _totalDuration && _totalDuration > Duration.zero) {
          await _controller!.seekTo(Duration.zero);
        }
        await _controller!.play();
      }
    }
  }

  void _onControllerUpdate() {
    if (!mounted || _controller == null) return;
    final val = _controller!.value;
    final isPlaying = val.isPlaying;
    final pos = val.position;
    final dur = val.duration;

    if (isPlaying != _isPlaying || pos != _position || dur != _totalDuration) {
      setState(() {
        _isPlaying = isPlaying;
        _position = pos;
        if (dur > Duration.zero) _totalDuration = dur;
      });
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onControllerUpdate);
    _controller?.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(1, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_totalDuration.inMilliseconds > 0)
        ? (_position.inMilliseconds / _totalDuration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      constraints: const BoxConstraints(minWidth: 190, maxWidth: 260),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: _isInitializing ? null : _initAndToggle,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: widget.isMine ? Colors.white24 : widget.primaryColor.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: _isInitializing
                  ? const Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      ),
                    )
                  : AdaptiveIcon(
                      _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: widget.isMine ? Colors.white : widget.primaryColor,
                      size: 24,
                    ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor: widget.textColor.withValues(alpha: 0.2),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      widget.isMine ? Colors.white : widget.primaryColor,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatDuration(_isPlaying ? _position : _totalDuration),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: widget.textColor.withValues(alpha: 0.8),
                      ),
                    ),
                    AdaptiveIcon(
                      Icons.mic_rounded,
                      size: 13,
                      color: widget.textColor.withValues(alpha: 0.6),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

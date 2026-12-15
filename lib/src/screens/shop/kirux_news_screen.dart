import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:video_player/video_player.dart';

import '../../services/system/managed_media_service.dart';
import '../../theme/app_theme.dart';

class KiruxNewsScreen extends StatefulWidget {
  const KiruxNewsScreen({super.key});

  @override
  State<KiruxNewsScreen> createState() => _KiruxNewsScreenState();
}

class _KiruxNewsScreenState extends State<KiruxNewsScreen> {
  VideoPlayerController? _controller;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    await ManagedMediaService.initialize();
    final remoteUrl = ManagedMediaService.urlFor('store_news');
    final candidates = <VideoPlayerController>[
      if (remoteUrl != null)
        VideoPlayerController.networkUrl(Uri.parse(remoteUrl)),
      VideoPlayerController.asset('assets/videos/novedades_esmeraldas.mp4'),
    ];

    for (final candidate in candidates) {
      try {
        await candidate.initialize().timeout(const Duration(seconds: 20));
        if (!mounted) {
          await candidate.dispose();
          return;
        }
        setState(() {
          _controller = candidate;
          _loading = false;
          _failed = false;
        });
        await candidate.play();
        return;
      } catch (_) {
        await candidate.dispose();
      }
    }
    if (mounted)
      setState(() {
        _loading = false;
        _failed = true;
      });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final controller = _controller;
    final initialized = controller?.value.isInitialized ?? false;
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        title: const Text('Novedades en Kirux'),
        backgroundColor: colors.surface,
        foregroundColor: colors.text,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: AspectRatio(
              aspectRatio: initialized ? controller!.value.aspectRatio : 9 / 16,
              child: ColoredBox(
                color: const Color(0xFF07130E),
                child: _failed
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AdaptiveIcon(Icons.movie_outlined,
                                size: 48, color: colors.primary),
                            const SizedBox(height: 10),
                            Text('No se pudo abrir el vídeo.',
                                style: TextStyle(color: colors.text)),
                          ],
                        ),
                      )
                    : initialized && controller != null
                        ? Stack(
                            alignment: Alignment.center,
                            children: [
                              VideoPlayer(controller),
                              if (!controller.value.isPlaying)
                                IconButton.filled(
                                  tooltip: 'Reproducir novedades',
                                  onPressed: controller.play,
                                  icon: const AdaptiveIcon(Icons.play_arrow_rounded),
                                  iconSize: 42,
                                ),
                              Positioned(
                                left: 8,
                                right: 8,
                                bottom: 4,
                                child: VideoProgressIndicator(
                                  controller,
                                  allowScrubbing: true,
                                  colors: VideoProgressColors(
                                    playedColor: colors.primary,
                                    bufferedColor: Colors.white38,
                                    backgroundColor: Colors.white24,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Center(
                            child: CircularProgressIndicator(
                                color: colors.primary),
                          ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text('Personaliza tu perfil con Esmeraldas',
              style: TextStyle(
                  color: colors.text,
                  fontSize: 19,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 7),
          Text(
            'Podrás elegir marcos, diseños, efectos, pegatinas y fuentes. También podrás activar tres días de suscripción. Conseguir Esmeraldas llegará próximamente.',
            style: TextStyle(color: colors.subtext, height: 1.45),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const AdaptiveIcon(Icons.diamond_rounded),
            label: const Text('Ver la tienda'),
            style: FilledButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.onPrimary,
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ],
      ),
    );
  }
}

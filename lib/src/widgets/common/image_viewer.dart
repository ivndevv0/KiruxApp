import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../theme/app_theme.dart';
import '../../services/system/performance_service.dart';
import '../../services/api/api_service.dart';

class ImageViewerScreen extends StatefulWidget {
  final String imageUrl;
  final String? postId;
  final bool isLiked;
  final int likeCount;
  final int commentCount;
  final FutureOr<void> Function()? onLike;
  final VoidCallback? onComment;
  final Future<bool> Function()? onBookmarkToggle;
  final VoidCallback? onShare;

  const ImageViewerScreen({
    super.key,
    required this.imageUrl,
    this.postId,
    this.isLiked = false,
    this.likeCount = 0,
    this.commentCount = 0,
    this.onLike,
    this.onComment,
    this.onBookmarkToggle,
    this.onShare,
  });

  @override
  State<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends State<ImageViewerScreen>
    with SingleTickerProviderStateMixin {
  bool _isDownloading = false;
  double _downloadProgress = 0;
  final TransformationController _transformController =
      TransformationController();
  TapDownDetails? _doubleTapDetails;
  late final AnimationController _zoomCtrl;
  Animation<Matrix4>? _zoomAnimation;
  late bool _isLiked;
  late int _likeCount;
  bool _isBookmarked = false;
  bool _bookmarkPending = false;
  bool _likePending = false;
  double _scale = 1;

  @override
  void initState() {
    super.initState();
    _isLiked = widget.isLiked;
    _likeCount = widget.likeCount;
    if (widget.postId != null) unawaited(_loadBookmark());
    final dur = PerformanceService.instance.animNormal;
    _zoomCtrl = AnimationController(
      vsync: this,
      duration: dur == Duration.zero ? const Duration(milliseconds: 1) : dur,
    )..addListener(() {
        if (_zoomAnimation != null) {
          _transformController.value = _zoomAnimation!.value;
          final nextScale = _transformController.value.getMaxScaleOnAxis();
          if (mounted && (nextScale - _scale).abs() > 0.03) {
            setState(() => _scale = nextScale);
          }
        }
      });
  }

  Future<void> _loadBookmark() async {
    final saved = await ApiService.isBookmarked(widget.postId!);
    if (mounted) setState(() => _isBookmarked = saved);
  }

  Future<void> _toggleLike() async {
    if (_likePending || widget.onLike == null) return;
    setState(() {
      _likePending = true;
      _isLiked = !_isLiked;
      _likeCount =
          _isLiked ? _likeCount + 1 : (_likeCount > 0 ? _likeCount - 1 : 0);
    });
    try {
      await widget.onLike!();
    } finally {
      if (mounted) setState(() => _likePending = false);
    }
  }

  Future<void> _toggleBookmark() async {
    if (_bookmarkPending || widget.postId == null) return;
    setState(() => _bookmarkPending = true);
    final previous = _isBookmarked;
    setState(() => _isBookmarked = !previous);
    try {
      final callback = widget.onBookmarkToggle;
      final saved = callback != null
          ? await callback()
          : await ApiService.toggleBookmark(widget.postId!);
      if (mounted) setState(() => _isBookmarked = saved);
    } catch (_) {
      if (mounted) setState(() => _isBookmarked = previous);
    } finally {
      if (mounted) setState(() => _bookmarkPending = false);
    }
  }

  void _onInteractionUpdate(ScaleUpdateDetails _) {
    final nextScale = _transformController.value.getMaxScaleOnAxis();
    if ((nextScale - _scale).abs() > 0.03 && mounted) {
      setState(() => _scale = nextScale);
    }
  }

  @override
  void dispose() {
    _zoomCtrl.dispose();
    _transformController.dispose();
    super.dispose();
  }

  void _handleDoubleTapDown(TapDownDetails details) {
    _doubleTapDetails = details;
  }

  void _handleDoubleTap() {
    final currentScale = _transformController.value.getMaxScaleOnAxis();
    final endMatrix = currentScale > 1.2
        ? Matrix4.identity()
        : _matrixAtScale(
            2.5,
            _doubleTapDetails?.localPosition ??
                Offset(MediaQuery.sizeOf(context).width / 2,
                    MediaQuery.sizeOf(context).height / 2),
          );

    _zoomAnimation = Matrix4Tween(
      begin: _transformController.value,
      end: endMatrix,
    ).animate(CurvedAnimation(parent: _zoomCtrl, curve: Curves.easeOutCubic));

    _zoomCtrl
      ..reset()
      ..forward();
  }

  Matrix4 _matrixAtScale(double scale, Offset focalPoint) {
    final x = -focalPoint.dx * (scale - 1);
    final y = -focalPoint.dy * (scale - 1);
    return Matrix4.identity()
      ..multiply(Matrix4.translationValues(x, y, 0))
      ..multiply(Matrix4.diagonal3Values(scale, scale, 1));
  }

  void _resetZoom() {
    _zoomAnimation = Matrix4Tween(
      begin: _transformController.value,
      end: Matrix4.identity(),
    ).animate(CurvedAnimation(parent: _zoomCtrl, curve: Curves.easeOutCubic));
    _zoomCtrl
      ..reset()
      ..forward();
  }

  void _openComments() {
    final callback = widget.onComment;
    Navigator.of(context).pop();
    if (callback != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => callback());
    }
  }

  Future<bool> _ensureStoragePermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return true;
    if (await Permission.photos.isGranted ||
        await Permission.storage.isGranted) {
      return true;
    }
    final photos = await Permission.photos.request();
    if (photos.isGranted) return true;
    final storage = await Permission.storage.request();
    return storage.isGranted;
  }

  Future<void> _downloadImage() async {
    if (_isDownloading) return;

    if (kIsWeb) {
      final uri = Uri.parse(widget.imageUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }

    final allowed = await _ensureStoragePermission();
    if (!allowed) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Permiso de almacenamiento necesario para descargar'),
          backgroundColor: AppTheme.errorColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isDownloading = true;
      _downloadProgress = 0;
    });

    try {
      final dio = Dio();
      String? dirPath;
      if (defaultTargetPlatform == TargetPlatform.android) {
        dirPath = '/storage/emulated/0/Pictures/Kirux';
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        final dir = await getApplicationDocumentsDirectory();
        dirPath = dir.path;
      } else {
        final dir = await getDownloadsDirectory() ??
            await getApplicationDocumentsDirectory();
        dirPath = dir.path;
      }

      final filename = 'kirux_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final filePath = '$dirPath/$filename';

      await dio.download(
        widget.imageUrl,
        filePath,
        onReceiveProgress: (received, total) {
          if (total > 0 && mounted) {
            setState(() => _downloadProgress = received / total);
          }
        },
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const AdaptiveIcon(Icons.check_circle_rounded,
                  color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  defaultTargetPlatform == TargetPlatform.android
                      ? 'Imagen guardada en Pictures/Kirux'
                      : 'Imagen descargada correctamente',
                ),
              ),
            ],
          ),
          backgroundColor: AppTheme.primaryColor,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al descargar: $e'),
          backgroundColor: AppTheme.errorColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final showPostActions = widget.postId != null && _scale <= 1.03;
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.55),
        elevation: 0,
        leading: IconButton(
          icon: const AdaptiveIcon(Icons.close_rounded, color: Colors.white, size: 28),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _isDownloading
                ? SizedBox(
                    width: 36,
                    height: 36,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: CircularProgressIndicator(
                        value: _downloadProgress > 0 ? _downloadProgress : null,
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    ),
                  )
                : IconButton(
                    icon: const AdaptiveIcon(
                      Icons.file_download_outlined,
                      color: Colors.white,
                      size: 26,
                    ),
                    tooltip: 'Descargar imagen',
                    onPressed: _downloadImage,
                  ),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onDoubleTapDown: _handleDoubleTapDown,
            onDoubleTap: _handleDoubleTap,
            child: Center(
              child: InteractiveViewer(
                transformationController: _transformController,
                minScale: 1.0,
                maxScale: 6.0,
                panEnabled: true,
                scaleEnabled: true,
                onInteractionUpdate: _onInteractionUpdate,
                boundaryMargin: const EdgeInsets.all(120),
                clipBehavior: Clip.none,
                child: Hero(
                  tag: widget.imageUrl,
                  child: Image.network(
                    widget.imageUrl,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Center(
                        child: CircularProgressIndicator(
                          value: loadingProgress.expectedTotalBytes != null
                              ? loadingProgress.cumulativeBytesLoaded /
                                  loadingProgress.expectedTotalBytes!
                              : null,
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      );
                    },
                    errorBuilder: (_, __, ___) => const Center(
                      child: AdaptiveIcon(Icons.broken_image_rounded,
                          color: Colors.white54, size: 64),
                    ),
                    frameBuilder:
                        (context, child, frame, wasSynchronouslyLoaded) {
                      if (wasSynchronouslyLoaded || frame != null) {
                        final perf = PerformanceService.instance;
                        if (!perf.enableImageFade) return child;
                        return AnimatedOpacity(
                          opacity: frame != null ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 180),
                          child: child,
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
            ),
          ),
          if (_scale > 1.03)
            Positioned(
              right: 16,
              bottom: MediaQuery.paddingOf(context).bottom + 20,
              child: _viewerButton(
                icon: Icons.zoom_out_map_rounded,
                tooltip: 'Restablecer zoom',
                onPressed: _resetZoom,
              ),
            ),
          if (widget.postId != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: MediaQuery.paddingOf(context).bottom + 18,
              child: IgnorePointer(
                ignoring: !showPostActions,
                child: AnimatedOpacity(
                  opacity: showPostActions ? 1 : 0,
                  duration: const Duration(milliseconds: 140),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _viewerAction(
                          icon: _isLiked
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          label: AppTheme.formatCount(_likeCount),
                          color:
                              _isLiked ? const Color(0xFFFF477E) : Colors.white,
                          onPressed: _likePending ? null : _toggleLike,
                        ),
                        _viewerAction(
                          icon: Icons.mode_comment_outlined,
                          label: AppTheme.formatCount(widget.commentCount),
                          onPressed:
                              widget.onComment == null ? null : _openComments,
                        ),
                        _viewerAction(
                          icon: _isBookmarked
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          label: '',
                          color: _isBookmarked
                              ? const Color(0xFF43D98B)
                              : Colors.white,
                          onPressed: _bookmarkPending ? null : _toggleBookmark,
                        ),
                        _viewerAction(
                          icon: Icons.share_outlined,
                          label: '',
                          onPressed: widget.onShare,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _viewerButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) =>
      DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.4),
          shape: BoxShape.circle,
        ),
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          icon: AdaptiveIcon(icon, color: Colors.white),
        ),
      );

  Widget _viewerAction({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    Color color = Colors.white,
  }) =>
      IconButton(
        tooltip: label.isEmpty ? null : label,
        onPressed: onPressed,
        icon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AdaptiveIcon(icon, color: color, size: 22),
            if (label.isNotEmpty) ...[
              const SizedBox(width: 5),
              Text(label,
                  style: TextStyle(
                      color: color, fontSize: 12, fontWeight: FontWeight.w700)),
            ],
          ],
        ),
      );
}

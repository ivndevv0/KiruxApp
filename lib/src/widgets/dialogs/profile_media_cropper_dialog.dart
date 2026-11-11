import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../../theme/app_theme.dart';

class ProfileMediaCropperDialog extends StatefulWidget {
  final Uint8List imageBytes;
  final bool isAvatar;

  const ProfileMediaCropperDialog({
    super.key,
    required this.imageBytes,
    required this.isAvatar,
  });

  static Future<Uint8List?> show(
    BuildContext context, {
    required Uint8List imageBytes,
    required bool isAvatar,
  }) {
    return showDialog<Uint8List>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => ProfileMediaCropperDialog(
        imageBytes: imageBytes,
        isAvatar: isAvatar,
      ),
    );
  }

  @override
  State<ProfileMediaCropperDialog> createState() =>
      _ProfileMediaCropperDialogState();
}

class _ProfileMediaCropperDialogState extends State<ProfileMediaCropperDialog> {
  final GlobalKey _cropAreaKey = GlobalKey();
  final TransformationController _controller = TransformationController();
  double _scale = 1.0;
  bool _isProcessing = false;

  Future<void> _applyCrop() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);
    HapticFeedback.mediumImpact();

    try {
      await Future.delayed(const Duration(milliseconds: 50));
      final boundary = _cropAreaKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        if (mounted) Navigator.pop(context, widget.imageBytes);
        return;
      }

      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData != null) {
        final resultBytes = byteData.buffer.asUint8List(
          byteData.offsetInBytes,
          byteData.lengthInBytes,
        );
        if (mounted) Navigator.pop(context, resultBytes);
      } else {
        if (mounted) Navigator.pop(context, widget.imageBytes);
      }
    } catch (e) {
      if (mounted) Navigator.pop(context, widget.imageBytes);
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _resetZoom() {
    _controller.value = Matrix4.identity();
    setState(() => _scale = 1.0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final size = MediaQuery.of(context).size;
    final isAvatar = widget.isAvatar;

    final cropWidth = size.width * 0.85;
    final cropHeight = isAvatar ? cropWidth : cropWidth / 2.8;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        decoration: BoxDecoration(
          color: colors.cardElevated,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: colors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.5),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  isAvatar
                      ? Icons.account_circle_outlined
                      : Icons.panorama_outlined,
                  color: colors.primary,
                  size: 24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isAvatar
                        ? 'Ajustar Foto de Perfil'
                        : 'Ajustar Banner de Portada',
                    style: TextStyle(
                      color: colors.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  color: colors.subtext,
                  onPressed: () => Navigator.pop(context, null),
                  tooltip: 'Cancelar',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Arrastra y pellizca para encuadrar tu imagen a la perfección',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.subtext, fontSize: 12),
            ),
            const SizedBox(height: 18),

            // RepaintBoundary Crop Area
            Center(
              child: ClipRRect(
                borderRadius:
                    BorderRadius.circular(isAvatar ? cropWidth / 2 : 16),
                child: Container(
                  width: cropWidth,
                  height: cropHeight,
                  decoration: BoxDecoration(
                    color: Colors.black,
                    shape: isAvatar ? BoxShape.circle : BoxShape.rectangle,
                    border: Border.all(color: colors.primary, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: colors.primary.withValues(alpha: 0.3),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  child: RepaintBoundary(
                    key: _cropAreaKey,
                    child: InteractiveViewer(
                      transformationController: _controller,
                      minScale: 0.5,
                      maxScale: 4.0,
                      boundaryMargin: const EdgeInsets.all(200),
                      onInteractionUpdate: (_) {
                        final currentScale =
                            _controller.value.getMaxScaleOnAxis();
                        if ((currentScale - _scale).abs() > 0.05) {
                          setState(() => _scale = currentScale);
                        }
                      },
                      child: Image.memory(
                        widget.imageBytes,
                        fit: BoxFit.cover,
                        width: cropWidth,
                        height: cropHeight,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Zoom control slider
            Row(
              children: [
                Icon(Icons.zoom_out_rounded, size: 20, color: colors.subtext),
                Expanded(
                  child: Slider(
                    value: _scale.clamp(0.5, 4.0),
                    min: 0.5,
                    max: 4.0,
                    activeColor: colors.primary,
                    inactiveColor: colors.border,
                    onChanged: (val) {
                      setState(() {
                        _scale = val;
                        final matrix = Matrix4.diagonal3Values(val, val, 1.0);
                        _controller.value = matrix;
                      });
                    },
                  ),
                ),
                Icon(Icons.zoom_in_rounded, size: 20, color: colors.subtext),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  color: colors.subtext,
                  tooltip: 'Restablecer zoom',
                  onPressed: _resetZoom,
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Action buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, null),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.subtext,
                      side: BorderSide(color: colors.border),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Cancelar',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isProcessing ? null : _applyCrop,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _isProcessing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Confirmar Encuadre',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

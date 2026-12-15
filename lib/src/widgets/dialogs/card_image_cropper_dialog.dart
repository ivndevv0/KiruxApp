import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../theme/app_theme.dart';

class CardOverlayPreset {
  final String name;
  final String emoji;
  final Widget overlay;

  const CardOverlayPreset({
    required this.name,
    required this.emoji,
    required this.overlay,
  });
}

class CardImageCropperDialog extends StatefulWidget {
  final Uint8List imageBytes;
  final String sampleText;

  const CardImageCropperDialog({
    super.key,
    required this.imageBytes,
    this.sampleText = '',
  });

  static Future<Uint8List?> show(
    BuildContext context, {
    required Uint8List imageBytes,
    String sampleText = '',
  }) {
    return showDialog<Uint8List>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => CardImageCropperDialog(
        imageBytes: imageBytes,
        sampleText: sampleText,
      ),
    );
  }

  @override
  State<CardImageCropperDialog> createState() => _CardImageCropperDialogState();
}

class _CardImageCropperDialogState extends State<CardImageCropperDialog> {
  final GlobalKey _cardBoundaryKey = GlobalKey();
  final TransformationController _transformCtrl = TransformationController();
  bool _isProcessing = false;
  int _selectedOverlayIndex = 0;

  late final List<CardOverlayPreset> _overlays;

  @override
  void initState() {
    super.initState();
    _overlays = [
      CardOverlayPreset(
        name: 'Oscuro Sutil',
        emoji: '🌑',
        overlay: Container(
          color: Colors.black.withValues(alpha: 0.45),
        ),
      ),
      CardOverlayPreset(
        name: 'Cyber Neón',
        emoji: '🌌',
        overlay: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF3B0764).withValues(alpha: 0.6),
                const Color(0xFF0284C7).withValues(alpha: 0.6),
              ],
            ),
          ),
        ),
      ),
      CardOverlayPreset(
        name: 'Atardecer',
        emoji: '🌅',
        overlay: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFFB45309).withValues(alpha: 0.45),
                const Color(0xFFBE185D).withValues(alpha: 0.65),
              ],
            ),
          ),
        ),
      ),
      CardOverlayPreset(
        name: 'Aurora Icy',
        emoji: '💎',
        overlay: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF047857).withValues(alpha: 0.5),
                const Color(0xFF0F172A).withValues(alpha: 0.7),
              ],
            ),
          ),
        ),
      ),
      CardOverlayPreset(
        name: 'Dark OLED',
        emoji: '🖤',
        overlay: Container(
          color: Colors.black.withValues(alpha: 0.68),
        ),
      ),
    ];
  }

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  Future<void> _captureFramedCard() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);
    HapticFeedback.mediumImpact();

    try {
      await Future.delayed(const Duration(milliseconds: 100));

      final boundary = _cardBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('No se pudo encontrar el marco de la tarjeta');
      }

      final image = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw Exception('Error al codificar imagen');
      }

      final pngBytes = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
      if (mounted) {
        Navigator.of(context).pop(pngBytes);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al ajustar imagen: $e'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final displayText = widget.sampleText.trim().isNotEmpty
        ? widget.sampleText
        : 'Tu texto destacado aquí...';

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: colors.cardElevated,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 36,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: AdaptiveIcon(Icons.crop_rotate_rounded,
                      color: colors.primary, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Encuadrar Fondo Card',
                        style: TextStyle(
                          color: colors.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        'Arrastra y pellizca para elegir la zona',
                        style: TextStyle(
                          color: colors.subtext,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: AdaptiveIcon(Icons.close_rounded, color: colors.subtext),
                  onPressed: () => Navigator.pop(context),
                  style: IconButton.styleFrom(
                    backgroundColor: colors.inputBg,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Container(
                height: 185,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.6),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.25),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RepaintBoundary(
                      key: _cardBoundaryKey,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          InteractiveViewer(
                            transformationController: _transformCtrl,
                            minScale: 0.6,
                            maxScale: 6.0,
                            boundaryMargin:
                                const EdgeInsets.all(double.infinity),
                            clipBehavior: Clip.hardEdge,
                            child: Image.memory(
                              widget.imageBytes,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned.fill(
                            child: _overlays[_selectedOverlayIndex].overlay,
                          ),
                        ],
                      ),
                    ),
                    IgnorePointer(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.3)),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AdaptiveIcon(Icons.photo_rounded,
                                      size: 12, color: Colors.white),
                                  SizedBox(width: 4),
                                  Text(
                                    'Foto de Fondo',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              displayText,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(
                                    color: Colors.black,
                                    offset: Offset(0, 1),
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                              textAlign: TextAlign.center,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AdaptiveIcon(Icons.touch_app_rounded,
                                size: 12, color: Colors.white70),
                            SizedBox(width: 4),
                            Text(
                              'Pellizca & Mueve',
                              style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Estilo de tinte y contraste:',
              style: TextStyle(
                  color: colors.subtext,
                  fontSize: 11,
                  fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _overlays.length,
                itemBuilder: (ctx, i) {
                  final preset = _overlays[i];
                  final isSel = _selectedOverlayIndex == i;
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedOverlayIndex = i);
                    },
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: isSel
                            ? colors.primary.withValues(alpha: 0.22)
                            : colors.inputBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSel
                              ? colors.primary
                              : colors.border.withValues(alpha: 0.6),
                          width: isSel ? 1.8 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Text(preset.emoji,
                              style: const TextStyle(fontSize: 14)),
                          const SizedBox(width: 6),
                          Text(
                            preset.name,
                            style: TextStyle(
                              color: isSel ? colors.primary : colors.text,
                              fontSize: 11,
                              fontWeight:
                                  isSel ? FontWeight.w800 : FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text('Cancelar',
                        style: TextStyle(
                            color: colors.subtext,
                            fontWeight: FontWeight.w600)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _isProcessing ? null : _captureFramedCard,
                    icon: _isProcessing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const AdaptiveIcon(Icons.check_rounded, size: 18),
                    label: Text(
                      _isProcessing ? 'Encuadrando...' : 'Aplicar Fondo',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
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

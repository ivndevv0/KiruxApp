import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../models/post/post_card_theme.dart';
import '../../../../theme/app_theme.dart';

Future<void> showCreatePostCreativeToolsSheet(
  BuildContext context, {
  required bool isCustomCardActive,
  required PostCardTheme? selectedCardTheme,
  required bool isAnonymous,
  required bool hasImage,
  required String? selectedStickerUrl,
  required bool showPollCreator,
  required String? selectedFeeling,
  required String? selectedLocation,
  required String? selectedMusic,
  required VoidCallback onClearCustomCard,
  required VoidCallback onClearCardTheme,
  required VoidCallback onClearFeeling,
  required VoidCallback onClearLocation,
  required VoidCallback onClearMusic,
  required VoidCallback onClearPoll,
  required VoidCallback onClearImage,
  required VoidCallback onClearSticker,
  required VoidCallback onOpenFestiveCardPicker,
  required VoidCallback onToggleAnonymous,
  required void Function(ImageSource source) onPickImage,
  required VoidCallback onOpenStickerPicker,
  required VoidCallback onTogglePoll,
  required VoidCallback onOpenCodeSnippet,
  required VoidCallback onOpenFeelingsPicker,
  required VoidCallback onOpenLocationDialog,
  required VoidCallback onOpenMusicDialog,
}) async {
  HapticFeedback.mediumImpact();
  final colors = AppColors.of(context);

  bool localCustomCardActive = isCustomCardActive;
  PostCardTheme? localCardTheme = selectedCardTheme;
  bool localAnonymous = isAnonymous;
  bool localHasImage = hasImage;
  String? localStickerUrl = selectedStickerUrl;
  bool localShowPoll = showPollCreator;
  String? localFeeling = selectedFeeling;
  String? localLocation = selectedLocation;
  String? localMusic = selectedMusic;

  bool hasAnyActiveAddon() {
    return localCustomCardActive ||
        localCardTheme != null ||
        localFeeling != null ||
        localLocation != null ||
        localMusic != null ||
        localShowPoll ||
        localHasImage ||
        localStickerUrl != null;
  }

  await showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setSheetState) {
        final isThemeActive = localCardTheme != null;

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          decoration: BoxDecoration(
            color: colors.cardElevated,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.text.withValues(alpha: .16),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      ClipOval(
                        child: Image.asset(
                          'assets/images/favicon.png',
                          width: 42,
                          height: 42,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Añadir a tu publicación',
                              style: TextStyle(
                                color: colors.text,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Personaliza tu publicación con fondos, fotos y más',
                              style: TextStyle(
                                color: colors.subtext,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => Navigator.pop(ctx),
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colors.text.withValues(alpha: .08),
                            shape: BoxShape.circle,
                          ),
                          child: AdaptiveIcon(
                            Icons.close_rounded,
                            color: colors.text.withValues(alpha: .85),
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (hasAnyActiveAddon()) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 14,
                      runSpacing: 8,
                      children: [
                        if (localCustomCardActive)
                          _buildActiveItem(
                            label: 'Fondo Foto Personalizada',
                            color: const Color(0xFF38BDF8),
                            colors: colors,
                            onDelete: () {
                              onClearCustomCard();
                              setSheetState(() => localCustomCardActive = false);
                            },
                          ),
                        if (localCardTheme != null)
                          _buildActiveItem(
                            label: localCardTheme!.name,
                            color: localCardTheme!.accentColor,
                            colors: colors,
                            onDelete: () {
                              onClearCardTheme();
                              setSheetState(() => localCardTheme = null);
                            },
                          ),
                        if (localFeeling != null)
                          _buildActiveItem(
                            label: localFeeling!,
                            color: const Color(0xFFF59E0B),
                            colors: colors,
                            onDelete: () {
                              onClearFeeling();
                              setSheetState(() => localFeeling = null);
                            },
                          ),
                        if (localLocation != null)
                          _buildActiveItem(
                            label: localLocation!,
                            color: const Color(0xFF38BDF8),
                            colors: colors,
                            onDelete: () {
                              onClearLocation();
                              setSheetState(() => localLocation = null);
                            },
                          ),
                        if (localMusic != null)
                          _buildActiveItem(
                            label: localMusic!,
                            color: const Color(0xFFEC4899),
                            colors: colors,
                            onDelete: () {
                              onClearMusic();
                              setSheetState(() => localMusic = null);
                            },
                          ),
                        if (localShowPoll)
                          _buildActiveItem(
                            label: 'Encuesta activa',
                            color: const Color(0xFFB48AFF),
                            colors: colors,
                            onDelete: () {
                              onClearPoll();
                              setSheetState(() => localShowPoll = false);
                            },
                          ),
                        if (localHasImage)
                          _buildActiveItem(
                            label: 'Imagen adjunta',
                            color: const Color(0xFF3DD68C),
                            colors: colors,
                            onDelete: () {
                              onClearImage();
                              setSheetState(() => localHasImage = false);
                            },
                          ),
                        if (localStickerUrl != null)
                          _buildActiveItem(
                            label: 'Sticker adjunto',
                            color: const Color(0xFF3DD68C),
                            colors: colors,
                            onDelete: () {
                              onClearSticker();
                              setSheetState(() => localStickerUrl = null);
                            },
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  _sectionHeader('✨', 'FONDOS Y FESTIVIDADES', colors),
                  const SizedBox(height: 4),
                  _featuredToolRow(
                    emoji: '🎨',
                    title: 'Fondos Festivos y Tarjetas',
                    subtitle:
                        'Navidad, Halloween, San Valentín, Cyberpunk y fotos',
                    badgeText: localCustomCardActive
                        ? 'FOTO ACTIVA'
                        : isThemeActive
                            ? '${localCardTheme!.badgeEmoji} ACTIVO'
                            : 'NUEVO',
                    isActive: localCustomCardActive || isThemeActive,
                    colors: colors,
                    onTap: () {
                      Navigator.pop(ctx);
                      onOpenFestiveCardPicker();
                    },
                  ),
                  Divider(
                      height: 26,
                      thickness: 1,
                      color: colors.border.withValues(alpha: .45)),
                  _sectionHeader('🔒', 'PRIVACIDAD E IDENTIDAD', colors),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const AdaptiveIcon(Icons.shield_rounded,
                          color: Color(0xFF3B82F6), size: 28),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Modo Anónimo',
                              style: TextStyle(
                                color: colors.text,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Publica de forma anónima sin revelar tu perfil',
                              style: TextStyle(
                                color: colors.subtext,
                                fontSize: 12.5,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Switch(
                        value: localAnonymous,
                        onChanged: (_) {
                          Navigator.pop(ctx);
                          HapticFeedback.mediumImpact();
                          onToggleAnonymous();
                        },
                        thumbColor: WidgetStateProperty.resolveWith<Color?>(
                          (states) => states.contains(WidgetState.selected)
                              ? colors.onPrimary
                              : Colors.white,
                        ),
                        trackColor: WidgetStateProperty.resolveWith<Color?>(
                          (states) => states.contains(WidgetState.selected)
                              ? colors.primary
                              : colors.text.withValues(alpha: .16),
                        ),
                        trackOutlineColor:
                            const WidgetStatePropertyAll(Colors.transparent),
                      ),
                    ],
                  ),
                  Divider(
                      height: 26,
                      thickness: 1,
                      color: colors.border.withValues(alpha: .45)),
                  _sectionHeader('📷', 'MULTIMEDIA Y CREACIÓN', colors),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _toolItem(
                          icon: Icons.photo_rounded,
                          title: 'Galería',
                          subtitle: 'Fotos y vídeos',
                          color: const Color(0xFF4A9DFF),
                          isActive: localHasImage,
                          colors: colors,
                          onTap: () {
                            Navigator.pop(ctx);
                            onPickImage(ImageSource.gallery);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _toolItem(
                          icon: Icons.photo_camera_rounded,
                          title: 'Cámara',
                          subtitle: 'Tomar foto',
                          color: const Color(0xFFFF5C7A),
                          colors: colors,
                          onTap: () {
                            Navigator.pop(ctx);
                            onPickImage(ImageSource.camera);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _toolItem(
                          icon: Icons.brush_rounded,
                          title: 'Stickers',
                          subtitle: localStickerUrl != null
                              ? '1 adjunto'
                              : 'Añadir stickers',
                          color: const Color(0xFF3DD68C),
                          isActive: localStickerUrl != null,
                          colors: colors,
                          onTap: () {
                            Navigator.pop(ctx);
                            onOpenStickerPicker();
                          },
                        ),
                      ),
                    ],
                  ),
                  Divider(
                      height: 26,
                      thickness: 1,
                      color: colors.border.withValues(alpha: .45)),
                  _sectionHeader('📊', 'INTERACTIVIDAD Y CÓDIGO', colors),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _toolItem(
                          icon: Icons.bar_chart_rounded,
                          title: 'Encuesta',
                          subtitle: localShowPoll ? 'Encuesta activa' : 'Votaciones',
                          color: const Color(0xFFB48AFF),
                          isActive: localShowPoll,
                          colors: colors,
                          onTap: () {
                            Navigator.pop(ctx);
                            onTogglePoll();
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _toolItem(
                          icon: Icons.code_rounded,
                          title: 'Código',
                          subtitle: 'Bloque de código',
                          color: const Color(0xFF38BDF8),
                          colors: colors,
                          onTap: () {
                            Navigator.pop(ctx);
                            onOpenCodeSnippet();
                          },
                        ),
                      ),
                    ],
                  ),
                  Divider(
                      height: 26,
                      thickness: 1,
                      color: colors.border.withValues(alpha: .45)),
                  _sectionHeader('🎭', 'ESTADO Y EXPRESIÓN', colors),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _toolItem(
                          icon: Icons.monitor_heart_outlined,
                          title: 'Estado',
                          subtitle: localFeeling ?? '¿Cómo estás?',
                          color: const Color(0xFFFBBF24),
                          isActive: localFeeling != null,
                          colors: colors,
                          onTap: () {
                            Navigator.pop(ctx);
                            onOpenFeelingsPicker();
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _toolItem(
                          icon: Icons.location_on_rounded,
                          title: 'Ubicación',
                          subtitle: localLocation ?? 'Añadir lugar',
                          color: const Color(0xFF4A9DFF),
                          isActive: localLocation != null,
                          colors: colors,
                          onTap: () {
                            Navigator.pop(ctx);
                            onOpenLocationDialog();
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _toolItem(
                          icon: Icons.music_note_rounded,
                          title: 'Música',
                          subtitle: localMusic ?? 'Compartir canción',
                          color: const Color(0xFFFF6B9A),
                          isActive: localMusic != null,
                          colors: colors,
                          onTap: () {
                            Navigator.pop(ctx);
                            onOpenMusicDialog();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

Widget _buildActiveItem({
  required String label,
  required Color color,
  required AppColors colors,
  required VoidCallback onDelete,
}) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(
        label,
        style: TextStyle(
          color: colors.text.withValues(alpha: .85),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(width: 3),
      GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          onDelete();
        },
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: AdaptiveIcon(Icons.close_rounded,
              size: 13, color: colors.subtext),
        ),
      ),
    ],
  );
}

Widget _sectionHeader(String emoji, String label, AppColors colors) {
  return Row(
    children: [
      Text(emoji, style: const TextStyle(fontSize: 12)),
      const SizedBox(width: 8),
      Text(
        label,
        style: TextStyle(
          color: colors.subtext,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: .9,
        ),
      ),
    ],
  );
}

Widget _featuredToolRow({
  required String emoji,
  required String title,
  required String subtitle,
  required String badgeText,
  required bool isActive,
  required AppColors colors,
  required VoidCallback onTap,
}) {
  final badgeColor = isActive
      ? colors.primary
      : (colors.isDark ? const Color(0xFFB9A0FF) : const Color(0xFF7C4DFF));
  final badgeTextColor =
      isActive ? colors.onPrimary : const Color(0xFF1B122E);

  return GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () {
      HapticFeedback.selectionClick();
      onTap();
    },
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 30)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: badgeColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          color: badgeTextColor,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: colors.subtext,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          AdaptiveIcon(Icons.chevron_right_rounded,
              color: colors.subtext, size: 22),
        ],
      ),
    ),
  );
}

Widget _toolItem({
  required IconData icon,
  required String title,
  required String subtitle,
  required Color color,
  required AppColors colors,
  required VoidCallback onTap,
  bool isActive = false,
}) {
  return GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () {
      HapticFeedback.selectionClick();
      onTap();
    },
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AdaptiveIcon(icon, size: 26, color: color),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isActive ? color : colors.text,
              fontWeight: FontWeight.w800,
              fontSize: 15,
              letterSpacing: -0.1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isActive ? color.withValues(alpha: .85) : colors.subtext,
              fontSize: 12,
              height: 1.3,
            ),
          ),
        ],
      ),
    ),
  );
}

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
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          decoration: BoxDecoration(
            color: colors.cardElevated,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 36,
                offset: const Offset(0, -8),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),

                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF00C853).withValues(alpha: 0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          'assets/images/favicon.png',
                          width: 38,
                          height: 38,
                          fit: BoxFit.cover,
                        ),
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
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Personaliza tu post con fondos festivos, fotos y más',
                            style: TextStyle(
                              color: colors.subtext,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: AdaptiveIcon(Icons.close_rounded, color: colors.subtext),
                      onPressed: () => Navigator.pop(ctx),
                      style: IconButton.styleFrom(
                        backgroundColor: colors.inputBg,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                if (hasAnyActiveAddon()) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: colors.inputBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colors.border.withValues(alpha: 0.6)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            AdaptiveIcon(Icons.check_circle_outline_rounded, size: 14, color: colors.primary),
                            const SizedBox(width: 6),
                            Text(
                              'Elementos activos:',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: colors.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (localCustomCardActive)
                              _buildActiveChip(
                                label: '🖼️ Fondo Foto Personalizada',
                                color: const Color(0xFF38BDF8),
                                onDelete: () {
                                  onClearCustomCard();
                                  setSheetState(() => localCustomCardActive = false);
                                },
                              ),
                            if (localCardTheme != null)
                              _buildActiveChip(
                                label: '${localCardTheme!.badgeEmoji} ${localCardTheme!.name}',
                                color: localCardTheme!.accentColor,
                                onDelete: () {
                                  onClearCardTheme();
                                  setSheetState(() => localCardTheme = null);
                                },
                              ),
                            if (localFeeling != null)
                              _buildActiveChip(
                                label: localFeeling!,
                                color: const Color(0xFFF59E0B),
                                onDelete: () {
                                  onClearFeeling();
                                  setSheetState(() => localFeeling = null);
                                },
                              ),
                            if (localLocation != null)
                              _buildActiveChip(
                                label: '📍 $localLocation',
                                color: const Color(0xFF38BDF8),
                                onDelete: () {
                                  onClearLocation();
                                  setSheetState(() => localLocation = null);
                                },
                              ),
                            if (localMusic != null)
                              _buildActiveChip(
                                label: '🎵 $localMusic',
                                color: const Color(0xFFEC4899),
                                onDelete: () {
                                  onClearMusic();
                                  setSheetState(() => localMusic = null);
                                },
                              ),
                            if (localShowPoll)
                              _buildActiveChip(
                                label: '📊 Encuesta activa',
                                color: const Color(0xFF8B5CF6),
                                onDelete: () {
                                  onClearPoll();
                                  setSheetState(() => localShowPoll = false);
                                },
                              ),
                            if (localHasImage)
                              _buildActiveChip(
                                label: '🖼️ Imagen adjunta',
                                color: const Color(0xFF10B981),
                                onDelete: () {
                                  onClearImage();
                                  setSheetState(() => localHasImage = false);
                                },
                              ),
                            if (localStickerUrl != null)
                              _buildActiveChip(
                                label: '🏷️ Sticker adjunto',
                                color: const Color(0xFF10B981),
                                onDelete: () {
                                  onClearSticker();
                                  setSheetState(() => localStickerUrl = null);
                                },
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],

                _buildSectionHeader('✨ FONDOS & FESTIVIDADES', colors),
                const SizedBox(height: 8),
                _buildFeaturedToolCard(
                  icon: Icons.palette_rounded,
                  emoji: '🎨',
                  title: 'Fondos Festivos & Cards',
                  subtitle: 'Navidad, Halloween, San Valentín, Cyberpunk y fotos',
                  badgeText: localCustomCardActive
                      ? '🖼️ Foto Activa'
                      : isThemeActive
                          ? '${localCardTheme!.badgeEmoji} Activo'
                          : 'Nuevo',
                  gradientColors: localCardTheme?.colors ?? [
                    const Color(0xFF8B5CF6),
                    const Color(0xFFEC4899),
                    const Color(0xFFF43F5E),
                  ],
                  isActive: localCustomCardActive || isThemeActive,
                  onTap: () {
                    Navigator.pop(ctx);
                    onOpenFestiveCardPicker();
                  },
                ),

                const SizedBox(height: 16),

                _buildSectionHeader('🔒 PRIVACIDAD & IDENTIDAD', colors),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildToolTile(
                        icon: Icons.masks_rounded,
                        title: 'Modo Anónimo',
                        subtitle: localAnonymous ? 'Activado (Identidad oculta)' : 'Desactivado (Público)',
                        color: const Color(0xFF6366F1),
                        isActive: localAnonymous,
                        onTap: () {
                          Navigator.pop(ctx);
                          HapticFeedback.mediumImpact();
                          onToggleAnonymous();
                        },
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                _buildSectionHeader('📸 MULTIMEDIA & CREACIÓN', colors),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildToolTile(
                        icon: Icons.photo_library_rounded,
                        title: 'Galería',
                        subtitle: 'Foto o arte',
                        color: const Color(0xFF38BDF8),
                        isActive: localHasImage,
                        onTap: () {
                          Navigator.pop(ctx);
                          onPickImage(ImageSource.gallery);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildToolTile(
                        icon: Icons.camera_alt_rounded,
                        title: 'Cámara',
                        subtitle: 'Tomar foto',
                        color: const Color(0xFFF43F5E),
                        onTap: () {
                          Navigator.pop(ctx);
                          onPickImage(ImageSource.camera);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildToolTile(
                        icon: Icons.brush_rounded,
                        title: 'Stickers',
                        subtitle: localStickerUrl != null ? '1 adjunto' : 'Añadir sticker',
                        color: const Color(0xFF10B981),
                        isActive: localStickerUrl != null,
                        onTap: () {
                          Navigator.pop(ctx);
                          onOpenStickerPicker();
                        },
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                _buildSectionHeader('📊 INTERACTIVIDAD & CÓDIGO', colors),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildToolTile(
                        icon: Icons.poll_rounded,
                        title: 'Encuesta',
                        subtitle: 'Votación interactiva',
                        color: const Color(0xFF8B5CF6),
                        isActive: localShowPoll,
                        onTap: () {
                          Navigator.pop(ctx);
                          onTogglePoll();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildToolTile(
                        icon: Icons.code_rounded,
                        title: 'Código',
                        subtitle: 'Snippet formateado',
                        color: const Color(0xFF06B6D4),
                        onTap: () {
                          Navigator.pop(ctx);
                          onOpenCodeSnippet();
                        },
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                _buildSectionHeader('🎭 ESTADO & EXPRESIÓN', colors),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildToolTile(
                        icon: Icons.sentiment_satisfied_alt_rounded,
                        title: 'Sentimiento',
                        subtitle: localFeeling ?? '¿Cómo estás?',
                        color: const Color(0xFFF59E0B),
                        isActive: localFeeling != null,
                        onTap: () {
                          Navigator.pop(ctx);
                          onOpenFeelingsPicker();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildToolTile(
                        icon: Icons.location_on_rounded,
                        title: 'Ubicación',
                        subtitle: localLocation ?? 'Añadir lugar',
                        color: const Color(0xFF38BDF8),
                        isActive: localLocation != null,
                        onTap: () {
                          Navigator.pop(ctx);
                          onOpenLocationDialog();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildToolTile(
                        icon: Icons.music_note_rounded,
                        title: 'Música',
                        subtitle: localMusic ?? 'Escuchando',
                        color: const Color(0xFFEC4899),
                        isActive: localMusic != null,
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
        );
      },
    ),
  );
}

Widget _buildActiveChip({
  required String label,
  required Color color,
  required VoidCallback onDelete,
}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withValues(alpha: 0.4)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 6),
        GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            onDelete();
          },
          child: AdaptiveIcon(Icons.close_rounded, size: 14, color: color),
        ),
      ],
    ),
  );
}

Widget _buildSectionHeader(String title, AppColors colors) {
  return Text(
    title,
    style: TextStyle(
      color: colors.subtext,
      fontSize: 11,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.8,
    ),
  );
}

Widget _buildFeaturedToolCard({
  required IconData icon,
  required String emoji,
  required String title,
  required String subtitle,
  required String badgeText,
  required List<Color> gradientColors,
  required VoidCallback onTap,
  bool isActive = false,
}) {
  return GestureDetector(
    onTap: () {
      HapticFeedback.selectionClick();
      onTap();
    },
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            gradientColors.first.withValues(alpha: isActive ? 0.35 : 0.18),
            (gradientColors.length > 1 ? gradientColors[1] : gradientColors.first).withValues(alpha: isActive ? 0.2 : 0.08),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isActive ? gradientColors.first : gradientColors.first.withValues(alpha: 0.35),
          width: isActive ? 2 : 1,
        ),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: gradientColors.first.withValues(alpha: 0.25),
                  blurRadius: 18,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: gradientColors),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: gradientColors.first.withValues(alpha: 0.4),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Center(
              child: Text(emoji, style: const TextStyle(fontSize: 22)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: gradientColors.first.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          color: gradientColors.first,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          AdaptiveIcon(Icons.chevron_right_rounded, color: gradientColors.first),
        ],
      ),
    ),
  );
}

Widget _buildToolTile({
  required IconData icon,
  required String title,
  required String subtitle,
  required Color color,
  required VoidCallback onTap,
  bool isActive = false,
}) {
  return GestureDetector(
    onTap: () {
      HapticFeedback.selectionClick();
      onTap();
    },
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: isActive ? color.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isActive ? color : color.withValues(alpha: 0.25),
          width: isActive ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: AdaptiveIcon(icon, size: 16, color: color),
              ),
              const Spacer(),
              if (isActive)
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              color: isActive ? color : Colors.white,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 10,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../../../models/post/post_card_theme.dart';
import '../../../../theme/app_theme.dart';

Future<void> showCreatePostFestiveCardPicker(
  BuildContext context, {
  required PostCardTheme? currentTheme,
  required Uint8List? customCardImageBytes,
  required String previewText,
  required ValueChanged<PostCardTheme?> onThemeSelected,
  required VoidCallback onPickCustomImage,
  required VoidCallback onClearTheme,
}) async {
  final colors = AppColors.of(context);
  int activeCategoryIndex = 0;
  PostCardTheme? localTheme = currentTheme;
  Uint8List? localCustomBytes = customCardImageBytes;

  await showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setPickerState) {
        final List<PostCardTheme> filteredThemes;
        if (activeCategoryIndex == 0) {
          filteredThemes = PostCardTheme.allThemes
              .where((t) => t.category == PostCardCategory.festividades)
              .toList();
        } else if (activeCategoryIndex == 1) {
          filteredThemes = PostCardTheme.allThemes
              .where((t) => t.category == PostCardCategory.especiales)
              .toList();
        } else {
          filteredThemes = PostCardTheme.allThemes
              .where((t) => t.category == PostCardCategory.gradientes)
              .toList();
        }

        final isCustomActive = localCustomBytes != null;
        final currentPreviewTheme = localTheme ?? PostCardTheme.allThemes.first;

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.90,
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),

              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: AdaptiveIcon(Icons.palette_rounded, color: colors.primary, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Diseños & Fondos Especiales',
                      style: TextStyle(
                        color: colors.text,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (localTheme != null || localCustomBytes != null)
                    TextButton(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        onClearTheme();
                        setPickerState(() {
                          localTheme = null;
                          localCustomBytes = null;
                        });
                        Navigator.pop(ctx);
                      },
                      child: const Text('Sin fondo', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                    ),
                ],
              ),

              const SizedBox(height: 12),

              GestureDetector(
                onTap: () {
                  Navigator.pop(ctx);
                  onPickCustomImage();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isCustomActive
                          ? [const Color(0xFF0284C7), const Color(0xFF0D9488)]
                          : [
                              colors.primary.withValues(alpha: 0.2),
                              colors.primary.withValues(alpha: 0.08),
                            ],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isCustomActive ? Colors.white : colors.primary.withValues(alpha: 0.4),
                      width: isCustomActive ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const AdaptiveIcon(Icons.crop_rotate_rounded, color: Colors.white, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Text(
                                  'Foto de Fondo Personalizada',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                                const Spacer(),
                                if (isCustomActive)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'Activo',
                                      style: TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.w900),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Elige qué parte de tu imagen encuadrar',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      const AdaptiveIcon(Icons.chevron_right_rounded, color: Colors.white70, size: 20),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              Container(
                height: 110,
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: isCustomActive ? null : currentPreviewTheme.gradient,
                  image: isCustomActive
                      ? DecorationImage(
                          image: MemoryImage(localCustomBytes!),
                          fit: BoxFit.cover,
                        )
                      : null,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isCustomActive
                        ? Colors.white.withValues(alpha: 0.8)
                        : currentPreviewTheme.accentColor.withValues(alpha: 0.6),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isCustomActive
                          ? Colors.black.withValues(alpha: 0.4)
                          : currentPreviewTheme.colors.first.withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    if (!isCustomActive && currentPreviewTheme.iconCorner != null)
                      Positioned(
                        top: -6,
                        right: -6,
                        child: Opacity(
                          opacity: 0.14,
                          child: AdaptiveIcon(currentPreviewTheme.iconCorner, size: 85, color: Colors.white),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isCustomActive
                                    ? Colors.white.withValues(alpha: 0.4)
                                    : currentPreviewTheme.accentColor.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(isCustomActive ? '🖼️' : currentPreviewTheme.badgeEmoji, style: const TextStyle(fontSize: 12)),
                                const SizedBox(width: 4),
                                Text(
                                  isCustomActive ? 'Foto Personalizada' : currentPreviewTheme.badgeLabel,
                                  style: TextStyle(
                                    color: isCustomActive ? Colors.white : currentPreviewTheme.accentColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            previewText.trim().isNotEmpty
                                ? previewText
                                : 'Vista previa de tu publicación con estilo único...',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: colors.inputBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    _buildCategoryTabItem(
                      title: '🎉 Festividades',
                      index: 0,
                      currentIndex: activeCategoryIndex,
                      onTap: () => setPickerState(() => activeCategoryIndex = 0),
                      colors: colors,
                    ),
                    _buildCategoryTabItem(
                      title: '⚡ Especiales',
                      index: 1,
                      currentIndex: activeCategoryIndex,
                      onTap: () => setPickerState(() => activeCategoryIndex = 1),
                      colors: colors,
                    ),
                    _buildCategoryTabItem(
                      title: '🌈 Gradientes',
                      index: 2,
                      currentIndex: activeCategoryIndex,
                      onTap: () => setPickerState(() => activeCategoryIndex = 2),
                      colors: colors,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              Expanded(
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.55,
                  ),
                  itemCount: filteredThemes.length,
                  itemBuilder: (ctx, i) {
                    final theme = filteredThemes[i];
                    final isSel = !isCustomActive && localTheme?.id == theme.id;
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setPickerState(() {
                          localTheme = theme;
                          localCustomBytes = null;
                        });
                        onThemeSelected(theme);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        decoration: BoxDecoration(
                          gradient: theme.gradient,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isSel ? Colors.white : Colors.white.withValues(alpha: 0.25),
                            width: isSel ? 3 : 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: theme.colors.first.withValues(alpha: isSel ? 0.6 : 0.25),
                              blurRadius: isSel ? 14 : 6,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        child: Stack(
                          children: [
                            if (theme.iconCorner != null)
                              Positioned(
                                top: -4,
                                right: -4,
                                child: Opacity(
                                  opacity: 0.2,
                                  child: AdaptiveIcon(theme.iconCorner, size: 40, color: Colors.white),
                                ),
                              ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Text(theme.badgeEmoji, style: const TextStyle(fontSize: 16)),
                                    const Spacer(),
                                    if (isSel)
                                      Container(
                                        padding: const EdgeInsets.all(3),
                                        decoration: const BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                        ),
                                        child: AdaptiveIcon(Icons.check_rounded, size: 12, color: theme.colors.first),
                                      ),
                                  ],
                                ),
                                Text(
                                  theme.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 10),

              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.primary,
                  foregroundColor: colors.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: const Text('Aplicar Diseño', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              ),
            ],
          ),
        );
      },
    ),
  );
}

Widget _buildCategoryTabItem({
  required String title,
  required int index,
  required int currentIndex,
  required VoidCallback onTap,
  required AppColors colors,
}) {
  final isSelected = index == currentIndex;
  return Expanded(
    child: GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? colors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? Colors.white : colors.subtext,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    ),
  );
}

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
  int activeCategoryIndex = currentTheme?.category == PostCardCategory.especiales
      ? 1
      : (currentTheme?.category == PostCardCategory.gradientes ? 2 : 0);
  PostCardTheme? localTheme = currentTheme;
  Uint8List? localCustomBytes = customCardImageBytes;

  await showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setPickerState) {
        final PostCardCategory activeCategory = activeCategoryIndex == 1
            ? PostCardCategory.especiales
            : (activeCategoryIndex == 2
                ? PostCardCategory.gradientes
                : PostCardCategory.festividades);
        final filteredThemes = PostCardTheme.allThemes
            .where((t) => t.category == activeCategory)
            .toList();

        final isCustomActive = localCustomBytes != null;
        final currentPreviewTheme = localTheme ?? PostCardTheme.allThemes.first;
        final hasSelection = localTheme != null || isCustomActive;

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.90,
          ),
          decoration: BoxDecoration(
            color: colors.cardElevated,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(
                color: colors.border.withValues(alpha: 0.6),
                width: 0.5,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.32),
                blurRadius: 32,
                offset: const Offset(0, -8),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: colors.text.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Tarjetas',
                          style: TextStyle(
                            color: colors.text,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      if (hasSelection)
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
                          style: TextButton.styleFrom(
                            foregroundColor: colors.error,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Sin fondo',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: () => Navigator.pop(ctx),
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 32,
                          height: 32,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colors.text.withValues(alpha: 0.08),
                            shape: BoxShape.circle,
                          ),
                          child: AdaptiveIcon(
                            Icons.close_rounded,
                            color: colors.text.withValues(alpha: 0.8),
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Live 16:9 editorial preview card
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.24),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (isCustomActive) ...[
                              Image.memory(
                                localCustomBytes!,
                                fit: BoxFit.cover,
                              ),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.22),
                                      Colors.black.withValues(alpha: 0.34),
                                      Colors.black.withValues(alpha: 0.50),
                                    ],
                                  ),
                                ),
                              ),
                            ] else
                              currentPreviewTheme.buildBackground(
                                scrimOpacity: 0.28,
                              ),

                            // Subtle hairline inner border
                            IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    width: 1,
                                  ),
                                ),
                              ),
                            ),

                            // Clean centered editorial typography
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                  vertical: 20,
                                ),
                                child: Text(
                                  previewText.trim().isNotEmpty
                                      ? previewText.trim()
                                      : 'Escribe algo memorable para tu tarjeta',
                                  style: TextStyle(
                                    color: isCustomActive
                                        ? Colors.white
                                        : currentPreviewTheme.textColor,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    height: 1.32,
                                    letterSpacing: -0.2,
                                    shadows: [
                                      Shadow(
                                        color:
                                            Colors.black.withValues(alpha: 0.45),
                                        blurRadius: 10,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  textAlign: TextAlign.center,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),

                            // Quiet bottom-left caption
                            Positioned(
                              left: 14,
                              bottom: 10,
                              child: Text(
                                isCustomActive
                                    ? 'Foto personalizada'
                                    : currentPreviewTheme.name,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.78),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.1,
                                  shadows: [
                                    Shadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.55),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Minimalist custom photo row
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Navigator.pop(ctx);
                      onPickCustomImage();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: colors.inputBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isCustomActive
                              ? colors.primary
                              : colors.border.withValues(alpha: 0.8),
                          width: isCustomActive ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          AdaptiveIcon(
                            Icons.photo_library_outlined,
                            color: isCustomActive
                                ? colors.primary
                                : colors.text.withValues(alpha: 0.75),
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Foto personalizada',
                              style: TextStyle(
                                color: colors.text,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.1,
                              ),
                            ),
                          ),
                          if (isCustomActive)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: colors.primary.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Activa',
                                style: TextStyle(
                                  color: colors.primary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          AdaptiveIcon(
                            Icons.chevron_right_rounded,
                            color: colors.subtext,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Sleek segmented category pills
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: colors.inputBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: colors.border.withValues(alpha: 0.6),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      children: [
                        _buildCategorySegment(
                          title: 'Festividades',
                          index: 0,
                          currentIndex: activeCategoryIndex,
                          onTap: () =>
                              setPickerState(() => activeCategoryIndex = 0),
                          colors: colors,
                        ),
                        _buildCategorySegment(
                          title: 'Especiales',
                          index: 1,
                          currentIndex: activeCategoryIndex,
                          onTap: () =>
                              setPickerState(() => activeCategoryIndex = 1),
                          colors: colors,
                        ),
                        _buildCategorySegment(
                          title: 'Gradientes',
                          index: 2,
                          currentIndex: activeCategoryIndex,
                          onTap: () =>
                              setPickerState(() => activeCategoryIndex = 2),
                          colors: colors,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Clean 2-column 16:9 visual card grid
                  Expanded(
                    child: GridView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 8),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 16 / 9,
                      ),
                      itemCount: filteredThemes.length,
                      itemBuilder: (ctx, i) {
                        final theme = filteredThemes[i];
                        final isSel =
                            !isCustomActive && localTheme?.id == theme.id;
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
                            duration: const Duration(milliseconds: 180),
                            padding: EdgeInsets.all(isSel ? 2.5 : 0),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: isSel
                                  ? Border.all(
                                      color: colors.primary,
                                      width: 2.2,
                                    )
                                  : Border.all(
                                      color: Colors.transparent,
                                      width: 0,
                                    ),
                            ),
                            child: ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(isSel ? 14 : 16),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  theme.buildBackground(scrimOpacity: 0.22),
                                  IgnorePointer(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(
                                            isSel ? 14 : 16),
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.14),
                                          width: 0.8,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (isSel)
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: Container(
                                        width: 22,
                                        height: 22,
                                        decoration: BoxDecoration(
                                          color: colors.primary,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black
                                                  .withValues(alpha: 0.35),
                                              blurRadius: 6,
                                            ),
                                          ],
                                        ),
                                        alignment: Alignment.center,
                                        child: Icon(
                                          Icons.check_rounded,
                                          size: 14,
                                          color: colors.onPrimary,
                                        ),
                                      ),
                                    ),
                                  Positioned(
                                    left: 10,
                                    right: 10,
                                    bottom: 8,
                                    child: Text(
                                      theme.name,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.1,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.65),
                                            blurRadius: 6,
                                            offset: const Offset(0, 1),
                                          ),
                                        ],
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 10),

                  ElevatedButton(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      Navigator.pop(ctx);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'Aplicar',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        letterSpacing: -0.1,
                      ),
                    ),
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

Widget _buildCategorySegment({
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
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? colors.card : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black
                        .withValues(alpha: colors.isDark ? 0.28 : 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? colors.text : colors.subtext,
            letterSpacing: -0.1,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    ),
  );
}

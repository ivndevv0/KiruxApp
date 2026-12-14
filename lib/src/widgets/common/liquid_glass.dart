import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import '../../theme/app_theme.dart';

/// Superficie Liquid Glass reutilizable.
///
/// En iOS 26+ usa `UIGlassEffect` nativo mediante el platform view `kirux/glass`
/// (con fallback a `UIBlurEffect` en iOS < 26 y a color sólido cuando
/// `isReduceTransparencyEnabled` está activo). En otras plataformas usa
/// `BackdropFilter`.
class LiquidGlassSurface extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? tintColor;
  final Color? borderColor;
  final double borderWidth;
  final bool interactive;
  final bool useNativeGlass;
  final List<BoxShadow>? boxShadow;

  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 20,
    this.padding,
    this.margin,
    this.tintColor,
    this.borderColor,
    this.borderWidth = 1,
    this.interactive = false,
    this.useNativeGlass = true,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isIOS = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    final effectiveTint = tintColor ??
        (colors.isDark
            ? const Color(0x990D1411)
            : const Color(0xCCFFFFFF));
    final effectiveBorder = borderColor ??
        (colors.isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.08));

    final radius = BorderRadius.circular(borderRadius);

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: boxShadow,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            Positioned.fill(
              child: isIOS && useNativeGlass
                  ? UiKitView(
                      key: ValueKey('${colors.isDark}-$borderRadius-$interactive'),
                      viewType: 'kirux/glass',
                      creationParams: <String, dynamic>{
                        'isDark': colors.isDark,
                        'cornerRadius': borderRadius,
                        'interactive': interactive,
                      },
                      creationParamsCodec: const StandardMessageCodec(),
                      hitTestBehavior: PlatformViewHitTestBehavior.transparent,
                    )
                  : BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                      child: const SizedBox.expand(),
                    ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: isIOS && useNativeGlass
                        ? effectiveTint.withValues(
                            alpha: colors.isDark ? 0.42 : 0.45)
                        : effectiveTint,
                    borderRadius: radius,
                    border: borderWidth > 0
                        ? Border.all(
                            color: effectiveBorder,
                            width: borderWidth,
                          )
                        : null,
                  ),
                ),
              ),
            ),
            Padding(
              padding: padding ?? EdgeInsets.zero,
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

/// Cápsula / píldora Liquid Glass con estado activo opcional.
class LiquidGlassPill extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool selected;
  final Color? selectedColor;
  final EdgeInsetsGeometry padding;
  final bool interactive;
  final bool useNativeGlass;

  const LiquidGlassPill({
    super.key,
    required this.child,
    this.onTap,
    this.selected = false,
    this.selectedColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    this.interactive = true,
    this.useNativeGlass = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final accent = selectedColor ?? colors.primary;

    final pill = selected
        ? AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: padding,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: accent.withValues(alpha: 0.9),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.28),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: child,
          )
        : LiquidGlassSurface(
            borderRadius: 999,
            padding: padding,
            interactive: interactive,
            useNativeGlass: useNativeGlass,
            tintColor: colors.isDark
                ? const Color(0xCC0D1411)
                : const Color(0xE6F4F7F5),
            borderColor: colors.isDark
                ? Colors.white.withValues(alpha: 0.09)
                : Colors.black.withValues(alpha: 0.08),
            child: child,
          );

    if (onTap == null) return pill;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: pill,
    );
  }
}

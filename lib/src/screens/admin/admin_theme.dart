import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../theme/app_theme.dart';

/// Resolved Light/Dark minimalist color tokens for the Admin Console.
class AdminPalette {
  final bool isDark;
  final Color bg;
  final Color surface;
  final Color surfaceSubtle;
  final Color border;
  final Color divider;
  final Color text;
  final Color subtext;
  final Color muted;
  final Color accent;
  final Color onAccent;
  final Color success;
  final Color warning;
  final Color error;
  final Color info;
  final Color purple;

  const AdminPalette({
    required this.isDark,
    required this.bg,
    required this.surface,
    required this.surfaceSubtle,
    required this.border,
    required this.divider,
    required this.text,
    required this.subtext,
    required this.muted,
    required this.accent,
    required this.onAccent,
    required this.success,
    required this.warning,
    required this.error,
    required this.info,
    required this.purple,
  });

  static AdminPalette of(BuildContext context) {
    final app = AppColors.of(context);
    final dark = app.isDark;
    if (dark) {
      return AdminPalette(
        isDark: true,
        bg: const Color(0xFF090A0B),
        surface: const Color(0xFF111315),
        surfaceSubtle: const Color(0xFF171A1E),
        border: const Color(0xFF23272D),
        divider: const Color(0xFF1D2126),
        text: const Color(0xFFF3F5F7),
        subtext: const Color(0xFF8B949E),
        muted: const Color(0xFF5C6570),
        accent: app.primary,
        onAccent: app.onPrimary,
        success: const Color(0xFF10B981),
        warning: const Color(0xFFF59E0B),
        error: const Color(0xFFEF4444),
        info: const Color(0xFF3B82F6),
        purple: const Color(0xFF8B5CF6),
      );
    }
    return AdminPalette(
      isDark: false,
      bg: const Color(0xFFF7F8FA),
      surface: const Color(0xFFFFFFFF),
      surfaceSubtle: const Color(0xFFF1F3F5),
      border: const Color(0xFFE5E7EB),
      divider: const Color(0xFFEEF0F2),
      text: const Color(0xFF0F1419),
      subtext: const Color(0xFF64748B),
      muted: const Color(0xFF94A3B8),
      accent: app.primary,
      onAccent: app.onPrimary,
      success: const Color(0xFF059669),
      warning: const Color(0xFFD97706),
      error: const Color(0xFFDC2626),
      info: const Color(0xFF2563EB),
      purple: const Color(0xFF7C3AED),
    );
  }
}

/// Legacy constants kept for backward compatibility if referenced anywhere.
const adminBg = Color(0xFF090A0B);
const adminSurface = Color(0xFF111315);
const adminBorder = Color(0xFF23272D);
const adminText = Color(0xFFF3F5F7);
const adminSub = Color(0xFF8B949E);

BoxDecoration adminCardDeco({
  AdminPalette? palette,
  Color? border,
  Color? color,
  double radius = 14,
}) {
  final bg = color ?? palette?.surface ?? adminSurface;
  final bd = border ?? palette?.border ?? adminBorder;
  return BoxDecoration(
    color: bg,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: bd, width: 1),
  );
}

RoundedRectangleBorder adminDialogShape(AdminPalette p) =>
    RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: p.border, width: 1),
    );

InputDecoration adminInputDecoration(
  AdminPalette p, {
  String? hint,
  String? label,
  Widget? prefixIcon,
  Widget? suffixIcon,
  EdgeInsetsGeometry? contentPadding,
}) {
  return InputDecoration(
    hintText: hint,
    labelText: label,
    hintStyle: TextStyle(color: p.muted, fontSize: 13.5),
    labelStyle: TextStyle(color: p.subtext, fontSize: 13),
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: p.surfaceSubtle,
    isDense: true,
    contentPadding: contentPadding ??
        const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: p.border, width: 1),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: p.border, width: 1),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: p.accent, width: 1.4),
    ),
  );
}

/// Minimalist surface card with hairline border.
class AdminCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final VoidCallback? onTap;

  const AdminCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.color,
    this.borderColor,
    this.radius = 14,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    final decoration = BoxDecoration(
      color: color ?? p.surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor ?? p.border, width: 1),
    );

    if (onTap != null) {
      return Container(
        margin: margin,
        decoration: decoration,
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(radius),
            child: Padding(
              padding: padding ?? const EdgeInsets.all(14),
              child: child,
            ),
          ),
        ),
      );
    }

    return Container(
      margin: margin,
      padding: padding ?? const EdgeInsets.all(14),
      decoration: decoration,
      child: child,
    );
  }
}

/// Refined section header with crisp icon and optional trailing widget.
class AdminSectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color? color;
  final Widget? trailing;

  const AdminSectionHeader({
    super.key,
    required this.title,
    required this.icon,
    this.color,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    final iconColor = color ?? p.subtext;
    return Row(
      children: [
        AdaptiveIcon(icon, color: iconColor, size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: p.text,
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              letterSpacing: -0.2,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Semantic status pill (active, pending, warning, error, neutral).
class AdminStatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  final bool showDot;

  const AdminStatusPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.showDot = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ] else if (icon != null) ...[
            AdaptiveIcon(icon!, color: color, size: 11),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Minimalist filter pill with emerald active state.
class AdminFilterPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  final IconData? icon;

  const AdminFilterPill({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? p.accent.withValues(alpha: 0.14) : p.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? p.accent.withValues(alpha: 0.5) : p.border,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              AdaptiveIcon(
                icon!,
                size: 13,
                color: active ? p.accent : p.subtext,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                color: active ? p.accent : p.subtext,
                fontSize: 12,
                fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact interactive action chip for moderation controls.
class AdminChip extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;
  final IconData? icon;

  const AdminChip({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.25), width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                AdaptiveIcon(icon!, color: color, size: 12),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Minimalist search bar tailored for Admin Console lists.
class AdminSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;

  const AdminSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: TextStyle(color: p.text, fontSize: 13.5),
      decoration: adminInputDecoration(
        p,
        hint: hint,
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 12, right: 8),
          child: AdaptiveIcon(Icons.search_rounded, color: p.subtext, size: 18),
        ),
        suffixIcon: controller.text.isNotEmpty
            ? IconButton(
                icon: AdaptiveIcon(Icons.close_rounded,
                    color: p.subtext, size: 16),
                onPressed: onClear ??
                    () {
                      controller.clear();
                      onChanged('');
                    },
              )
            : null,
      ).copyWith(
        prefixIconConstraints:
            const BoxConstraints(minWidth: 36, minHeight: 36),
      ),
    );
  }
}

/// Subtle callout banner for audit or security notices.
class AdminBanner extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final Widget? trailing;

  const AdminBanner({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border, width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(child: AdaptiveIcon(icon, color: color, size: 18)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: p.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    letterSpacing: -0.1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: p.subtext,
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Clean empty state widget.
class AdminEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? iconColor;

  const AdminEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: p.surfaceSubtle,
                shape: BoxShape.circle,
                border: Border.all(color: p.border, width: 1),
              ),
              child: Center(
                child: AdaptiveIcon(
                  icon,
                  size: 24,
                  color: iconColor ?? p.subtext,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: p.text,
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: p.subtext,
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Minimalist pagination footer bar.
class AdminPaginationBar extends StatelessWidget {
  final String label;
  final int page;
  final int totalPages;
  final bool isLoading;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  const AdminPaginationBar({
    super.key,
    required this.label,
    required this.page,
    required this.totalPages,
    required this.isLoading,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 10),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.divider, width: 1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: p.subtext,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          Row(
            children: [
              _pageBtn(
                p,
                icon: Icons.chevron_left_rounded,
                tooltip: 'Página anterior',
                onTap: page > 1 && !isLoading ? onPrev : null,
              ),
              const SizedBox(width: 6),
              _pageBtn(
                p,
                icon: Icons.chevron_right_rounded,
                tooltip: 'Página siguiente',
                onTap: page < totalPages && !isLoading ? onNext : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pageBtn(
    AdminPalette p, {
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
  }) {
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: p.surfaceSubtle,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: p.border, width: 1),
          ),
          child: Center(
            child: AdaptiveIcon(
              icon,
              size: 18,
              color: enabled ? p.text : p.muted.withValues(alpha: 0.45),
            ),
          ),
        ),
      ),
    );
  }
}

/// Clean drag handle + header for bottom sheets.
class AdminSheetHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;

  const AdminSheetHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminPalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: p.border,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: p.text,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      letterSpacing: -0.3,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: TextStyle(color: p.subtext, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ],
    );
  }
}

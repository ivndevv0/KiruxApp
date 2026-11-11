import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/system/performance_service.dart';
import '../../theme/app_theme.dart';

/// Bottom navigation bar de la app (Home).
///
/// El padding inferior va acotado a 34dp: si el sistema reporta un
/// `viewPadding` residual (p. ej. un teclado oculto que dejó insets
/// huérfanos), la barra no se desplaza hacia arriba y sigue anclada
/// al fondo de la pantalla.
class HomeBottomNav extends StatelessWidget {
  final int currentIndex;
  final VoidCallback onHomeTap;
  final VoidCallback onMessagesTap;
  final VoidCallback onCreatePostTap;
  final VoidCallback onCommunitiesTap;
  final VoidCallback onProfileTap;

  const HomeBottomNav({
    super.key,
    required this.currentIndex,
    required this.onHomeTap,
    required this.onMessagesTap,
    required this.onCreatePostTap,
    required this.onCommunitiesTap,
    required this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(
                    colors.surface,
                    Colors.white,
                    colors.isDark ? .08 : .62,
                  )!.withValues(alpha: .88),
                  colors.navBg.withValues(alpha: .94),
                ],
              ),
            ),
            child: Builder(
              builder: (context) {
                // Safe-area acotado: solo admite como mucho el equivalente a la barra
                // de gestos del sistema. Si el sistema deja un viewPadding residual
                // (p. ej. tras ocultar el teclado), la barra no se desplaza hacia arriba.
                final bottomInset = MediaQuery.of(
                  context,
                ).viewPadding.bottom.clamp(0.0, 34.0);
                return Padding(
                  padding: EdgeInsets.fromLTRB(8, 6, 8, 6 + bottomInset),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _NavItem(
                        icon: Icons.home_outlined,
                        activeIcon: Icons.home_rounded,
                        label: 'Inicio',
                        isActive: currentIndex == 0,
                        onTap: onHomeTap,
                      ),
                      _NavItem(
                        icon: Icons.chat_bubble_outline_rounded,
                        activeIcon: Icons.chat_bubble_rounded,
                        label: 'Mensajes',
                        isActive: currentIndex == 1,
                        onTap: onMessagesTap,
                      ),
                      _CreatePostNavButton(onTap: onCreatePostTap),
                      _NavItem(
                        icon: Icons.groups_outlined,
                        activeIcon: Icons.groups_rounded,
                        label: 'Comunidades',
                        isActive: currentIndex == 3,
                        onTap: onCommunitiesTap,
                      ),
                      _NavItem(
                        icon: Icons.person_outline_rounded,
                        activeIcon: Icons.person_rounded,
                        label: 'Perfil',
                        isActive: currentIndex == 4,
                        onTap: onProfileTap,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _CreatePostNavButton extends StatefulWidget {
  final VoidCallback onTap;
  const _CreatePostNavButton({required this.onTap});

  @override
  State<_CreatePostNavButton> createState() => _CreatePostNavButtonState();
}

class _CreatePostNavButtonState extends State<_CreatePostNavButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
    );
    _scale = Tween<double>(begin: 1.0, end: 0.88).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeOutBack,
      ),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final navGreen = colors.primary;
    return GestureDetector(
      onTapDown: (_) => _ctrl.forward(),
      onTapUp: (_) => _ctrl.reverse(),
      onTapCancel: () => _ctrl.reverse(),
      onTap: () {
        HapticFeedback.mediumImpact();
        widget.onTap();
      },
      child: ScaleTransition(
        scale: _scale,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: navGreen,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: navGreen.withValues(alpha: 0.45),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Icon(Icons.add_rounded, color: colors.onPrimary, size: 28),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final perf = PerformanceService.instance;
    final animDur = perf.animFast;
    final activeColor = colors.isDark
        ? colors.primaryLight
        : colors.primaryDark;
    final inactiveColor = colors.subtext;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      behavior: HitTestBehavior.opaque,
      child: Semantics(
        button: true,
        selected: isActive,
        label: label,
        child: SizedBox(
          width: 54,
          height: 58,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: isActive ? 1.14 : 1.0,
                duration: animDur,
                curve: Curves.easeOutBack,
                child: Icon(
                  isActive ? activeIcon : icon,
                  color: isActive ? activeColor : inactiveColor,
                  size: 24,
                ),
              ),
              const SizedBox(height: 2),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      color: isActive ? activeColor : inactiveColor,
                      fontSize: 11,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              AnimatedContainer(
                duration: animDur,
                width: isActive ? 18 : 0,
                height: 3,
                decoration: BoxDecoration(
                  color: isActive ? activeColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(2),
                  boxShadow: isActive
                      ? [
                          BoxShadow(
                            color: activeColor.withValues(alpha: 0.6),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

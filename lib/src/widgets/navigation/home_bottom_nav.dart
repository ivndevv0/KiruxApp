import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../services/system/performance_service.dart';
import '../../theme/app_theme.dart';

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

    final isIOS = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    final isWindows =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final isFlat = isWindows || isAndroid;
    final bottomInset =
        MediaQuery.viewPaddingOf(context).bottom.clamp(0.0, 34.0);

    return Padding(
      padding: isFlat
          ? EdgeInsets.zero
          : EdgeInsets.fromLTRB(8, 0, 8, 2 + bottomInset),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(isFlat ? 0 : 40),
        child: Stack(
          children: [
            Positioned.fill(
              child: isFlat
                  ? ColoredBox(color: colors.surface)
                  : isIOS
                  ? UiKitView(
                      key: ValueKey(colors.isDark),
                      viewType: 'kirux/navigation-glass',
                      creationParams: colors.isDark,
                      creationParamsCodec: const StandardMessageCodec(),
                      hitTestBehavior: PlatformViewHitTestBehavior.transparent,
                    )
                  : BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                      child: ColoredBox(
                        color: colors.navBg.withValues(alpha: .88),
                      ),
                    ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(isFlat ? 0 : 40),
                    border: isFlat
                        ? Border(
                            top: BorderSide(
                              color: colors.border.withValues(alpha: 0.7),
                              width: 1,
                            ),
                          )
                        : Border.all(
                      color: colors.isDark
                          ? Colors.white.withValues(alpha: 0.10)
                          : Colors.black.withValues(alpha: 0.08),
                      width: 1,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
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
            ),
          ],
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
          child: AdaptiveIcon(Icons.add_rounded, color: colors.onPrimary, size: 26),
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
    final activeColor =
        colors.isDark ? colors.primaryLight : colors.primaryDark;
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
                child: AdaptiveIcon(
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

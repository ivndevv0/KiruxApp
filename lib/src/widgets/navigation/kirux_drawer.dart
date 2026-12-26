import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:provider/provider.dart';

import '../../models/user/user_model.dart';
import '../../screens/admin/admin_screen.dart';
import '../../screens/auth/login_screen.dart';
import '../../screens/profile/bookmarks_screen.dart';
import '../../screens/settings/settings_screen.dart';
import '../../screens/shop/emerald_shop_screen.dart';
import '../../screens/suggestions/suggestions_screen.dart';
import '../../screens/system/legal_screen.dart';
import '../../screens/chat/krix_chat_screen.dart';
import '../../services/auth/auth_service.dart';
import '../../services/theme/theme_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';
import '../common/user_avatar.dart';

class KiruxDrawer extends StatelessWidget {
  final UserModel? currentUser;
  final VoidCallback onProfileTap;
  final VoidCallback onCommunitiesTap;

  const KiruxDrawer({
    super.key,
    required this.currentUser,
    required this.onProfileTap,
    required this.onCommunitiesTap,
  });

  String _formatCount(int count) {
    if (count >= 1000000) {
      return '${(count / 1000000).toStringAsFixed(1)}M';
    }
    if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    }
    return '$count';
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final auth = context.watch<AuthService>();
    final themeProvider = context.watch<ThemeProvider>();
    final isIOS = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

    final profileMap = auth.user;
    final displayName = currentUser?.fullName.isNotEmpty == true
        ? currentUser!.fullName
        : (profileMap?['full_name']?.toString() ??
            profileMap?['username']?.toString() ??
            'Usuario');
    final username = currentUser?.username.isNotEmpty == true
        ? currentUser!.username
        : (profileMap?['username']?.toString() ?? 'kirux');
    final avatarUrl =
        currentUser?.avatarUrl ?? profileMap?['avatar_url']?.toString();
    final isVerified = currentUser?.isVerified == true ||
        profileMap?['is_verified'] == true;
    final followingCount = currentUser?.followingCount ??
        (profileMap?['following_count'] as int? ?? 0);
    final followersCount = currentUser?.followersCount ??
        (profileMap?['followers_count'] as int? ?? 0);
    final isAdmin = auth.isAdmin || auth.isCeo || auth.isDev || auth.isMod;

    return Drawer(
      width: MediaQuery.sizeOf(context).width * 0.78 > 320
          ? 320
          : MediaQuery.sizeOf(context).width * 0.78,
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ClipRRect(
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(28)),
        child: Stack(
          children: [
            Positioned.fill(
              child: isIOS
                  ? UiKitView(
                      key: ValueKey('drawer-glass-${colors.isDark}'),
                      viewType: 'kirux/glass',
                      creationParams: <String, dynamic>{
                        'isDark': colors.isDark,
                        'cornerRadius': 28.0,
                        'interactive': false,
                      },
                      creationParamsCodec: const StandardMessageCodec(),
                      hitTestBehavior: PlatformViewHitTestBehavior.transparent,
                    )
                  : BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                      child: const SizedBox.expand(),
                    ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.isDark
                      ? const Color(0xD9080C0A)
                      : const Color(0xEAFFFFFF),
                  border: Border(
                    right: BorderSide(
                      color: colors.isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.08),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            UserAvatar(
                              imageUrl: avatarUrl,
                              username: username,
                              radius: 26,
                              border: Border.all(
                                color: colors.primary,
                                width: 2,
                              ),
                              onTap: () {
                                Navigator.pop(context);
                                onProfileTap();
                              },
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          displayName,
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
                                      if (isVerified) ...[
                                        const SizedBox(width: 4),
                                        const AdaptiveIcon(
                                          Icons.verified_rounded,
                                          color: Color(0xFF3897F0),
                                          size: 16,
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '@$username',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: colors.subtext,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: colors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            RichText(
                              text: TextSpan(
                                style: TextStyle(
                                  fontSize: 13,
                                  color: colors.subtext,
                                ),
                                children: [
                                  TextSpan(
                                    text: _formatCount(followingCount),
                                    style: TextStyle(
                                      color: colors.text,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const TextSpan(text: ' Siguiendo  •  '),
                                  TextSpan(
                                    text: _formatCount(followersCount),
                                    style: TextStyle(
                                      color: colors.text,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const TextSpan(text: ' Seguidores'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  Divider(color: colors.divider, height: 1),

                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                      children: [
                        if (isAdmin) ...[
                          _DrawerAdminCard(
                            onTap: () {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AdminScreen(),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                        ],
                        _DrawerItem(
                          icon: Icons.person_outline_rounded,
                          label: 'Perfil',
                          onTap: () {
                            Navigator.pop(context);
                            onProfileTap();
                          },
                        ),
                        _DrawerItem(
                          icon: Icons.verified_rounded,
                          label: 'Verificaciones',
                          onTap: () async {
                            Navigator.pop(context);
                            final opened = await UrlHelper.openUrl(
                                'https://www.kirux.eu/login');
                            if (!opened && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'No se pudo abrir la página de verificaciones.',
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                        _DrawerItem(
                          icon: Icons.storefront_outlined,
                          label: 'Tienda Kirux / Kirux Store',
                          badgeText: 'Nuevo',
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const EmeraldShopScreen(),
                              ),
                            );
                          },
                        ),
                        _DrawerItem(
                          icon: Icons.lightbulb_outline_rounded,
                          label: 'Sugerencias',
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const SuggestionsScreen(),
                              ),
                            );
                          },
                        ),
                        _DrawerItem(
                          icon: Icons.smart_toy_outlined,
                          label: 'Krix (IA de Kirux)',
                          badgeText: 'Nuevo',
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const KrixChatScreen(),
                              ),
                            );
                          },
                        ),
                        _DrawerItem(
                          icon: Icons.bookmark_border_rounded,
                          label: 'Guardados',
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const BookmarksScreen(),
                              ),
                            );
                          },
                        ),
                        _DrawerItem(
                          icon: Icons.groups_outlined,
                          label: 'Comunidades',
                          onTap: () {
                            Navigator.pop(context);
                            onCommunitiesTap();
                          },
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 10,
                          ),
                          child: Divider(color: colors.divider, height: 1),
                        ),
                        _DrawerItem(
                          icon: Icons.settings_outlined,
                          label: 'Ajustes y privacidad',
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const SettingsScreen(),
                              ),
                            );
                          },
                        ),
                        _DrawerItem(
                          icon: Icons.privacy_tip_outlined,
                          label: 'Política de privacidad',
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const PrivacyScreen(),
                              ),
                            );
                          },
                        ),
                        _DrawerItem(
                          icon: Icons.description_outlined,
                          label: 'Términos de servicio (ToS)',
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const TermsScreen(),
                              ),
                            );
                          },
                        ),
                        _DrawerItem(
                          icon: Icons.help_outline_rounded,
                          label: 'Centro de ayuda y Soporte',
                          onTap: () async {
                            Navigator.pop(context);
                            final opened = await UrlHelper.openUrl(
                                'https://www.kirux.eu/help');
                            if (!opened && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'No se pudo abrir el Centro de ayuda.',
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),

                  Divider(color: colors.divider, height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            themeProvider.toggle();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: colors.card,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: colors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AdaptiveIcon(
                                  colors.isDark
                                      ? Icons.light_mode_outlined
                                      : Icons.light_mode_rounded,
                                  size: 16,
                                  color: colors.isDark
                                      ? colors.subtext
                                      : colors.primary,
                                ),
                                const SizedBox(width: 8),
                                AdaptiveIcon(
                                  colors.isDark
                                      ? Icons.dark_mode_rounded
                                      : Icons.dark_mode_outlined,
                                  size: 16,
                                  color: colors.isDark
                                      ? colors.primary
                                      : colors.subtext,
                                ),
                              ],
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Cerrar sesión',
                          icon: AdaptiveIcon(
                            Icons.logout_rounded,
                            color: colors.subtext,
                            size: 22,
                          ),
                          onPressed: () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                backgroundColor: colors.card,
                                title: Text(
                                  'Cerrar sesión',
                                  style: TextStyle(color: colors.text),
                                ),
                                content: Text(
                                  '¿Seguro que quieres cerrar sesión en esta cuenta?',
                                  style: TextStyle(color: colors.subtext),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: Text(
                                      'Cancelar',
                                      style: TextStyle(color: colors.subtext),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: Text(
                                      'Salir',
                                      style: TextStyle(color: colors.error),
                                    ),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed == true && context.mounted) {
                              await auth.logout();
                              if (context.mounted) {
                                Navigator.of(context).pushAndRemoveUntil(
                                  MaterialPageRoute(
                                    builder: (_) => const LoginScreen(),
                                  ),
                                  (_) => false,
                                );
                              }
                            }
                          },
                        ),
                      ],
                    ),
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

class _DrawerAdminCard extends StatelessWidget {
  final VoidCallback onTap;

  const _DrawerAdminCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: colors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: colors.primary.withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            children: [
              AdaptiveIcon(
                Icons.verified_user_outlined,
                color: colors.primary,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Panel de Administración',
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Admin',
                  style: TextStyle(
                    color: colors.onPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? badgeText;
  final VoidCallback onTap;

  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badgeText,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              AdaptiveIcon(icon, color: colors.subtext, size: 21),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.text,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (badgeText != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badgeText!,
                    style: TextStyle(
                      color: colors.onPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

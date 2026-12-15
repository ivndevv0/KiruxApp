import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../theme/app_theme.dart';
import '../../utils/url_helper.dart';

class UserAvatar extends StatelessWidget {
  final String? imageUrl;
  final String? username;
  final double radius;
  final bool isAnonymous;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? iconColor;
  final Border? border;

  const UserAvatar({
    super.key,
    this.imageUrl,
    this.username,
    this.radius = 20.0,
    this.isAnonymous = false,
    this.onTap,
    this.backgroundColor,
    this.iconColor,
    this.border,
  });

  bool get _hasValidImage {
    if (isAnonymous) return false;
    if (imageUrl == null) return false;
    final trimmed = imageUrl!.trim();
    if (trimmed.isEmpty) return false;
    if (trimmed.contains('noimg.png')) return false;
    if (trimmed.endsWith('/media/')) return false;
    if (trimmed.contains('default_avatar')) return false;
    return true;
  }

  Widget _buildDefaultAvatar(BuildContext context) {
    final colors = AppColors.of(context);
    final size = radius * 2;
    final iconSize = radius * 1.05;

    if (isAnonymous) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF1E293B),
          border: border ??
              Border.all(
                  color: colors.border.withValues(alpha: 0.5), width: 1.5),
        ),
        child: Center(
          child: AdaptiveIcon(
            Icons.remove_red_eye_outlined,
            size: iconSize,
            color: const Color(0xFF94A3B8),
          ),
        ),
      );
    }

    final bg = backgroundColor ?? colors.primary.withValues(alpha: 0.15);
    final fg = iconColor ?? colors.primary;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: bg,
        border: border ??
            Border.all(
                color: colors.primary.withValues(alpha: 0.25), width: 1.5),
      ),
      child: Center(
        child: AdaptiveIcon(
          Icons.person_rounded,
          size: iconSize,
          color: fg,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = radius * 2;

    Widget avatar;
    if (!_hasValidImage) {
      avatar = _buildDefaultAvatar(context);
    } else {
      final fixedUrl = UrlHelper.fixMediaUrl(imageUrl);
      avatar = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: border ??
              Border.all(
                  color: Colors.white.withValues(alpha: 0.15), width: 1.2),
        ),
        child: ClipOval(
          child: CachedNetworkImage(
            imageUrl: UrlHelper.thumbnailUrl(
              fixedUrl,
              width: (size * MediaQuery.of(context).devicePixelRatio)
                  .round()
                  .clamp(64, 512)
                  .toInt(),
            ),
            width: size,
            height: size,
            fit: BoxFit.cover,
            memCacheWidth: (size * MediaQuery.of(context).devicePixelRatio)
                .round()
                .clamp(64, 512)
                .toInt(),
            placeholder: (_, __) => _buildDefaultAvatar(context),
            errorWidget: (_, __, ___) => _buildDefaultAvatar(context),
          ),
        ),
      );
    }

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        child: avatar,
      );
    }

    return avatar;
  }
}

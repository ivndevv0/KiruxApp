import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import 'package:cached_network_image/cached_network_image.dart';

class BadgeIcon extends StatelessWidget {
  const BadgeIcon({
    super.key,
    required this.badgeId,
    this.badgeName,
    this.iconUrl,
    this.iconText,
    this.iconData,
    this.accentColor,
    this.size = 16,
    this.showTooltip = true,
    this.simple = false,
  });

  final String? badgeId;
  final String? badgeName;
  final String? iconUrl;
  final String? iconText;
  final IconData? iconData;
  final Color? accentColor;
  final double size;
  final bool showTooltip;
  final bool simple;

  static const List<Map<String, Object>> _badgeRules = [
    {
      'keys': ['crown', 'corona', 'founder'],
      'name': 'Corona Fundador',
      'icon': Icons.workspace_premium_rounded,
      'color': Color(0xFFFFC857),
    },
    {
      'keys': ['diamond', 'diamante', 'vip'],
      'name': 'Diamante Élite',
      'icon': Icons.diamond_rounded,
      'color': Color(0xFF50BDEB),
    },
    {
      'keys': ['rocket', 'cohete', 'early_adopter'],
      'name': 'Early Adopter',
      'icon': Icons.rocket_launch_rounded,
      'color': Color(0xFFB48AFF),
    },
    {
      'keys': ['fire', 'fuego', 'racha'],
      'name': 'En racha',
      'icon': Icons.local_fire_department_rounded,
      'color': Color(0xFFFF8C58),
    },
    {
      'keys': ['code', 'dev', 'developer'],
      'name': 'Desarrollador',
      'icon': Icons.code_rounded,
      'color': Color(0xFFB48AFF),
    },
    {
      'keys': ['verified', 'verificado'],
      'name': 'Verificado',
      'icon': Icons.verified_rounded,
      'color': Color(0xFF50BDEB),
    },
    {
      'keys': ['star', 'estrella', 'community_star'],
      'name': 'Estrella de la comunidad',
      'icon': Icons.star_rounded,
      'color': Color(0xFFFFC857),
    },
    {
      'keys': ['shield', 'escudo', 'moderator'],
      'name': 'Moderador',
      'icon': Icons.shield_rounded,
      'color': Color(0xFF48C987),
    },
    {
      'keys': ['creator', 'creador', 'pen'],
      'name': 'Creador',
      'icon': Icons.draw_rounded,
      'color': Color(0xFF48C987),
    },
    {
      'keys': ['explorador', 'compass'],
      'name': 'Explorador',
      'icon': Icons.explore_rounded,
      'color': Color(0xFF50BDEB),
    },
    {
      'keys': ['veteran', 'veterano'],
      'name': 'Veterano',
      'icon': Icons.military_tech_rounded,
      'color': Color(0xFFFFC857),
    },
    {
      'keys': ['writer', 'escritor'],
      'name': 'Escritor activo',
      'icon': Icons.edit_note_rounded,
      'color': Color(0xFF48C987),
    },
    {
      'keys': ['heart', 'corazon'],
      'name': 'Colaborador',
      'icon': Icons.favorite_rounded,
      'color': Color(0xFFFF7FA7),
    },
  ];

  static Map<String, dynamic> getBadgeInfo(String? id) {
    final value = id?.toLowerCase() ?? '';
    for (final rule in _badgeRules) {
      final keys = rule['keys'] as List<String>;
      if (keys.any(value.contains)) {
        return {
          'name': rule['name'],
          'icon': rule['icon'],
          'color': rule['color'],
        };
      }
    }
    return {
      'name': 'Insignia Kirux',
      'icon': Icons.workspace_premium_rounded,
      'color': const Color(0xFF48C987),
    };
  }

  @override
  Widget build(BuildContext context) {
    if ((badgeId == null || badgeId!.isEmpty) &&
        (iconUrl == null || iconUrl!.isEmpty) &&
        (iconText == null || iconText!.isEmpty) &&
        iconData == null) {
      return const SizedBox.shrink();
    }
    final info = getBadgeInfo(badgeId);
    final color = accentColor ?? info['color'] as Color;
    final icon = iconData ?? info['icon'] as IconData;
    final label = badgeName?.trim().isNotEmpty == true
        ? badgeName!.trim()
        : info['name'] as String;
    if (RegExp(r'\b(founder|fundador|crown|corona)\b', caseSensitive: false)
        .hasMatch('$badgeId $label')) {
      return FounderCrown(size: size * 1.25, showTooltip: showTooltip);
    }
    final diameter = size * 1.75;
    final emblem = Container(
      width: diameter,
      height: diameter,
      padding: EdgeInsets.all(size * .14),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: simple ? color.withValues(alpha: .12) : null,
        gradient: simple
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  color.withValues(alpha: .40),
                  color.withValues(alpha: .12),
                ],
              ),
        border: Border.all(color: color, width: 1.2),
        boxShadow: simple
            ? const []
            : [
                BoxShadow(
                  color: color.withValues(alpha: .32),
                  blurRadius: size * .75,
                  spreadRadius: size * .06,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: ClipOval(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (iconUrl != null && iconUrl!.isNotEmpty)
              CachedNetworkImage(
                imageUrl: iconUrl!,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => _fallback(icon, color),
                placeholder: (_, __) => _fallback(icon, color),
              )
            else
              _fallback(icon, color),
            if (!simple)
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: .28),
                        Colors.transparent,
                      ],
                      stops: const [0, .58],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return Semantics(
      label: label,
      image: true,
      child: showTooltip ? Tooltip(message: label, child: emblem) : emblem,
    );
  }

  Widget _fallback(IconData icon, Color color) => Center(
        child: iconText != null && iconText!.isNotEmpty
            ? Text(iconText!, style: TextStyle(fontSize: size * .95))
            : AdaptiveIcon(icon, size: size * .9, color: color),
      );
}

class FounderCrown extends StatelessWidget {
  const FounderCrown({super.key, this.size = 20, this.showTooltip = true});

  final double size;
  final bool showTooltip;

  @override
  Widget build(BuildContext context) {
    final crown = Semantics(
      label: 'Fundador',
      image: true,
      child:
          CustomPaint(size: Size.square(size), painter: const _CrownPainter()),
    );
    return showTooltip ? Tooltip(message: 'Fundador', child: crown) : crown;
  }
}

class _CrownPainter extends CustomPainter {
  const _CrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final gold = Paint()..color = const Color(0xFFF4B740);
    final crown = Path()
      ..moveTo(2, 7)
      ..lineTo(7.3, 11)
      ..lineTo(12, 4.5)
      ..lineTo(16.7, 11)
      ..lineTo(22, 7)
      ..lineTo(19.3, 17.5)
      ..lineTo(4.7, 17.5)
      ..close();
    canvas.drawPath(crown, gold);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTRB(4.7, 19, 19.3, 21), const Radius.circular(1)),
      gold,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CrownPainter oldDelegate) => false;
}

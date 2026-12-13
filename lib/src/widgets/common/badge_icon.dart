import 'package:flutter/material.dart';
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
  });

  final String? badgeId;
  final String? badgeName;
  final String? iconUrl;
  final String? iconText;
  final IconData? iconData;
  final Color? accentColor;
  final double size;
  final bool showTooltip;

  static Map<String, dynamic> getBadgeInfo(String? id) {
    final value = id?.toLowerCase() ?? '';
    if (value.contains('crown') ||
        value.contains('corona') ||
        value == 'founder') {
      return {
        'name': 'Corona Fundador',
        'icon': Icons.workspace_premium_rounded,
        'color': const Color(0xFFFFC857)
      };
    }
    if (value.contains('diamond') ||
        value.contains('diamante') ||
        value == 'vip') {
      return {
        'name': 'Diamante Élite',
        'icon': Icons.diamond_rounded,
        'color': const Color(0xFF50BDEB)
      };
    }
    if (value.contains('rocket') ||
        value.contains('cohete') ||
        value == 'early_adopter') {
      return {
        'name': 'Early Adopter',
        'icon': Icons.rocket_launch_rounded,
        'color': const Color(0xFFB48AFF)
      };
    }
    if (value.contains('fire') ||
        value.contains('fuego') ||
        value.contains('racha')) {
      return {
        'name': 'En racha',
        'icon': Icons.local_fire_department_rounded,
        'color': const Color(0xFFFF8C58)
      };
    }
    if (value.contains('code') ||
        value.contains('dev') ||
        value == 'developer') {
      return {
        'name': 'Desarrollador',
        'icon': Icons.code_rounded,
        'color': const Color(0xFFB48AFF)
      };
    }
    if (value.contains('verified') || value.contains('verificado')) {
      return {
        'name': 'Verificado',
        'icon': Icons.verified_rounded,
        'color': const Color(0xFF50BDEB)
      };
    }
    if (value.contains('star') ||
        value.contains('estrella') ||
        value == 'community_star') {
      return {
        'name': 'Estrella de la comunidad',
        'icon': Icons.star_rounded,
        'color': const Color(0xFFFFC857)
      };
    }
    if (value.contains('shield') ||
        value.contains('escudo') ||
        value == 'moderator') {
      return {
        'name': 'Moderador',
        'icon': Icons.shield_rounded,
        'color': const Color(0xFF48C987)
      };
    }
    if (value.contains('creator') ||
        value.contains('creador') ||
        value.contains('pen')) {
      return {
        'name': 'Creador',
        'icon': Icons.draw_rounded,
        'color': const Color(0xFF48C987)
      };
    }
    if (value.contains('explorador') || value.contains('compass')) {
      return {
        'name': 'Explorador',
        'icon': Icons.explore_rounded,
        'color': const Color(0xFF50BDEB)
      };
    }
    if (value.contains('veteran') || value.contains('veterano')) {
      return {
        'name': 'Veterano',
        'icon': Icons.military_tech_rounded,
        'color': const Color(0xFFFFC857)
      };
    }
    if (value.contains('writer') || value.contains('escritor')) {
      return {
        'name': 'Escritor activo',
        'icon': Icons.edit_note_rounded,
        'color': const Color(0xFF48C987)
      };
    }
    if (value.contains('heart') || value.contains('corazon')) {
      return {
        'name': 'Colaborador',
        'icon': Icons.favorite_rounded,
        'color': const Color(0xFFFF7FA7)
      };
    }
    return {
      'name': 'Insignia Kirux',
      'icon': Icons.workspace_premium_rounded,
      'color': const Color(0xFF48C987)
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
    final diameter = size * 1.65;
    final emblem = Container(
      width: diameter,
      height: diameter,
      padding: EdgeInsets.all(size * .15),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: .28), color.withValues(alpha: .10)],
        ),
        border: Border.all(color: color.withValues(alpha: .75)),
        boxShadow: [
          BoxShadow(
              color: color.withValues(alpha: .18),
              blurRadius: size * .45,
              offset: const Offset(0, 1))
        ],
      ),
      child: ClipOval(
        child: iconUrl != null && iconUrl!.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: iconUrl!,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => _fallback(icon, color),
                placeholder: (_, __) => _fallback(icon, color),
              )
            : _fallback(icon, color),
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
            : Icon(icon, size: size * .9, color: color),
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

import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../utils/url_helper.dart';

class CommunityCategoryStyle {
  final String id;
  final String label;
  final IconData icon;
  final List<Color> gradient;

  const CommunityCategoryStyle({
    required this.id,
    required this.label,
    required this.icon,
    required this.gradient,
  });

  Color get color => gradient.first;

  static const List<CommunityCategoryStyle> all = [
    CommunityCategoryStyle(
      id: 'all',
      label: 'Todas',
      icon: Icons.auto_awesome_rounded,
      gradient: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
    ),
    CommunityCategoryStyle(
      id: 'tecnologia',
      label: 'Tecnología',
      icon: Icons.memory_rounded,
      gradient: [Color(0xFF2563EB), Color(0xFF06B6D4)],
    ),
    CommunityCategoryStyle(
      id: 'gaming',
      label: 'Gaming',
      icon: Icons.sports_esports_rounded,
      gradient: [Color(0xFF7C3AED), Color(0xFFDB2777)],
    ),
    CommunityCategoryStyle(
      id: 'arte',
      label: 'Arte y Foto',
      icon: Icons.palette_rounded,
      gradient: [Color(0xFFF97316), Color(0xFFEC4899)],
    ),
    CommunityCategoryStyle(
      id: 'musica',
      label: 'Música',
      icon: Icons.music_note_rounded,
      gradient: [Color(0xFF0EA5E9), Color(0xFF22C55E)],
    ),
    CommunityCategoryStyle(
      id: 'memes',
      label: 'Humor',
      icon: Icons.sentiment_very_satisfied_rounded,
      gradient: [Color(0xFFFACC15), Color(0xFFF97316)],
    ),
    CommunityCategoryStyle(
      id: 'deportes',
      label: 'Deportes',
      icon: Icons.sports_soccer_rounded,
      gradient: [Color(0xFF16A34A), Color(0xFF0891B2)],
    ),
    CommunityCategoryStyle(
      id: 'anime',
      label: 'Anime',
      icon: Icons.auto_stories_rounded,
      gradient: [Color(0xFFE11D48), Color(0xFF7C3AED)],
    ),
    CommunityCategoryStyle(
      id: 'general',
      label: 'General',
      icon: Icons.public_rounded,
      gradient: [Color(0xFF00C853), Color(0xFF0288D1)],
    ),
  ];

  static CommunityCategoryStyle of(String? rawCategory) {
    final key = (rawCategory ?? '').toLowerCase().trim();
    if (key.isEmpty || key == 'all' || key == 'todas') return all.first;
    for (final style in all) {
      if (style.id == key) return style;
    }
    const palette = [
      [Color(0xFF6366F1), Color(0xFF06B6D4)],
      [Color(0xFFF43F5E), Color(0xFFF59E0B)],
      [Color(0xFF8B5CF6), Color(0xFFEC4899)],
      [Color(0xFF0EA5E9), Color(0xFF10B981)],
      [Color(0xFFF97316), Color(0xFFEF4444)],
    ];
    final hash = key.codeUnits.fold<int>(0, (acc, c) => acc + c);
    return CommunityCategoryStyle(
      id: key,
      label: key[0].toUpperCase() + key.substring(1),
      icon: Icons.tag_rounded,
      gradient: palette[hash % palette.length],
    );
  }

  static List<Color> roleGradient(String? role) {
    final r = (role ?? '').toLowerCase().trim();
    switch (r) {
      case 'owner':
      case 'creator':
        return const [Color(0xFFF59E0B), Color(0xFFEF4444)];
      case 'admin':
        return const [Color(0xFF8B5CF6), Color(0xFF6366F1)];
      case 'moderator':
      case 'mod':
        return const [Color(0xFF06B6D4), Color(0xFF0EA5E9)];
      default:
        return const [Color(0xFF64748B), Color(0xFF475569)];
    }
  }

  static IconData roleIcon(String? role) {
    final r = (role ?? '').toLowerCase().trim();
    switch (r) {
      case 'owner':
      case 'creator':
        return Icons.workspace_premium_rounded;
      case 'admin':
        return Icons.shield_rounded;
      case 'moderator':
      case 'mod':
        return Icons.gavel_rounded;
      default:
        return Icons.person_rounded;
    }
  }

  static String roleName(String? role) {
    final r = (role ?? '').toLowerCase().trim();
    switch (r) {
      case 'owner':
      case 'creator':
        return 'Dueño';
      case 'admin':
        return 'Administrador';
      case 'moderator':
      case 'mod':
        return 'Moderador';
      default:
        return 'Miembro';
    }
  }
}

class CommunityAvatarWidget extends StatelessWidget {
  final String? avatarUrl;
  final String name;
  final String category;
  final double size;
  final double borderRadius;
  final bool showBorder;

  const CommunityAvatarWidget({
    super.key,
    required this.avatarUrl,
    required this.name,
    this.category = 'general',
    this.size = 48,
    this.borderRadius = 14,
    this.showBorder = false,
  });

  @override
  Widget build(BuildContext context) {
    final catStyle = CommunityCategoryStyle.of(category);
    final accent = catStyle.color;
    final fixedUrl = (avatarUrl != null && avatarUrl!.trim().isNotEmpty)
        ? UrlHelper.fixMediaUrl(avatarUrl)
        : '';

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        color: accent,
        border: showBorder
            ? Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1)
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: fixedUrl.isNotEmpty
            ? Image.network(
                fixedUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _buildFallback(catStyle),
              )
            : _buildFallback(catStyle),
      ),
    );
  }

  Widget _buildFallback(CommunityCategoryStyle catStyle) {
    return Center(
      child: AdaptiveIcon(
        catStyle.icon,
        color: Colors.white,
        size: size * 0.5,
      ),
    );
  }
}

class CommunityBannerPlaceholder extends StatelessWidget {
  final String category;

  const CommunityBannerPlaceholder({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    final style = CommunityCategoryStyle.of(category);
    return ColoredBox(
      color: style.color,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AdaptiveIcon(style.icon, color: Colors.white, size: 28),
            const SizedBox(height: 6),
            const Text(
              'Sin banner configurado',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

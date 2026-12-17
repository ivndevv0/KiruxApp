import 'package:flutter/material.dart';

enum PostCardCategory {
  festividades,
  especiales,
  gradientes,
}

enum CardTextureType {
  snow,
  spookyFog,
  hearts,
  goldSparks,
  confetti,
  cyberGrid,
  stardust,
  bubbles,
  none,
}

class PostCardTheme {
  final String id;
  final String name;
  final PostCardCategory category;
  final List<Color> colors;
  final Alignment begin;
  final Alignment end;
  final Color textColor;
  final String badgeEmoji;
  final String badgeLabel;
  final Color accentColor;
  final Color glowColor;
  final IconData? iconCorner;
  final List<String> decorativeSymbols;
  final CardTextureType textureType;
  final String? subtitleTag;
  final String? backgroundAsset;

  const PostCardTheme({
    required this.id,
    required this.name,
    required this.category,
    required this.colors,
    this.begin = Alignment.topLeft,
    this.end = Alignment.bottomRight,
    this.textColor = Colors.white,
    required this.badgeEmoji,
    required this.badgeLabel,
    required this.accentColor,
    Color? glowColor,
    this.iconCorner,
    this.decorativeSymbols = const [],
    this.textureType = CardTextureType.none,
    this.subtitleTag,
    this.backgroundAsset,
  }) : glowColor = glowColor ?? accentColor;

  LinearGradient get gradient => LinearGradient(
        begin: begin,
        end: end,
        colors: colors,
      );

  bool get hasArtwork =>
      backgroundAsset != null && backgroundAsset!.isNotEmpty;

  DecorationImage? get decorationImage => hasArtwork
      ? DecorationImage(
          image: AssetImage(backgroundAsset!),
          fit: BoxFit.cover,
        )
      : null;

  Widget buildBackground({double scrimOpacity = 0.28}) {
    final clamped = scrimOpacity.clamp(0.0, 0.85);
    if (hasArtwork) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            backgroundAsset!,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => DecoratedBox(
              decoration: BoxDecoration(gradient: gradient),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: (clamped * 0.65).clamp(0.0, 1.0)),
                  Colors.black.withValues(alpha: clamped),
                  Colors.black.withValues(alpha: (clamped * 1.45).clamp(0.0, 1.0)),
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          ),
        ],
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(gradient: gradient),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.65, -0.75),
              radius: 1.25,
              colors: [
                accentColor.withValues(alpha: 0.22),
                Colors.transparent,
              ],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.black.withValues(alpha: (clamped * 0.65).clamp(0.0, 1.0)),
              ],
              stops: const [0.45, 1.0],
            ),
          ),
        ),
      ],
    );
  }

  Color get primaryColor => colors.isNotEmpty ? colors.first : accentColor;
  Color get secondaryColor => colors.length > 1 ? colors[1] : (colors.isNotEmpty ? colors.first : accentColor);

  static const List<PostCardTheme> allThemes = [
    PostCardTheme(
      id: 'navidad',
      name: 'Navidad Mágica',
      category: PostCardCategory.festividades,
      colors: [Color(0xFF063828), Color(0xFF7F1D1D), Color(0xFFB45309)],
      badgeEmoji: '🎄',
      badgeLabel: 'Especial Navidad',
      accentColor: Color(0xFFFFD700),
      glowColor: Color(0xFF10B981),
      iconCorner: Icons.ac_unit_rounded,
      decorativeSymbols: ['❄️', '⭐', '🎁', '✨'],
      textureType: CardTextureType.snow,
      subtitleTag: 'Mágica Nochebuena',
      backgroundAsset: 'assets/images/cards/card_navidad.jpg',
    ),
    PostCardTheme(
      id: 'halloween',
      name: 'Noche de Brujas',
      category: PostCardCategory.festividades,
      colors: [Color(0xFF260447), Color(0xFFC2410C), Color(0xFF09081E)],
      badgeEmoji: '🎃',
      badgeLabel: 'Halloween Spooky',
      accentColor: Color(0xFFFB923C),
      glowColor: Color(0xFFEA580C),
      iconCorner: Icons.auto_awesome_rounded,
      decorativeSymbols: ['🦇', '🕷️', '🕸️', '👻'],
      textureType: CardTextureType.spookyFog,
      subtitleTag: 'Spooky Vibes',
      backgroundAsset: 'assets/images/cards/card_halloween.jpg',
    ),
    PostCardTheme(
      id: 'valentin',
      name: 'San Valentín',
      category: PostCardCategory.festividades,
      colors: [Color(0xFF881337), Color(0xFFBE185D), Color(0xFFFB7185)],
      badgeEmoji: '💖',
      badgeLabel: 'San Valentín',
      accentColor: Color(0xFFFFB6C1),
      glowColor: Color(0xFFF43F5E),
      iconCorner: Icons.favorite_rounded,
      decorativeSymbols: ['💕', '✨', '🌹', '💌'],
      textureType: CardTextureType.hearts,
      subtitleTag: 'Con todo mi amor',
      backgroundAsset: 'assets/images/cards/card_valentin.jpg',
    ),
    PostCardTheme(
      id: 'anio_nuevo',
      name: 'Año Nuevo 2026',
      category: PostCardCategory.festividades,
      colors: [Color(0xFF030712), Color(0xFF1E1B4B), Color(0xFFD97706), Color(0xFFFBBF24)],
      badgeEmoji: '🎆',
      badgeLabel: '¡Feliz Año Nuevo!',
      accentColor: Color(0xFFFDE047),
      glowColor: Color(0xFFF59E0B),
      iconCorner: Icons.celebration_rounded,
      decorativeSymbols: ['🥂', '✨', '🎉', '🌟'],
      textureType: CardTextureType.goldSparks,
      subtitleTag: 'Bienvenido 2026',
    ),
    PostCardTheme(
      id: 'cumpleanos',
      name: 'Cumpleaños Party',
      category: PostCardCategory.festividades,
      colors: [Color(0xFF6D28D9), Color(0xFFDB2777), Color(0xFF0284C7)],
      badgeEmoji: '🎂',
      badgeLabel: '¡Feliz Cumpleaños!',
      accentColor: Color(0xFFF472B6),
      glowColor: Color(0xFF8B5CF6),
      iconCorner: Icons.cake_rounded,
      decorativeSymbols: ['🎈', '🎉', '🍰', '🎁'],
      textureType: CardTextureType.confetti,
      subtitleTag: '¡A celebrar a lo grande!',
    ),
    PostCardTheme(
      id: 'pascua',
      name: 'Pascua & Flores',
      category: PostCardCategory.festividades,
      colors: [Color(0xFF065F46), Color(0xFFDB2777), Color(0xFFFDE68A)],
      badgeEmoji: '🌸',
      badgeLabel: 'Primavera & Pascua',
      accentColor: Color(0xFFFBCFE8),
      glowColor: Color(0xFF34D399),
      iconCorner: Icons.local_florist_rounded,
      decorativeSymbols: ['🐣', '🌷', '🦋', '✨'],
      textureType: CardTextureType.confetti,
      subtitleTag: 'Tiempo de renovación',
      backgroundAsset: 'assets/images/cards/card_pascua.jpg',
    ),
    PostCardTheme(
      id: 'verano',
      name: 'Modo Verano',
      category: PostCardCategory.festividades,
      colors: [Color(0xFFC2410C), Color(0xFFBE185D), Color(0xFFEAB308)],
      badgeEmoji: '🏖️',
      badgeLabel: 'Vibra Veraniega',
      accentColor: Color(0xFFFDE047),
      glowColor: Color(0xFFF97316),
      iconCorner: Icons.wb_sunny_rounded,
      decorativeSymbols: ['🌴', '🌊', '🍹', '☀️'],
      textureType: CardTextureType.bubbles,
      subtitleTag: 'Sol, playa & Kirux',
      backgroundAsset: 'assets/images/cards/card_verano.jpg',
    ),
    PostCardTheme(
      id: 'primavera',
      name: 'Flores de Primavera',
      category: PostCardCategory.festividades,
      colors: [Color(0xFF065F46), Color(0xFF059669), Color(0xFFEC4899), Color(0xFFF472B6)],
      badgeEmoji: '🌸',
      badgeLabel: 'Especial Primavera',
      accentColor: Color(0xFFFBCFE8),
      glowColor: Color(0xFF10B981),
      iconCorner: Icons.local_florist_rounded,
      decorativeSymbols: ['🌸', '🌺', '🦋', '🌿'],
      textureType: CardTextureType.confetti,
      subtitleTag: 'Renacer en flor',
      backgroundAsset: 'assets/images/cards/card_primavera.jpg',
    ),
    PostCardTheme(
      id: 'otono',
      name: 'Hojas de Otoño',
      category: PostCardCategory.festividades,
      colors: [Color(0xFF451A03), Color(0xFF78350F), Color(0xFFB45309), Color(0xFFD97706)],
      badgeEmoji: '🍂',
      badgeLabel: 'Especial Otoño',
      accentColor: Color(0xFFFBBF24),
      glowColor: Color(0xFFD97706),
      iconCorner: Icons.eco_rounded,
      decorativeSymbols: ['🍂', '🍁', '☕', '🌰'],
      textureType: CardTextureType.spookyFog,
      subtitleTag: 'Brisa de otoño',
      backgroundAsset: 'assets/images/cards/card_otono.jpg',
    ),
    PostCardTheme(
      id: 'muertos',
      name: 'Día de Muertos',
      category: PostCardCategory.festividades,
      colors: [Color(0xFF310712), Color(0xFF9A3412), Color(0xFFD97706)],
      badgeEmoji: '💀',
      badgeLabel: 'Día de Muertos',
      accentColor: Color(0xFFFBBF24),
      glowColor: Color(0xFFEA580C),
      iconCorner: Icons.filter_vintage_rounded,
      decorativeSymbols: ['🕯️', '🏵️', '✨', '🌼'],
      textureType: CardTextureType.goldSparks,
      subtitleTag: 'Honrando la memoria',
    ),
    PostCardTheme(
      id: 'carnaval',
      name: 'Carnaval & Fiesta',
      category: PostCardCategory.festividades,
      colors: [Color(0xFF5B21B6), Color(0xFF0891B2), Color(0xFFD97706)],
      badgeEmoji: '🎭',
      badgeLabel: '¡Modo Carnaval!',
      accentColor: Color(0xFF67E8F9),
      glowColor: Color(0xFFA855F7),
      iconCorner: Icons.theater_comedy_rounded,
      decorativeSymbols: ['🪅', '💃', '✨', '🎶'],
      textureType: CardTextureType.confetti,
      subtitleTag: 'Alegría & Ritmo',
    ),

    PostCardTheme(
      id: 'cyberpunk',
      name: 'Cyberpunk 2077',
      category: PostCardCategory.especiales,
      colors: [Color(0xFF020412), Color(0xFF0891B2), Color(0xFFDB2777)],
      badgeEmoji: '⚡',
      badgeLabel: 'Cyberpunk Neón',
      accentColor: Color(0xFF22D3EE),
      glowColor: Color(0xFF06B6D4),
      iconCorner: Icons.bolt_rounded,
      decorativeSymbols: ['💾', '⚡', '🌐', '🎮'],
      textureType: CardTextureType.cyberGrid,
      subtitleTag: 'Night City Edition',
      backgroundAsset: 'assets/images/cards/card_cyberpunk.jpg',
    ),
    PostCardTheme(
      id: 'galaxia',
      name: 'Galaxia Cósmica',
      category: PostCardCategory.especiales,
      colors: [Color(0xFF030712), Color(0xFF2E1065), Color(0xFF0C4A6E)],
      badgeEmoji: '🌌',
      badgeLabel: 'Espacio Profundo',
      accentColor: Color(0xFFA78BFA),
      glowColor: Color(0xFF8B5CF6),
      iconCorner: Icons.public_rounded,
      decorativeSymbols: ['🚀', '🪐', '⭐', '✨'],
      textureType: CardTextureType.stardust,
      subtitleTag: 'Universo Infinito',
      backgroundAsset: 'assets/images/cards/card_galaxia.jpg',
    ),
    PostCardTheme(
      id: 'aurora',
      name: 'Aurora Boreal',
      category: PostCardCategory.especiales,
      colors: [Color(0xFF021E17), Color(0xFF047857), Color(0xFF0284C7), Color(0xFF312E81)],
      badgeEmoji: '💎',
      badgeLabel: 'Aurora Polar',
      accentColor: Color(0xFF34D399),
      glowColor: Color(0xFF10B981),
      iconCorner: Icons.diamond_rounded,
      decorativeSymbols: ['✨', '❄️', '🌠', '🏔️'],
      textureType: CardTextureType.stardust,
      subtitleTag: 'Luces del Norte',
      backgroundAsset: 'assets/images/cards/card_aurora.jpg',
    ),
    PostCardTheme(
      id: 'tokio',
      name: 'Atardecer Tokio',
      category: PostCardCategory.especiales,
      colors: [Color(0xFF2E1065), Color(0xFF9F1239), Color(0xFFC2410C)],
      badgeEmoji: '🌅',
      badgeLabel: 'Atardecer Tokio',
      accentColor: Color(0xFFF43F5E),
      glowColor: Color(0xFFE11D48),
      iconCorner: Icons.nights_stay_rounded,
      decorativeSymbols: ['🏮', '🌸', '🌆', '✨'],
      textureType: CardTextureType.spookyFog,
      subtitleTag: 'Shibuya Sunset',
      backgroundAsset: 'assets/images/cards/card_tokio.jpg',
    ),
    PostCardTheme(
      id: 'magma',
      name: 'Magma Volcánico',
      category: PostCardCategory.especiales,
      colors: [Color(0xFF09090B), Color(0xFF7F1D1D), Color(0xFFEA580C)],
      badgeEmoji: '🌋',
      badgeLabel: 'Magma Volcánico',
      accentColor: Color(0xFFF97316),
      glowColor: Color(0xFFDC2626),
      iconCorner: Icons.local_fire_department_rounded,
      decorativeSymbols: ['🔥', '💥', '⚡', '🌋'],
      textureType: CardTextureType.goldSparks,
      subtitleTag: 'Fuego Central',
      backgroundAsset: 'assets/images/cards/card_magma.jpg',
    ),
    PostCardTheme(
      id: 'dark_carbon',
      name: 'Dark Carbon OLED',
      category: PostCardCategory.especiales,
      colors: [Color(0xFF050505), Color(0xFF121215), Color(0xFF1C1C22)],
      badgeEmoji: '🖤',
      badgeLabel: 'Dark Carbon OLED',
      accentColor: Color(0xFFE4E4E7),
      glowColor: Color(0xFF71717A),
      iconCorner: Icons.shield_rounded,
      decorativeSymbols: ['💎', '✨', '⚡', '👑'],
      textureType: CardTextureType.none,
      subtitleTag: 'Ultra Premium',
    ),
    PostCardTheme(
      id: 'esmeralda_pro',
      name: 'Jade Místico',
      category: PostCardCategory.especiales,
      colors: [Color(0xFF022C22), Color(0xFF065F46), Color(0xFF047857)],
      badgeEmoji: '🌿',
      badgeLabel: 'Jade Místico',
      accentColor: Color(0xFF6EE7B7),
      glowColor: Color(0xFF059669),
      iconCorner: Icons.eco_rounded,
      decorativeSymbols: ['🍃', '✨', '🌱', '⭐'],
      textureType: CardTextureType.stardust,
      subtitleTag: 'Energía Natural',
      backgroundAsset: 'assets/images/cards/card_esmeralda_pro.jpg',
    ),
    PostCardTheme(
      id: 'pastel_dream',
      name: 'Sueño Pastel',
      category: PostCardCategory.especiales,
      colors: [Color(0xFF4338CA), Color(0xFF7E22CE), Color(0xFFBE185D)],
      badgeEmoji: '🍭',
      badgeLabel: 'Sweet Dreams',
      accentColor: Color(0xFFF472B6),
      glowColor: Color(0xFFA855F7),
      iconCorner: Icons.cloud_rounded,
      decorativeSymbols: ['✨', '☁️', '🦄', '🎀'],
      textureType: CardTextureType.confetti,
      subtitleTag: 'Fantasía Suave',
      backgroundAsset: 'assets/images/cards/card_pastel_dream.jpg',
    ),

    PostCardTheme(
      id: '0',
      name: 'Índigo Neón',
      category: PostCardCategory.gradientes,
      colors: [Color(0xFF4F46E5), Color(0xFF9333EA)],
      badgeEmoji: '🔮',
      badgeLabel: 'Índigo Neón',
      accentColor: Color(0xFFC084FC),
      glowColor: Color(0xFF6366F1),
      iconCorner: Icons.auto_awesome_rounded,
      decorativeSymbols: ['✨', '💫', '🟣'],
    ),
    PostCardTheme(
      id: '1',
      name: 'Rosa Atardecer',
      category: PostCardCategory.gradientes,
      colors: [Color(0xFFDB2777), Color(0xFFE11D48)],
      badgeEmoji: '🌺',
      badgeLabel: 'Rosa Atardecer',
      accentColor: Color(0xFFFDA4AF),
      glowColor: Color(0xFFF43F5E),
      iconCorner: Icons.favorite_rounded,
      decorativeSymbols: ['🌸', '✨', '💖'],
    ),
    PostCardTheme(
      id: '2',
      name: 'Ciber Océano',
      category: PostCardCategory.gradientes,
      colors: [Color(0xFF0891B2), Color(0xFF2563EB)],
      badgeEmoji: '🌊',
      badgeLabel: 'Ciber Océano',
      accentColor: Color(0xFF67E8F9),
      glowColor: Color(0xFF06B6D4),
      iconCorner: Icons.water_rounded,
      decorativeSymbols: ['🌊', '🫧', '💎'],
    ),
    PostCardTheme(
      id: '3',
      name: 'Esmeralda',
      category: PostCardCategory.gradientes,
      colors: [Color(0xFF059669), Color(0xFF047857)],
      badgeEmoji: '🍃',
      badgeLabel: 'Esmeralda',
      accentColor: Color(0xFF6EE7B7),
      glowColor: Color(0xFF10B981),
      iconCorner: Icons.eco_rounded,
      decorativeSymbols: ['🌿', '🍀', '✨'],
    ),
    PostCardTheme(
      id: '4',
      name: 'Fuego Ardiente',
      category: PostCardCategory.gradientes,
      colors: [Color(0xFFD97706), Color(0xFFDC2626)],
      badgeEmoji: '🔥',
      badgeLabel: 'Fuego Ardiente',
      accentColor: Color(0xFFFDE047),
      glowColor: Color(0xFFEF4444),
      iconCorner: Icons.local_fire_department_rounded,
      decorativeSymbols: ['🔥', '⚡', '💥'],
    ),
    PostCardTheme(
      id: '5',
      name: 'Medianoche',
      category: PostCardCategory.gradientes,
      colors: [Color(0xFF0F172A), Color(0xFF020617)],
      badgeEmoji: '🌙',
      badgeLabel: 'Medianoche',
      accentColor: Color(0xFF94A3B8),
      glowColor: Color(0xFF334155),
      iconCorner: Icons.dark_mode_rounded,
      decorativeSymbols: ['✨', '⭐', '🌌'],
    ),
  ];

  static PostCardTheme? getById(String? id) {
    if (id == null || id.isEmpty) return null;
    final trimmed = id.trim().toLowerCase();

    for (final theme in allThemes) {
      if (theme.id.toLowerCase() == trimmed) {
        return theme;
      }
    }

    final parsedIndex = int.tryParse(trimmed);
    if (parsedIndex != null) {
      if (parsedIndex >= 0 && parsedIndex < allThemes.length) {
        return allThemes[parsedIndex];
      }
    }

    if (trimmed.contains('navidad') || trimmed.contains('christmas')) {
      return getById('navidad');
    }
    if (trimmed.contains('halloween') || trimmed.contains('bruja')) {
      return getById('halloween');
    }
    if (trimmed.contains('valentin') || trimmed.contains('love') || trimmed.contains('amor')) {
      return getById('valentin');
    }
    if (trimmed.contains('anio') || trimmed.contains('año') || trimmed.contains('newyear')) {
      return getById('anio_nuevo');
    }
    if (trimmed.contains('cumple') || trimmed.contains('birthday')) {
      return getById('cumpleanos');
    }
    if (trimmed.contains('cyber')) {
      return getById('cyberpunk');
    }
    if (trimmed.contains('galaxia') || trimmed.contains('space')) {
      return getById('galaxia');
    }

    return null;
  }

  static PostCardTheme? extractFromContent(String content) {
    try {
      final match = RegExp(r'\[GRADIENT:([a-zA-Z0-9_-]+)\]').firstMatch(content);
      if (match != null && match.group(1) != null) {
        return getById(match.group(1));
      }
    } catch (_) {}
    return null;
  }
}

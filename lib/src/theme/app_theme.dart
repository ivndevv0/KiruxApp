import 'package:flutter/material.dart';

class AppColors extends ThemeExtension<AppColors> {
  final String themeKey;
  final bool isDark;
  final Color bg;
  final Color surface;
  final Color card;
  final Color cardElevated;
  final Color text;
  final Color subtext;
  final Color border;
  final Color divider;
  final Color inputBg;
  final Color primary;
  final Color primaryDark;
  final Color primaryLight;
  final Color secondary;
  final Color accent;
  final Color navBg;
  final Color chipBg;
  final Color error;
  final Color success;
  final Color warning;
  final LinearGradient primaryGradient;
  final LinearGradient accentGradient;
  final List<BoxShadow> cardShadow;
  final List<BoxShadow> glowShadow;

  Color get onPrimary {
    const darkForeground = Color(0xFF07140B);
    const lightForeground = Colors.white;
    final luminance = primary.computeLuminance();
    final darkContrast =
        (luminance + 0.05) / (darkForeground.computeLuminance() + 0.05);
    final lightContrast = 1.05 / (luminance + 0.05);
    return darkContrast >= lightContrast ? darkForeground : lightForeground;
  }

  const AppColors({
    required this.themeKey,
    required this.isDark,
    required this.bg,
    required this.surface,
    required this.card,
    required this.cardElevated,
    required this.text,
    required this.subtext,
    required this.border,
    required this.divider,
    required this.inputBg,
    required this.primary,
    required this.primaryDark,
    required this.primaryLight,
    required this.secondary,
    required this.accent,
    required this.navBg,
    required this.chipBg,
    this.error = const Color(0xFFFF3D71),
    this.success = const Color(0xFF00E676),
    this.warning = const Color(0xFFF59E0B),
    required this.primaryGradient,
    required this.accentGradient,
    required this.cardShadow,
    required this.glowShadow,
  });

  static AppColors of(BuildContext context) {
    return Theme.of(context).extension<AppColors>() ?? AppColors.dark;
  }

  static const AppColors light = AppColors(
    themeKey: 'light',
    isDark: false,
    bg: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    card: Color(0xFFF7F9FA),
    cardElevated: Color(0xFFEFF3F5),
    text: Color(0xFF0F1419),
    subtext: Color(0xFF536471),
    border: Color(0x140F1419),
    divider: Color(0x0F0F1419),
    inputBg: Color(0xFFF7F9FA),
    primary: Color(0xFF10D466),
    primaryDark: Color(0xFF0B9850),
    primaryLight: Color(0xFFA8F1C7),
    secondary: Color(0xFF833AB4),
    accent: Color(0xFF10D466),
    navBg: Color(0xFFFFFFFF),
    chipBg: Color(0xFFF0F4F6),
    primaryGradient: LinearGradient(
      colors: [Color(0xFF1ADD75), Color(0xFF10D466)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFF8FE9B4), Color(0xFF10D466)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardShadow: [
      BoxShadow(
        color: Color(0x0A000000),
        blurRadius: 14,
        offset: Offset(0, 3),
      ),
    ],
    glowShadow: [
      BoxShadow(
        color: Color(0x1F10D466),
        blurRadius: 12,
        offset: Offset(0, 4),
      ),
    ],
  );

  static const AppColors dark = AppColors(
    themeKey: 'dark',
    isDark: true,
    bg: Color(0xFF000000),
    surface: Color(0xFF0A0C0F),
    card: Color(0xFF111418),
    cardElevated: Color(0xFF181C22),
    text: Color(0xFFF5F7FA),
    subtext: Color(0xFF8B98A5),
    border: Color(0x14FFFFFF),
    divider: Color(0x0FFFFFFF),
    inputBg: Color(0xFF111418),
    primary: Color(0xFF10D466),
    primaryDark: Color(0xFF0B9E4B),
    primaryLight: Color(0xFF8DEEB5),
    secondary: Color(0xFF12E06B),
    accent: Color(0xFF10D466),
    navBg: Color(0xFF000000),
    chipBg: Color(0xFF161A20),
    primaryGradient: LinearGradient(
      colors: [Color(0xFF12E06B), Color(0xFF10D466)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFF8FE9B4), Color(0xFF10D466)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardShadow: [
      BoxShadow(
        color: Color(0x3D000000),
        blurRadius: 14,
        offset: Offset(0, 4),
      ),
    ],
    glowShadow: [
      BoxShadow(
        color: Color(0x1F10D466),
        blurRadius: 12,
        offset: Offset(0, 4),
      ),
    ],
  );

  static const AppColors midnight = AppColors(
    themeKey: 'midnight',
    isDark: true,
    bg: Color(0xFF060913),
    surface: Color(0xFF0B1020),
    card: Color(0xFF10162A),
    cardElevated: Color(0xFF17203A),
    text: Color(0xFFF1F5F9),
    subtext: Color(0xFF8D9CB2),
    border: Color(0x14FFFFFF),
    divider: Color(0x0FFFFFFF),
    inputBg: Color(0xFF10162A),
    primary: Color(0xFF38BDF8),
    primaryDark: Color(0xFF0284C7),
    primaryLight: Color(0xFFBAE6FD),
    secondary: Color(0xFF818CF8),
    accent: Color(0xFF60A5FA),
    navBg: Color(0xFF060913),
    chipBg: Color(0xFF141C33),
    primaryGradient: LinearGradient(
      colors: [Color(0xFF38BDF8), Color(0xFF6366F1)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFF60A5FA), Color(0xFF38BDF8)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardShadow: [
      BoxShadow(
        color: Color(0x3D030712),
        blurRadius: 14,
        offset: Offset(0, 4),
      ),
    ],
    glowShadow: [
      BoxShadow(
        color: Color(0x1F38BDF8),
        blurRadius: 12,
        offset: Offset(0, 4),
      ),
    ],
  );

  static const AppColors cyberpunk = AppColors(
    themeKey: 'cyberpunk',
    isDark: true,
    bg: Color(0xFF090A0F),
    surface: Color(0xFF0F1118),
    card: Color(0xFF151821),
    cardElevated: Color(0xFF1D212E),
    text: Color(0xFFF8FAFC),
    subtext: Color(0xFF94A0B8),
    border: Color(0x14FFFFFF),
    divider: Color(0x0FFFFFFF),
    inputBg: Color(0xFF151821),
    primary: Color(0xFFF5D90A),
    primaryDark: Color(0xFFD4B800),
    primaryLight: Color(0xFFFEF08A),
    secondary: Color(0xFFFF2E93),
    accent: Color(0xFF22D3EE),
    navBg: Color(0xFF090A0F),
    chipBg: Color(0xFF191D29),
    primaryGradient: LinearGradient(
      colors: [Color(0xFFF5D90A), Color(0xFFFF2E93)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFF22D3EE), Color(0xFFF5D90A)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardShadow: [
      BoxShadow(
        color: Color(0x3D000000),
        blurRadius: 14,
        offset: Offset(0, 4),
      ),
    ],
    glowShadow: [
      BoxShadow(
        color: Color(0x1FF5D90A),
        blurRadius: 12,
        offset: Offset(0, 4),
      ),
    ],
  );

  static const AppColors sunset = AppColors(
    themeKey: 'sunset',
    isDark: true,
    bg: Color(0xFF0F0A10),
    surface: Color(0xFF161018),
    card: Color(0xFF1D1520),
    cardElevated: Color(0xFF261C2B),
    text: Color(0xFFFAF5F7),
    subtext: Color(0xFFA899A6),
    border: Color(0x14FFFFFF),
    divider: Color(0x0FFFFFFF),
    inputBg: Color(0xFF1D1520),
    primary: Color(0xFFFF6B4A),
    primaryDark: Color(0xFFE04825),
    primaryLight: Color(0xFFFFB09C),
    secondary: Color(0xFFC084FC),
    accent: Color(0xFFFFB703),
    navBg: Color(0xFF0F0A10),
    chipBg: Color(0xFF231927),
    primaryGradient: LinearGradient(
      colors: [Color(0xFFFF7A00), Color(0xFFFF6B4A)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFFFFB703), Color(0xFFFF6B4A)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardShadow: [
      BoxShadow(
        color: Color(0x3D000000),
        blurRadius: 14,
        offset: Offset(0, 4),
      ),
    ],
    glowShadow: [
      BoxShadow(
        color: Color(0x1FFF6B4A),
        blurRadius: 12,
        offset: Offset(0, 4),
      ),
    ],
  );

  static const AppColors aurora = AppColors(
    themeKey: 'aurora',
    isDark: true,
    bg: Color(0xFF061013),
    surface: Color(0xFF0B181C),
    card: Color(0xFF112126),
    cardElevated: Color(0xFF182C33),
    text: Color(0xFFF0FDFA),
    subtext: Color(0xFF8CA8AB),
    border: Color(0x14FFFFFF),
    divider: Color(0x0FFFFFFF),
    inputBg: Color(0xFF112126),
    primary: Color(0xFF14B8A6),
    primaryDark: Color(0xFF0D9488),
    primaryLight: Color(0xFF99F6E4),
    secondary: Color(0xFF38BDF8),
    accent: Color(0xFF10B981),
    navBg: Color(0xFF061013),
    chipBg: Color(0xFF15272D),
    primaryGradient: LinearGradient(
      colors: [Color(0xFF10B981), Color(0xFF14B8A6)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFF2DD4BF), Color(0xFF38BDF8)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardShadow: [
      BoxShadow(
        color: Color(0x3D000000),
        blurRadius: 14,
        offset: Offset(0, 4),
      ),
    ],
    glowShadow: [
      BoxShadow(
        color: Color(0x1F14B8A6),
        blurRadius: 12,
        offset: Offset(0, 4),
      ),
    ],
  );

  static const AppColors nebula = AppColors(
    themeKey: 'nebula',
    isDark: true,
    bg: Color(0xFF0A0812),
    surface: Color(0xFF110E1C),
    card: Color(0xFF181426),
    cardElevated: Color(0xFF211C33),
    text: Color(0xFFFAF5FF),
    subtext: Color(0xFF9F96B5),
    border: Color(0x14FFFFFF),
    divider: Color(0x0FFFFFFF),
    inputBg: Color(0xFF181426),
    primary: Color(0xFFA855F7),
    primaryDark: Color(0xFF9333EA),
    primaryLight: Color(0xFFD8B4FE),
    secondary: Color(0xFFEC4899),
    accent: Color(0xFFF43F5E),
    navBg: Color(0xFF0A0812),
    chipBg: Color(0xFF1E192E),
    primaryGradient: LinearGradient(
      colors: [Color(0xFFA855F7), Color(0xFFEC4899)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFFC084FC), Color(0xFFF43F5E)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardShadow: [
      BoxShadow(
        color: Color(0x3D000000),
        blurRadius: 14,
        offset: Offset(0, 4),
      ),
    ],
    glowShadow: [
      BoxShadow(
        color: Color(0x1FA855F7),
        blurRadius: 12,
        offset: Offset(0, 4),
      ),
    ],
  );

  static const AppColors spring = AppColors(
    themeKey: 'spring',
    isDark: true,
    bg: Color(0xFF07100C),
    surface: Color(0xFF0D1914),
    card: Color(0xFF13221C),
    cardElevated: Color(0xFF1A2D25),
    text: Color(0xFFF2FBF6),
    subtext: Color(0xFF8DA69B),
    border: Color(0x14FFFFFF),
    divider: Color(0x0FFFFFFF),
    inputBg: Color(0xFF13221C),
    primary: Color(0xFF10B981),
    primaryDark: Color(0xFF059669),
    primaryLight: Color(0xFF6EE7B7),
    secondary: Color(0xFFEC4899),
    accent: Color(0xFFF472B6),
    navBg: Color(0xFF07100C),
    chipBg: Color(0xFF162820),
    primaryGradient: LinearGradient(
      colors: [Color(0xFF10B981), Color(0xFF34D399)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFFF472B6), Color(0xFF34D399)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardShadow: [
      BoxShadow(color: Color(0x3D000000), blurRadius: 14, offset: Offset(0, 4)),
    ],
    glowShadow: [
      BoxShadow(color: Color(0x1F10B981), blurRadius: 12, offset: Offset(0, 4)),
    ],
  );

  static const AppColors autumn = AppColors(
    themeKey: 'autumn',
    isDark: true,
    bg: Color(0xFF100B07),
    surface: Color(0xFF18110C),
    card: Color(0xFF211812),
    cardElevated: Color(0xFF2B2018),
    text: Color(0xFFFDF8F3),
    subtext: Color(0xFFAD9D8E),
    border: Color(0x14FFFFFF),
    divider: Color(0x0FFFFFFF),
    inputBg: Color(0xFF211812),
    primary: Color(0xFFF59E0B),
    primaryDark: Color(0xFFD97706),
    primaryLight: Color(0xFFFDE68A),
    secondary: Color(0xFFEA580C),
    accent: Color(0xFFFB923C),
    navBg: Color(0xFF100B07),
    chipBg: Color(0xFF261C15),
    primaryGradient: LinearGradient(
      colors: [Color(0xFFF59E0B), Color(0xFFEA580C)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFFFB923C), Color(0xFFFBBF24)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardShadow: [
      BoxShadow(color: Color(0x3D000000), blurRadius: 14, offset: Offset(0, 4)),
    ],
    glowShadow: [
      BoxShadow(color: Color(0x1FF59E0B), blurRadius: 12, offset: Offset(0, 4)),
    ],
  );

  @override
  ThemeExtension<AppColors> copyWith({
    String? themeKey,
    bool? isDark,
    Color? bg,
    Color? surface,
    Color? card,
    Color? cardElevated,
    Color? text,
    Color? subtext,
    Color? border,
    Color? divider,
    Color? inputBg,
    Color? primary,
    Color? primaryDark,
    Color? primaryLight,
    Color? secondary,
    Color? accent,
    Color? navBg,
    Color? chipBg,
    Color? error,
    Color? success,
    Color? warning,
    LinearGradient? primaryGradient,
    LinearGradient? accentGradient,
    List<BoxShadow>? cardShadow,
    List<BoxShadow>? glowShadow,
  }) {
    return AppColors(
      themeKey: themeKey ?? this.themeKey,
      isDark: isDark ?? this.isDark,
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      card: card ?? this.card,
      cardElevated: cardElevated ?? this.cardElevated,
      text: text ?? this.text,
      subtext: subtext ?? this.subtext,
      border: border ?? this.border,
      divider: divider ?? this.divider,
      inputBg: inputBg ?? this.inputBg,
      primary: primary ?? this.primary,
      primaryDark: primaryDark ?? this.primaryDark,
      primaryLight: primaryLight ?? this.primaryLight,
      secondary: secondary ?? this.secondary,
      accent: accent ?? this.accent,
      navBg: navBg ?? this.navBg,
      chipBg: chipBg ?? this.chipBg,
      error: error ?? this.error,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      primaryGradient: primaryGradient ?? this.primaryGradient,
      accentGradient: accentGradient ?? this.accentGradient,
      cardShadow: cardShadow ?? this.cardShadow,
      glowShadow: glowShadow ?? this.glowShadow,
    );
  }

  @override
  ThemeExtension<AppColors> lerp(
      covariant ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      themeKey: t < 0.5 ? themeKey : other.themeKey,
      isDark: t < 0.5 ? isDark : other.isDark,
      bg: Color.lerp(bg, other.bg, t) ?? bg,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      card: Color.lerp(card, other.card, t) ?? card,
      cardElevated:
          Color.lerp(cardElevated, other.cardElevated, t) ?? cardElevated,
      text: Color.lerp(text, other.text, t) ?? text,
      subtext: Color.lerp(subtext, other.subtext, t) ?? subtext,
      border: Color.lerp(border, other.border, t) ?? border,
      divider: Color.lerp(divider, other.divider, t) ?? divider,
      inputBg: Color.lerp(inputBg, other.inputBg, t) ?? inputBg,
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      primaryDark: Color.lerp(primaryDark, other.primaryDark, t) ?? primaryDark,
      primaryLight:
          Color.lerp(primaryLight, other.primaryLight, t) ?? primaryLight,
      secondary: Color.lerp(secondary, other.secondary, t) ?? secondary,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      navBg: Color.lerp(navBg, other.navBg, t) ?? navBg,
      chipBg: Color.lerp(chipBg, other.chipBg, t) ?? chipBg,
      error: Color.lerp(error, other.error, t) ?? error,
      success: Color.lerp(success, other.success, t) ?? success,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      primaryGradient: t < 0.5 ? primaryGradient : other.primaryGradient,
      accentGradient: t < 0.5 ? accentGradient : other.accentGradient,
      cardShadow: t < 0.5 ? cardShadow : other.cardShadow,
      glowShadow: t < 0.5 ? glowShadow : other.glowShadow,
    );
  }
}

class AppTheme {
  static const primaryColor = Color(0xFF10D466);
  static const primaryDark = Color(0xFF0B9850);
  static const primaryLight = Color(0xFFA8F1C7);

  static const accentPink = Color(0xFFE1306C);
  static const accentOrange = Color(0xFFFCAF45);
  static const accentPurple = Color(0xFF833AB4);
  static const twitterBlue = Color(0xFF1DA1F2);

  static const errorColor = Color(0xFFFF3D71);
  static const successColor = Color(0xFF10D466);
  static const warningColor = Color(0xFFF59E0B);

  static const primaryGradient = LinearGradient(
    colors: [Color(0xFF1ADD75), Color(0xFF10D466)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const twitterGradient = LinearGradient(
    colors: [Color(0xFF1DA1F2), Color(0xFF14171A)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const accentGradient = LinearGradient(
    colors: [Color(0xFF8FE9B4), Color(0xFF10D466)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static AppColors colors(BuildContext context) => AppColors.of(context);

  static List<BoxShadow> get lightShadow => AppColors.light.cardShadow;
  static List<BoxShadow> get cardShadow => AppColors.dark.cardShadow;
  static List<BoxShadow> get darkShadow => AppColors.dark.cardShadow;
  static List<BoxShadow> get elevatedShadow => AppColors.dark.glowShadow;

  static const double spaceXS = 4.0;
  static const double spaceS = 8.0;
  static const double spaceM = 12.0;
  static const double spaceL = 16.0;
  static const double spaceXL = 24.0;
  static const double spaceXXL = 32.0;
  static const double spaceXXXL = 48.0;

  static const double radiusSmall = 8.0;
  static const double radiusMedium = 12.0;
  static const double radiusLarge = 16.0;
  static const double radiusXLarge = 20.0;
  static const double radiusRound = 999.0;

  static const Duration animFast = Duration(milliseconds: 150);
  static const Duration animNormal = Duration(milliseconds: 250);
  static const Duration animSlow = Duration(milliseconds: 350);
  static const Duration animSpring = Duration(milliseconds: 500);

  static const Color lightBg = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFF7F9FA);
  static const Color lightText = Color(0xFF0F1419);
  static const Color lightSubtext = Color(0xFF536471);
  static const Color lightBorder = Color(0x140F1419);
  static const Color lightDivider = Color(0x0F0F1419);
  static const Color lightInputBg = Color(0xFFF7F9FA);
  static Color get lightInput => lightInputBg;
  static Color get accentColor => primaryColor;

  static const Color darkBg = Color(0xFF000000);
  static const Color darkSurface = Color(0xFF0A0C0F);
  static const Color darkCard = Color(0xFF111418);
  static const Color darkText = Color(0xFFF5F7FA);
  static const Color darkSubtext = Color(0xFF8B98A5);
  static const Color darkBorder = Color(0x14FFFFFF);
  static const Color darkDivider = Color(0x0FFFFFFF);
  static const Color darkInputBg = Color(0xFF111418);
  static const Color darkNavBg = Color(0xFF000000);
  static Color get darkInput => darkInputBg;

  static const Color midnightBg = Color(0xFF060913);
  static const Color midnightSurface = Color(0xFF0B1020);
  static const Color midnightCard = Color(0xFF10162A);
  static const Color midnightText = Color(0xFFF1F5F9);
  static const Color midnightSubtext = Color(0xFF8D9CB2);
  static const Color midnightBorder = Color(0x14FFFFFF);
  static const Color midnightDivider = Color(0x0FFFFFFF);
  static const Color midnightInputBg = Color(0xFF10162A);
  static const Color midnightNavBg = Color(0xFF060913);

  static const Color cyberpunkBg = Color(0xFF090A0F);
  static const Color cyberpunkSurface = Color(0xFF0F1118);
  static const Color cyberpunkCard = Color(0xFF151821);
  static const Color cyberpunkText = Color(0xFFF8FAFC);
  static const Color cyberpunkSubtext = Color(0xFF94A0B8);
  static const Color cyberpunkBorder = Color(0x14FFFFFF);
  static const Color cyberpunkDivider = Color(0x0FFFFFFF);
  static const Color cyberpunkInputBg = Color(0xFF151821);
  static const Color cyberpunkNavBg = Color(0xFF090A0F);

  static const Color sunsetBg = Color(0xFF0F0A10);
  static const Color sunsetSurface = Color(0xFF161018);
  static const Color sunsetCard = Color(0xFF1D1520);
  static const Color sunsetText = Color(0xFFFAF5F7);
  static const Color sunsetSubtext = Color(0xFFA899A6);
  static const Color sunsetBorder = Color(0x14FFFFFF);
  static const Color sunsetDivider = Color(0x0FFFFFFF);
  static const Color sunsetInputBg = Color(0xFF1D1520);
  static const Color sunsetNavBg = Color(0xFF0F0A10);
  static const Color sunsetAccent = Color(0xFFFF6B4A);

  static ThemeData _buildTheme(AppColors colors) {
    final brightness = colors.isDark ? Brightness.dark : Brightness.light;
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      extensions: [colors],
      scaffoldBackgroundColor: colors.bg,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: colors.primary,
        onPrimary: colors.onPrimary,
        secondary: colors.secondary,
        onSecondary: Colors.white,
        error: colors.error,
        onError: Colors.white,
        surface: colors.surface,
        onSurface: colors.text,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        foregroundColor: colors.text,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        shadowColor:
            Colors.black.withValues(alpha: colors.isDark ? 0.14 : 0.05),
        titleTextStyle: TextStyle(
          color: colors.text,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
        iconTheme: IconThemeData(color: colors.text),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: colors.navBg,
        selectedItemColor: colors.primary,
        unselectedItemColor: colors.subtext.withValues(alpha: 0.72),
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        showSelectedLabels: false,
        showUnselectedLabels: false,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: colors.card,
        shadowColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.inputBg,
        hintStyle: TextStyle(
            color: colors.subtext.withValues(alpha: 0.65), fontSize: 14.5),
        labelStyle: TextStyle(color: colors.subtext, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.error, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.error, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.text,
          side: BorderSide(color: colors.border, width: 1),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
      ),
      textTheme: TextTheme(
        displayLarge: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w900,
            color: colors.text,
            letterSpacing: -1),
        displayMedium: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: colors.text,
            letterSpacing: -0.5),
        headlineLarge: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: colors.text,
            letterSpacing: -0.5),
        headlineMedium: TextStyle(
            fontSize: 20, fontWeight: FontWeight.w700, color: colors.text),
        titleLarge: TextStyle(
            fontSize: 18, fontWeight: FontWeight.w700, color: colors.text),
        titleMedium: TextStyle(
            fontSize: 16, fontWeight: FontWeight.w600, color: colors.text),
        bodyLarge: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w400,
            color: colors.text,
            height: 1.5),
        bodyMedium: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: colors.text,
            height: 1.5),
        bodySmall: TextStyle(
            fontSize: 12, fontWeight: FontWeight.w400, color: colors.subtext),
        labelLarge: TextStyle(
            fontSize: 14, fontWeight: FontWeight.w600, color: colors.text),
        labelSmall: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: colors.subtext,
            letterSpacing: 0.5),
      ),
      dividerTheme: DividerThemeData(
        color: colors.divider,
        thickness: 1,
        space: 1,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colors.chipBg,
        selectedColor: colors.primary.withValues(alpha: 0.14),
        labelStyle: TextStyle(color: colors.subtext, fontSize: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusRound),
        ),
        side: BorderSide(color: colors.border),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.card,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor:
            Colors.black.withValues(alpha: colors.isDark ? 0.35 : 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: colors.border),
        ),
        titleTextStyle: TextStyle(
          color: colors.text,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.35,
        ),
        contentTextStyle: TextStyle(color: colors.subtext, height: 1.45),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        modalBackgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: false,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colors.cardElevated,
        contentTextStyle: TextStyle(color: colors.text, fontSize: 14),
        actionTextColor: colors.primaryLight,
        elevation: 4,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.border),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.cardElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.border),
        ),
        textStyle: TextStyle(color: colors.text, fontSize: 14),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: colors.cardElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.border),
        ),
        textStyle: TextStyle(color: colors.text, fontSize: 12),
        waitDuration: const Duration(milliseconds: 450),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colors.subtext,
        textColor: colors.text,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        minLeadingWidth: 40,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: colors.primary,
        unselectedLabelColor: colors.subtext,
        indicatorColor: colors.primary,
        dividerColor: colors.divider,
        indicatorSize: TabBarIndicatorSize.label,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        unselectedLabelStyle:
            const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colors.primary,
        linearTrackColor: colors.primary.withValues(alpha: 0.14),
        circularTrackColor: colors.primary.withValues(alpha: 0.14),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        elevation: 4,
        highlightElevation: 7,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
  }

  static ThemeData get lightTheme => _buildTheme(AppColors.light);
  static ThemeData get darkTheme => _buildTheme(AppColors.dark);
  static ThemeData get midnightTheme => _buildTheme(AppColors.midnight);
  static ThemeData get cyberpunkTheme => _buildTheme(AppColors.cyberpunk);
  static ThemeData get sunsetTheme => _buildTheme(AppColors.sunset);
  static ThemeData get auroraTheme => _buildTheme(AppColors.aurora);
  static ThemeData get nebulaTheme => _buildTheme(AppColors.nebula);
  static ThemeData get springTheme => _buildTheme(AppColors.spring);
  static ThemeData get autumnTheme => _buildTheme(AppColors.autumn);

  static ThemeData getTheme(String key) {
    switch (key) {
      case 'light':
        return lightTheme;
      case 'midnight':
        return midnightTheme;
      case 'cyberpunk':
        return cyberpunkTheme;
      case 'sunset':
        return sunsetTheme;
      case 'aurora':
        return auroraTheme;
      case 'nebula':
        return nebulaTheme;
      case 'spring':
      case 'primavera':
        return springTheme;
      case 'autumn':
      case 'otono':
        return autumnTheme;
      case 'dark':
      default:
        return darkTheme;
    }
  }

  static String formatCount(int count) {
    if (count >= 1000000) return '${(count / 1000000).toStringAsFixed(1)}M';
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return '$count';
  }
}

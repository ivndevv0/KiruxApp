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
    final darkContrast = (luminance + 0.05) /
        (darkForeground.computeLuminance() + 0.05);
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
    bg: Color(0xFFF1FCF5),
    surface: Color(0xFFFCFFFD),
    card: Color(0xFFF6FCF8),
    cardElevated: Color(0xFFE8F7ED),
    text: Color(0xFF17251B),
    subtext: Color(0xFF586B5D),
    border: Color(0xFFCFE7D7),
    divider: Color(0xFFDFF0E5),
    inputBg: Color(0xFFECF8F0),
    primary: Color(0xFF10D466),
    primaryDark: Color(0xFF0B9850),
    primaryLight: Color(0xFFA8F1C7),
    secondary: Color(0xFF833AB4),
    accent: Color(0xFF10D466),
    navBg: Color(0xFFFAFEFB),
    chipBg: Color(0xFFE2F6E9),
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
        color: Color(0x0F000000),
        blurRadius: 16,
        offset: Offset(0, 4),
      ),
      BoxShadow(
        color: Color(0x08000000),
        blurRadius: 6,
        offset: Offset(0, 2),
      ),
    ],
    glowShadow: [
      BoxShadow(
        color: Color(0x3310D466),
        blurRadius: 18,
        offset: Offset(0, 6),
      ),
    ],
  );

  static const AppColors dark = AppColors(
    themeKey: 'dark',
    isDark: true,
    bg: Color(0xFF0A100D),
    surface: Color(0xFF101914),
    card: Color(0xFF141E17),
    cardElevated: Color(0xFF1B2920),
    text: Color(0xFFEDF5EF),
    subtext: Color(0xFF9AA99D),
    border: Color(0xFF29382E),
    divider: Color(0xFF1E2A22),
    inputBg: Color(0xFF0D1510),
    primary: Color(0xFF10D466),
    primaryDark: Color(0xFF12BA5D),
    primaryLight: Color(0xFF8DEEB5),
    secondary: Color(0xFF833AB4),
    accent: Color(0xFF10D466),
    navBg: Color(0xFF0A100D),
    chipBg: Color(0xFF1B2920),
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
        color: Color(0x80000000),
        blurRadius: 20,
        offset: Offset(0, 6),
      ),
    ],
    glowShadow: [
      BoxShadow(
        color: Color(0x3310D466),
        blurRadius: 20,
        offset: Offset(0, 6),
      ),
    ],
  );

  static const AppColors midnight = AppColors(
    themeKey: 'midnight',
    isDark: true,
    bg: Color(0xFF030712),
    surface: Color(0xFF0A0F24),
    card: Color(0xFF0F1738),
    cardElevated: Color(0xFF16224E),
    text: Color(0xFFF1F5F9),
    subtext: Color(0xFF94A3B8),
    border: Color(0xFF1E2E5C),
    divider: Color(0xFF131F40),
    inputBg: Color(0xFF050917),
    primary: Color(0xFF0369A1),
    primaryDark: Color(0xFF075985),
    primaryLight: Color(0xFF7DD3FC),
    secondary: Color(0xFF818CF8),
    accent: Color(0xFF60A5FA),
    navBg: Color(0xFF030712),
    chipBg: Color(0xFF101C42),
    primaryGradient: LinearGradient(
      colors: [Color(0xFF0369A1), Color(0xFF4338CA)],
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
        color: Color(0x66030712),
        blurRadius: 18,
        offset: Offset(0, 4),
      ),
    ],
    glowShadow: [
      BoxShadow(
        color: Color(0x6638BDF8),
        blurRadius: 22,
        offset: Offset(0, 6),
      ),
    ],
  );

  static const AppColors cyberpunk = AppColors(
    themeKey: 'cyberpunk',
    isDark: true,
    bg: Color(0xFF07080C),
    surface: Color(0xFF10121A),
    card: Color(0xFF151824),
    cardElevated: Color(0xFF1E2233),
    text: Color(0xFFF8FAFC),
    subtext: Color(0xFFFFE600),
    border: Color(0xFF2C3147),
    divider: Color(0xFF1C2030),
    inputBg: Color(0xFF0B0C12),
    primary: Color(0xFFFFE600),
    primaryDark: Color(0xFFE6CF00),
    primaryLight: Color(0xFFFFF176),
    secondary: Color(0xFFFF007F),
    accent: Color(0xFF00F0FF),
    navBg: Color(0xFF07080C),
    chipBg: Color(0xFF1A1D2B),
    primaryGradient: LinearGradient(
      colors: [Color(0xFFFFE600), Color(0xFFFF007F)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFF00F0FF), Color(0xFFFFE600)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardShadow: [
      BoxShadow(
        color: Color(0x35FFE600),
        blurRadius: 16,
        offset: Offset(0, 4),
      ),
    ],
    glowShadow: [
      BoxShadow(
        color: Color(0x66FFE600),
        blurRadius: 24,
        offset: Offset(0, 6),
      ),
    ],
  );

  static const AppColors sunset = AppColors(
    themeKey: 'sunset',
    isDark: true,
    bg: Color(0xFF120914),
    surface: Color(0xFF1D1022),
    card: Color(0xFF291530),
    cardElevated: Color(0xFF381C42),
    text: Color(0xFFFFF1F2),
    subtext: Color(0xFFFDA4AF),
    border: Color(0xFF4C2257),
    divider: Color(0xFF36163F),
    inputBg: Color(0xFF0E0610),
    primary: Color(0xFFFF6B4A),
    primaryDark: Color(0xFFE04825),
    primaryLight: Color(0xFFFFA07A),
    secondary: Color(0xFF9D4EDD),
    accent: Color(0xFFFFB703),
    navBg: Color(0xFF120914),
    chipBg: Color(0xFF301639),
    primaryGradient: LinearGradient(
      colors: [Color(0xFFFF7A00), Color(0xFFFF2E93), Color(0xFF9D4EDD)],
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
        color: Color(0x40FF6B4A),
        blurRadius: 16,
        offset: Offset(0, 4),
      ),
    ],
    glowShadow: [
      BoxShadow(
        color: Color(0x80FF6B4A),
        blurRadius: 24,
        offset: Offset(0, 6),
      ),
    ],
  );

  static const AppColors aurora = AppColors(
    themeKey: 'aurora',
    isDark: true,
    bg: Color(0xFF021418),
    surface: Color(0xFF052229),
    card: Color(0xFF0A303A),
    cardElevated: Color(0xFF10404D),
    text: Color(0xFFE6FFFA),
    subtext: Color(0xFF5EEAD4),
    border: Color(0xFF134E5E),
    divider: Color(0xFF0E3B47),
    inputBg: Color(0xFF021014),
    primary: Color(0xFF14B8A6),
    primaryDark: Color(0xFF0D9488),
    primaryLight: Color(0xFF5EEAD4),
    secondary: Color(0xFF38BDF8),
    accent: Color(0xFF10B981),
    navBg: Color(0xFF021418),
    chipBg: Color(0xFF0C3742),
    primaryGradient: LinearGradient(
      colors: [Color(0xFF10B981), Color(0xFF14B8A6), Color(0xFF0284C7)],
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
        color: Color(0x3514B8A6),
        blurRadius: 16,
        offset: Offset(0, 4),
      ),
    ],
    glowShadow: [
      BoxShadow(
        color: Color(0x6614B8A6),
        blurRadius: 24,
        offset: Offset(0, 6),
      ),
    ],
  );

  static const AppColors nebula = AppColors(
    themeKey: 'nebula',
    isDark: true,
    bg: Color(0xFF090514),
    surface: Color(0xFF130B26),
    card: Color(0xFF1B1036),
    cardElevated: Color(0xFF26164C),
    text: Color(0xFFFDF4FF),
    subtext: Color(0xFFD8B4FE),
    border: Color(0xFF3B1F6E),
    divider: Color(0xFF29154F),
    inputBg: Color(0xFF070310),
    primary: Color(0xFFA855F7),
    primaryDark: Color(0xFF9333EA),
    primaryLight: Color(0xFFC084FC),
    secondary: Color(0xFFEC4899),
    accent: Color(0xFFF43F5E),
    navBg: Color(0xFF090514),
    chipBg: Color(0xFF231342),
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
        color: Color(0x35A855F7),
        blurRadius: 16,
        offset: Offset(0, 4),
      ),
    ],
    glowShadow: [
      BoxShadow(
        color: Color(0x66A855F7),
        blurRadius: 24,
        offset: Offset(0, 6),
      ),
    ],
  );

  static const AppColors spring = AppColors(
    themeKey: 'spring',
    isDark: true,
    bg: Color(0xFF04140D),
    surface: Color(0xFF0A2218),
    card: Color(0xFF0E3022),
    cardElevated: Color(0xFF14402E),
    text: Color(0xFFF0FDF4),
    subtext: Color(0xFF86EFAC),
    border: Color(0xFF166534),
    divider: Color(0xFF0F3E28),
    inputBg: Color(0xFF02100A),
    primary: Color(0xFF10B981),
    primaryDark: Color(0xFF059669),
    primaryLight: Color(0xFF6EE7B7),
    secondary: Color(0xFFEC4899),
    accent: Color(0xFFF472B6),
    navBg: Color(0xFF04140D),
    chipBg: Color(0xFF0F3B27),
    primaryGradient: LinearGradient(
      colors: [Color(0xFF10B981), Color(0xFFEC4899)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFFF472B6), Color(0xFF34D399)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardShadow: [
      BoxShadow(color: Color(0x3510B981), blurRadius: 16, offset: Offset(0, 4)),
    ],
    glowShadow: [
      BoxShadow(color: Color(0x6610B981), blurRadius: 24, offset: Offset(0, 6)),
    ],
  );

  static const AppColors autumn = AppColors(
    themeKey: 'autumn',
    isDark: true,
    bg: Color(0xFF150A03),
    surface: Color(0xFF221106),
    card: Color(0xFF321A0A),
    cardElevated: Color(0xFF43230E),
    text: Color(0xFFFFFBEB),
    subtext: Color(0xFFFCD34D),
    border: Color(0xFF78350F),
    divider: Color(0xFF451A03),
    inputBg: Color(0xFF0E0602),
    primary: Color(0xFFF59E0B),
    primaryDark: Color(0xFFD97706),
    primaryLight: Color(0xFFFDE68A),
    secondary: Color(0xFFEA580C),
    accent: Color(0xFFFB923C),
    navBg: Color(0xFF150A03),
    chipBg: Color(0xFF3D1F0C),
    primaryGradient: LinearGradient(
      colors: [Color(0xFFF59E0B), Color(0xFFDC2626)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFFFB923C), Color(0xFFFBBF24)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardShadow: [
      BoxShadow(color: Color(0x35F59E0B), blurRadius: 16, offset: Offset(0, 4)),
    ],
    glowShadow: [
      BoxShadow(color: Color(0x66F59E0B), blurRadius: 24, offset: Offset(0, 6)),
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

  static const Color lightBg = Color(0xFFF1FCF5);
  static const Color lightSurface = Color(0xFFFCFFFD);
  static const Color lightCard = Color(0xFFF6FCF8);
  static const Color lightText = Color(0xFF17251B);
  static const Color lightSubtext = Color(0xFF586B5D);
  static const Color lightBorder = Color(0xFFCFE7D7);
  static const Color lightDivider = Color(0xFFDFF0E5);
  static const Color lightInputBg = Color(0xFFECF8F0);
  static Color get lightInput => lightInputBg;
  static Color get accentColor => primaryColor;

  static const Color darkBg = Color(0xFF0D1117);
  static const Color darkSurface = Color(0xFF161B22);
  static const Color darkCard = Color(0xFF161B22);
  static const Color darkText = Color(0xFFF0F6FC);
  static const Color darkSubtext = Color(0xFF8B949E);
  static const Color darkBorder = Color(0xFF30363D);
  static const Color darkDivider = Color(0xFF21262D);
  static const Color darkInputBg = Color(0xFF0D1117);
  static const Color darkNavBg = Color(0xFF0D1117);
  static Color get darkInput => darkInputBg;

  static const Color midnightBg = Color(0xFF080C14);
  static const Color midnightSurface = Color(0xFF0E1420);
  static const Color midnightCard = Color(0xFF111827);
  static const Color midnightText = Color(0xFFE2E8F5);
  static const Color midnightSubtext = Color(0xFF7C8FA8);
  static const Color midnightBorder = Color(0xFF1E2D42);
  static const Color midnightDivider = Color(0xFF152235);
  static const Color midnightInputBg = Color(0xFF080C14);
  static const Color midnightNavBg = Color(0xFF080C14);

  static const Color cyberpunkBg = Color(0xFF000000);
  static const Color cyberpunkSurface = Color(0xFF0A0F0D);
  static const Color cyberpunkCard = Color(0xFF0F1814);
  static const Color cyberpunkText = Color(0xFFE6FFF2);
  static const Color cyberpunkSubtext = Color(0xFF00E676);
  static const Color cyberpunkBorder = Color(0xFF004D25);
  static const Color cyberpunkDivider = Color(0xFF002914);
  static const Color cyberpunkInputBg = Color(0xFF050A07);
  static const Color cyberpunkNavBg = Color(0xFF000000);

  static const Color sunsetBg = Color(0xFF0D0A1A);
  static const Color sunsetSurface = Color(0xFF17122B);
  static const Color sunsetCard = Color(0xFF1E1738);
  static const Color sunsetText = Color(0xFFFDF2F8);
  static const Color sunsetSubtext = Color(0xFFA78BFA);
  static const Color sunsetBorder = Color(0xFF382A5E);
  static const Color sunsetDivider = Color(0xFF281D45);
  static const Color sunsetInputBg = Color(0xFF0D0A1A);
  static const Color sunsetNavBg = Color(0xFF0D0A1A);
  static const Color sunsetAccent = Color(0xFFFF5376);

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
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        shadowColor:
            Colors.black.withValues(alpha: colors.isDark ? 0.18 : 0.06),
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
        unselectedItemColor: colors.subtext.withValues(alpha: 0.7),
        type: BottomNavigationBarType.fixed,
        elevation: 12,
        showSelectedLabels: false,
        showUnselectedLabels: false,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: colors.card,
        shadowColor:
            Colors.black.withValues(alpha: colors.isDark ? 0.45 : 0.08),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
              color:
                  colors.border.withValues(alpha: colors.isDark ? 0.72 : 0.9),
              width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.inputBg,
        hintStyle: TextStyle(
            color: colors.subtext.withValues(alpha: 0.65), fontSize: 14.5),
        labelStyle: TextStyle(color: colors.subtext, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: colors.border.withValues(alpha: 0.78)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: colors.border.withValues(alpha: 0.78)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: colors.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: colors.error, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: colors.error, width: 1.6),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          elevation: colors.isDark ? 3 : 0,
          shadowColor: colors.primary.withValues(alpha: 0.35),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.primary,
          side: BorderSide(
              color: colors.primary.withValues(alpha: 0.6), width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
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
        labelStyle: TextStyle(color: colors.subtext, fontSize: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusRound),
        ),
        side: BorderSide(color: colors.border),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.card,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shadowColor:
            Colors.black.withValues(alpha: colors.isDark ? 0.38 : 0.12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: TextStyle(
          color: colors.text,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.35,
        ),
        contentTextStyle: TextStyle(color: colors.subtext, height: 1.45),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        modalBackgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: colors.border,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          side: BorderSide(color: colors.border.withValues(alpha: 0.65)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colors.cardElevated,
        contentTextStyle: TextStyle(color: colors.text, fontSize: 14),
        actionTextColor: colors.primaryLight,
        elevation: 8,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.cardElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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

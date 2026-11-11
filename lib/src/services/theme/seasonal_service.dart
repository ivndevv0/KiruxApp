import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum SeasonalThemeType {
  spring,
  summer,
  autumn,
  winter,

  newYear,
  valentines,
  mothersDay,
  fathersDay,
  halloween,
  dayOfDead,
  christmas,
}

class SeasonalEvent {
  final SeasonalThemeType type;
  final String title;
  final String emoji;
  final String description;
  final List<Color> accentColors;

  const SeasonalEvent({
    required this.type,
    required this.title,
    required this.emoji,
    required this.description,
    required this.accentColors,
  });
}

class SeasonalService {
  static const String _prefKeyEnabled = 'kirux_seasonal_effects_enabled';
  static const String _prefKeyHemisphere = 'kirux_hemisphere_preference';

  static bool _isEnabled = true;
  static String _hemispherePref = 'auto';

  static bool get isEnabled => _isEnabled;
  static String get hemispherePref => _hemispherePref;

  static const Set<String> _southernHemisphereCountries = {
    'AR',
    'CL',
    'UY',
    'PY',
    'BR',
    'BO',
    'PE',
    'AU',
    'NZ',
    'ZA',
    'NA',
    'ZW',
    'BW',
    'MZ',
    'MG',
    'AO',
  };

  static final ValueNotifier<bool> isEnabledNotifier = ValueNotifier<bool>(true);

  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isEnabled = prefs.getBool(_prefKeyEnabled) ?? true;
      _hemispherePref = prefs.getString(_prefKeyHemisphere) ?? 'auto';
      isEnabledNotifier.value = _isEnabled;
    } catch (_) {}
  }

  static Future<void> setEnabled(bool enabled) async {
    _isEnabled = enabled;
    isEnabledNotifier.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKeyEnabled, enabled);
    } catch (_) {}
  }

  static Future<void> setHemisphere(String hemisphere) async {
    _hemispherePref = hemisphere;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKeyHemisphere, hemisphere);
    } catch (_) {}
  }

  static bool isSouthernHemisphere([BuildContext? context]) {
    if (_hemispherePref == 'south') return true;
    if (_hemispherePref == 'north') return false;

    try {
      final locale = ui.PlatformDispatcher.instance.locale;
      final countryCode = locale.countryCode?.toUpperCase();
      if (countryCode != null && _southernHemisphereCountries.contains(countryCode)) {
        return true;
      }
    } catch (_) {}
    return false;
  }

  static SeasonalEvent getCurrentEvent([DateTime? customDate, BuildContext? context]) {
    final now = customDate ?? DateTime.now();
    final month = now.month;
    final day = now.day;
    final isSouth = isSouthernHemisphere(context);

    
    if ((month == 12 && day == 31) || (month == 1 && day <= 2)) {
      return const SeasonalEvent(
        type: SeasonalThemeType.newYear,
        title: 'Año Nuevo',
        emoji: '🎉',
        description: '¡Feliz y próspero Año Nuevo en Kirux!',
        accentColors: [Color(0xFFFFD700), Color(0xFFFF69B4), Color(0xFF00FFFF)],
      );
    }

    if (month == 12 && day >= 20 && day <= 26) {
      return const SeasonalEvent(
        type: SeasonalThemeType.christmas,
        title: 'Navidad',
        emoji: '🎄',
        description: '¡Felices fiestas y cálidos deseos!',
        accentColors: [Color(0xFFE53935), Color(0xFF43A047), Color(0xFFFFD700)],
      );
    }

    if ((month == 10 && day >= 28) || (month == 11 && day <= 2)) {
      if (month == 11 && (day == 1 || day == 2)) {
        return const SeasonalEvent(
          type: SeasonalThemeType.dayOfDead,
          title: 'Día de Muertos',
          emoji: '🏵️',
          description: 'Honrando la memoria y tradición con cempasúchil.',
          accentColors: [Color(0xFFFF9800), Color(0xFF9C27B0), Color(0xFFFFEB3B)],
        );
      }
      return const SeasonalEvent(
        type: SeasonalThemeType.halloween,
        title: 'Halloween',
        emoji: '🎃',
        description: '¡Noche de misterio y calabazas!',
        accentColors: [Color(0xFFFF6D00), Color(0xFF7B1FA2), Color(0xFF212121)],
      );
    }

    if (month == 2 && day >= 13 && day <= 15) {
      return const SeasonalEvent(
        type: SeasonalThemeType.valentines,
        title: 'San Valentín',
        emoji: '❤️',
        description: 'Celebrando el amor y la amistad.',
        accentColors: [Color(0xFFFF4081), Color(0xFFE91E63), Color(0xFFFF80AB)],
      );
    }

    if (month == 5 && day >= 8 && day <= 14) {
      return const SeasonalEvent(
        type: SeasonalThemeType.mothersDay,
        title: 'Día de la Madre',
        emoji: '💐',
        description: 'Celebrando con amor y flores a todas las madres.',
        accentColors: [Color(0xFFF06292), Color(0xFFBA68C8), Color(0xFFFFD54F)],
      );
    }

    if ((month == 3 && day == 19) || (month == 6 && day >= 15 && day <= 21)) {
      return const SeasonalEvent(
        type: SeasonalThemeType.fathersDay,
        title: 'Día del Padre',
        emoji: '👔',
        description: 'Un homenaje especial a todos los padres.',
        accentColors: [Color(0xFF1E88E5), Color(0xFF00ACC1), Color(0xFF3949AB)],
      );
    }


    final dayOfYear = (month * 100) + day;

    if (dayOfYear >= 321 && dayOfYear <= 620) {
      return isSouth ? _autumnEvent() : _springEvent();
    } else if (dayOfYear >= 621 && dayOfYear <= 922) {
      return isSouth ? _winterEvent() : _summerEvent();
    } else if (dayOfYear >= 923 && dayOfYear <= 1220) {
      return isSouth ? _springEvent() : _autumnEvent();
    } else {
      return isSouth ? _summerEvent() : _winterEvent();
    }
  }

  static SeasonalEvent _springEvent() => const SeasonalEvent(
    type: SeasonalThemeType.spring,
    title: 'Primavera',
    emoji: '🌸',
    description: 'Tiempo de floración y renovación.',
    accentColors: [Color(0xFFFF80AB), Color(0xFF81C784), Color(0xFFFFF59D)],
  );

  static SeasonalEvent _summerEvent() => const SeasonalEvent(
    type: SeasonalThemeType.summer,
    title: 'Verano',
    emoji: '☀️',
    description: 'Días soleados, cálidos y vibrantes.',
    accentColors: [Color(0xFFFFB300), Color(0xFFFF7043), Color(0xFF29B6F6)],
  );

  static SeasonalEvent _autumnEvent() => const SeasonalEvent(
    type: SeasonalThemeType.autumn,
    title: 'Otoño',
    emoji: '🍂',
    description: 'Hojas doradas y suave brisa otoñal.',
    accentColors: [Color(0xFFFF8F00), Color(0xFFD84315), Color(0xFF8D6E63)],
  );

  static SeasonalEvent _winterEvent() => const SeasonalEvent(
    type: SeasonalThemeType.winter,
    title: 'Invierno',
    emoji: '❄️',
    description: 'Copos de nieve y calma invernal.',
    accentColors: [Color(0xFF80D8FF), Color(0xFFB388FF), Color(0xFFE0F7FA)],
  );
}

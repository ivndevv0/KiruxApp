import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../theme/app_theme.dart';

const String kThemeLight = 'light';
const String kThemeDark = 'dark';
const String kThemeMidnight = 'midnight';
const String kThemeCyberpunk = 'cyberpunk';
const String kThemeSunset = 'sunset';
const String kThemeAurora = 'aurora';
const String kThemeNebula = 'nebula';
const String kThemeSpring = 'spring';
const String kThemeAutumn = 'autumn';

class ThemeProvider extends ChangeNotifier {
  String _themeKey = kThemeLight;

  String get themeKey => _themeKey;

  bool get isDark => _themeKey != kThemeLight;

  ThemeMode get themeMode =>
      _themeKey == kThemeLight ? ThemeMode.light : ThemeMode.dark;

  bool get useMidnight => _themeKey == kThemeMidnight;
  bool get useCyberpunk => _themeKey == kThemeCyberpunk;
  bool get useSunset => _themeKey == kThemeSunset;
  bool get useAurora => _themeKey == kThemeAurora;
  bool get useNebula => _themeKey == kThemeNebula;
  bool get useSpring => _themeKey == kThemeSpring;
  bool get useAutumn => _themeKey == kThemeAutumn;

  ThemeData get currentThemeData => AppTheme.getTheme(_themeKey);

  ThemeProvider({String? initialKey}) {
    if (initialKey != null) {
      _themeKey = initialKey;
    } else {
      _load();
    }
  }

  static Future<ThemeProvider> create() async {
    final prefs = await SharedPreferences.getInstance();
    final savedKey = prefs.getString('theme_key') ?? kThemeLight;
    return ThemeProvider(initialKey: savedKey);
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _themeKey = prefs.getString('theme_key') ?? kThemeLight;
    notifyListeners();
  }

  Future<void> setTheme(String key) async {
    _themeKey = key;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_key', key);
    await prefs.setBool('dark_mode', key != kThemeLight);
    notifyListeners();
  }

  Future<void> toggle() async {
    await setTheme(_themeKey == kThemeLight ? kThemeDark : kThemeLight);
  }

  Future<void> setDark(bool val) async {
    await setTheme(val ? kThemeDark : kThemeLight);
  }
}

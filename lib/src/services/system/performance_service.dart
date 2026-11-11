import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum PerformanceTier {
  low,
  medium,
  high,
}

class PerformanceService extends ChangeNotifier {
  static PerformanceService? _instance;
  static PerformanceService get instance =>
      _instance ??= PerformanceService._();
  PerformanceService._();

  PerformanceTier _tier = PerformanceTier.high;
  bool _initialized = false;
  static const _prefKeyTier = 'kirux_perf_tier';
  static const _prefKeyAnimations = 'kirux_perf_animations';
  static const _prefKeyBlur = 'kirux_perf_blur';
  static const _prefKeyShadows = 'kirux_perf_shadows';
  static const _prefKeyParallax = 'kirux_perf_parallax';
  static const _prefKeySpin = 'kirux_perf_spin';
  static const _prefKeyDataSaver = 'kirux_perf_data_saver';
  static const _prefKeyHaptics = 'kirux_perf_haptics';

  bool _animationsEnabled = true;
  bool _enableBlur = true;
  bool _enableShadows = true;
  bool _enableParallax = true;
  bool _enableSpinAnimations = true;
  bool _dataSaver = false;
  bool _haptics = true;

  PerformanceTier get tier => _tier;
  bool get initialized => _initialized;

  bool get animationsEnabled => _animationsEnabled;
  bool get enableBlur => _enableBlur && _tier != PerformanceTier.low;
  bool get enableShadows => _enableShadows && _tier != PerformanceTier.low;
  bool get enableParallax => _enableParallax && _tier == PerformanceTier.high;
  bool get enableSpinAnimations => _enableSpinAnimations && _animationsEnabled;
  bool get dataSaver => _dataSaver;
  bool get haptics => _haptics;

  double get animScale {
    if (!_animationsEnabled) return 0.0;
    switch (_tier) {
      case PerformanceTier.low:
        return 0.5;
      case PerformanceTier.medium:
        return 0.85;
      case PerformanceTier.high:
        return 1.0;
    }
  }

  Duration get animFast => _scaled(const Duration(milliseconds: 150));
  Duration get animNormal => _scaled(const Duration(milliseconds: 250));
  Duration get animSlow => _scaled(const Duration(milliseconds: 350));
  Duration get animSpring => _scaled(const Duration(milliseconds: 500));
  Duration get routeTransition => _scaled(const Duration(milliseconds: 280));
  double get listCacheExtent => _tier == PerformanceTier.low ? 300 : 700;
  bool get enableImageFade => _animationsEnabled;

  void applyGlobalOptimizations() {
    final cache = PaintingBinding.instance.imageCache;
    switch (_tier) {
      case PerformanceTier.low:
        cache.maximumSize = 100;
        cache.maximumSizeBytes = 32 << 20;
        break;
      case PerformanceTier.medium:
        cache.maximumSize = 150;
        cache.maximumSizeBytes = 64 << 20;
        break;
      case PerformanceTier.high:
        cache.maximumSize = 200;
        cache.maximumSizeBytes = 96 << 20;
        break;
    }
  }

  String get tierLabel {
    switch (_tier) {
      case PerformanceTier.low:
        return 'Ahorro máximo';
      case PerformanceTier.medium:
        return 'Equilibrado';
      case PerformanceTier.high:
        return 'Alto rendimiento';
    }
  }

  Future<void> initialize() async {
    if (_initialized) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final savedTier = prefs.getString(_prefKeyTier);
      if (savedTier != null) {
        _tier = PerformanceTier.values.firstWhere(
          (t) => t.name == savedTier,
          orElse: () => PerformanceTier.high,
        );
      }

      _animationsEnabled = prefs.getBool(_prefKeyAnimations) ?? true;
      _enableBlur = prefs.getBool(_prefKeyBlur) ?? true;
      _enableShadows = prefs.getBool(_prefKeyShadows) ?? true;
      _enableParallax = prefs.getBool(_prefKeyParallax) ?? true;
      _enableSpinAnimations = prefs.getBool(_prefKeySpin) ?? true;
      _dataSaver = prefs.getBool(_prefKeyDataSaver) ?? false;
      _haptics = prefs.getBool(_prefKeyHaptics) ?? true;
    } catch (_) {}

    applyGlobalOptimizations();
    _initialized = true;
    notifyListeners();
  }

  Duration _scaled(Duration base) {
    if (animScale == 0.0) return Duration.zero;
    return Duration(
      milliseconds: (base.inMilliseconds * animScale).round(),
    );
  }

  Future<void> forceTier(PerformanceTier tier) async {
    _tier = tier;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKeyTier, _tier.name);
    applyGlobalOptimizations();
    notifyListeners();
  }

  Future<void> setAnimationsEnabled(bool val) async {
    _animationsEnabled = val;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKeyAnimations, val);
    notifyListeners();
  }

  Future<void> setEnableBlur(bool val) async {
    _enableBlur = val;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKeyBlur, val);
    notifyListeners();
  }

  Future<void> setEnableShadows(bool val) async {
    _enableShadows = val;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKeyShadows, val);
    notifyListeners();
  }

  Future<void> setEnableParallax(bool val) async {
    _enableParallax = val;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKeyParallax, val);
    notifyListeners();
  }

  Future<void> setEnableSpinAnimations(bool val) async {
    _enableSpinAnimations = val;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKeySpin, val);
    notifyListeners();
  }

  Future<void> setDataSaver(bool val) async {
    _dataSaver = val;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKeyDataSaver, val);
    notifyListeners();
  }

  Future<void> setHaptics(bool val) async {
    _haptics = val;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKeyHaptics, val);
    notifyListeners();
  }
}

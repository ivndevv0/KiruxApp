import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

@immutable
class AccessibilityOptions {
  final double textScale;
  final bool highContrast;

  const AccessibilityOptions({this.textScale = 1, this.highContrast = false});
}

class AccessibilityPreferences {
  AccessibilityPreferences._();

  static const _scaleKey = 'kirux_accessibility_text_scale_v1';
  static const _contrastKey = 'kirux_accessibility_high_contrast_v1';
  static final options = ValueNotifier(const AccessibilityOptions());

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    options.value = AccessibilityOptions(
      textScale: (prefs.getDouble(_scaleKey) ?? 1).clamp(0.9, 1.4),
      highContrast: prefs.getBool(_contrastKey) ?? false,
    );
  }

  static Future<void> setTextScale(double value) async {
    final scale = value.clamp(0.9, 1.4).toDouble();
    options.value = AccessibilityOptions(
        textScale: scale, highContrast: options.value.highContrast);
    await (await SharedPreferences.getInstance()).setDouble(_scaleKey, scale);
  }

  static Future<void> setHighContrast(bool enabled) async {
    options.value = AccessibilityOptions(
        textScale: options.value.textScale, highContrast: enabled);
    await (await SharedPreferences.getInstance())
        .setBool(_contrastKey, enabled);
  }
}

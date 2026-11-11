import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kirux/src/services/system/accessibility_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AccessibilityPreferences.load();
  });

  test('text scaling persists and stays within the supported range', () async {
    await AccessibilityPreferences.setTextScale(1.3);
    expect(AccessibilityPreferences.options.value.textScale, 1.3);

    await AccessibilityPreferences.load();
    expect(AccessibilityPreferences.options.value.textScale, 1.3);

    await AccessibilityPreferences.setTextScale(2);
    expect(AccessibilityPreferences.options.value.textScale, 1.4);
  });

  test('high contrast persists independently of text scaling', () async {
    await AccessibilityPreferences.setTextScale(1.2);
    await AccessibilityPreferences.setHighContrast(true);

    await AccessibilityPreferences.load();
    expect(AccessibilityPreferences.options.value.highContrast, isTrue);
    expect(AccessibilityPreferences.options.value.textScale, 1.2);
  });
}

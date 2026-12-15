import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';

void main() {
  testWidgets('uses native iOS glyphs for profile and account actions',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await tester.pumpWidget(
        const MaterialApp(
          home: Row(
            children: [
              AdaptiveIcon(Icons.swap_horiz_rounded),
              AdaptiveIcon(Icons.shield_rounded),
              AdaptiveIcon(Icons.radio_button_unchecked_rounded),
            ],
          ),
        ),
      );

      final icons = tester.widgetList<Icon>(find.byType(Icon)).toList();
      expect(icons.map((icon) => icon.icon), [
        CupertinoIcons.arrow_2_squarepath,
        CupertinoIcons.shield_fill,
        CupertinoIcons.circle,
      ]);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

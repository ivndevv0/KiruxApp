import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';

void main() {
  testWidgets('clip tools use Cupertino glyphs on iOS', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await tester.pumpWidget(const MaterialApp(
          home: Row(children: [
        AdaptiveIcon(Icons.video_library_outlined),
        AdaptiveIcon(Icons.content_cut),
        AdaptiveIcon(Icons.text_fields),
        AdaptiveIcon(Icons.more_horiz_rounded),
      ])));
      expect(
          tester.widgetList<Icon>(find.byType(Icon)).map((icon) => icon.icon), [
        CupertinoIcons.play_rectangle,
        CupertinoIcons.scissors,
        CupertinoIcons.textformat_size,
        CupertinoIcons.ellipsis,
      ]);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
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

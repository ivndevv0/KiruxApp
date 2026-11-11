import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kirux/src/widgets/navigation/home_bottom_nav.dart';

void main() {
  testWidgets('HomeBottomNav sizes compactly at bottom of Scaffold', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: const SizedBox.expand(),
          bottomNavigationBar: HomeBottomNav(
            currentIndex: 0,
            onHomeTap: () {},
            onMessagesTap: () {},
            onCreatePostTap: () {},
            onCommunitiesTap: () {},
            onProfileTap: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    final navRect = tester.getRect(find.byType(HomeBottomNav));
    // Must be positioned at bottom of the screen (y > 700 for 844h screen)
    expect(navRect.top, greaterThan(700.0));
    expect(navRect.bottom, equals(844.0));
    expect(navRect.height, lessThan(100.0));
  });
}

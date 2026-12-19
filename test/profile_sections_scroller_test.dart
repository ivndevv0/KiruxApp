import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kirux/src/widgets/profile/profile_sections_scroller.dart';

void main() {
  testWidgets('profile sections can be dragged and reached with arrows',
      (tester) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final labels = [
      'Publicaciones',
      'Clips',
      'Respuestas',
      'Destacados',
      'Multimedia',
      'Guardados'
    ];
    var selected = '';
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ProfileSectionsScroller(
      children: [
        for (final label in labels)
          TextButton(onPressed: () => selected = label, child: Text(label))
      ],
    ))));
    await tester.pumpAndSettle();
    final scroller = find.byType(SingleChildScrollView);
    final before = tester.getTopLeft(find.text('Publicaciones')).dx;
    await tester.drag(scroller, const Offset(-180, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Publicaciones')).dx, lessThan(before));
    for (var i = 0; i < 8; i++) {
      await tester.tap(find.byTooltip('Ver más secciones'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Guardados'));
    expect(selected, 'Guardados');
    for (var i = 0; i < 8; i++) {
      await tester.tap(find.byTooltip('Ver secciones anteriores'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Publicaciones'));
    expect(selected, 'Publicaciones');
    expect(tester.takeException(), isNull);
  });
  testWidgets('profile sections support enlarged text and resizing',
      (tester) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(2)),
      child: Scaffold(
          body: ProfileSectionsScroller(children: [
        for (final name in [
          'Publicaciones',
          'Clips',
          'Respuestas',
          'Guardados'
        ])
          TextButton(onPressed: () {}, child: Text(name)),
      ])),
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(600, 844);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

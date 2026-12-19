import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kirux/src/widgets/post/comment_frame.dart';

void main() {
  testWidgets('reply actions adapt to the unified rounded comment frame',
      (tester) async {
    var replied = false, expanded = false;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
          width: 270,
          child: CommentFrame(
            body: const Text('Contenido del comentario'),
            onReply: () => replied = true,
            replyCount: 1,
            onToggleReplies: () => expanded = true,
          )),
    ))));
    await tester.pumpAndSettle();
    final frameContainer = tester.widget<Container>(find
        .descendant(
            of: find.byType(CommentFrame), matching: find.byType(Container))
        .first);
    expect(frameContainer.clipBehavior, Clip.antiAlias);
    final decoration = frameContainer.decoration as BoxDecoration;
    expect(decoration.borderRadius, const BorderRadius.all(Radius.circular(14)));
    final inkWells = tester
        .widgetList<InkWell>(find.descendant(
            of: find.byType(CommentFrame), matching: find.byType(InkWell)))
        .toList();
    expect(inkWells.length, 2);
    expect(inkWells[0].borderRadius,
        const BorderRadius.only(bottomLeft: Radius.circular(13)));
    expect(inkWells[1].borderRadius,
        const BorderRadius.only(bottomRight: Radius.circular(13)));
    expect(
        tester.getTopLeft(find.text('Responder')).dy,
        greaterThan(
            tester.getBottomLeft(find.text('Contenido del comentario')).dy));
    await tester.tap(find.text('Responder'));
    await tester.tap(find.text('1 respuesta'));
    expect(replied, isTrue);
    expect(expanded, isTrue);
    expect(tester.takeException(), isNull);
  });
  testWidgets('expanded footer and large text fit a narrow comment',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(2)),
      child: Scaffold(
          body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                  width: 240,
                  child: CommentFrame(
                    body: const Text('Comentario'),
                    onReply: () {},
                    replyCount: 12,
                    expanded: true,
                    onToggleReplies: () {},
                  )))),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Ocultar respuestas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

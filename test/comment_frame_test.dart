import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kirux/src/widgets/post/comment_frame.dart';

void main() {
  testWidgets('reply actions form a rectangular footer below comment content',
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

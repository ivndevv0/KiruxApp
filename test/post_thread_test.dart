import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kirux/src/models/post/post_model.dart';
import 'package:kirux/src/services/auth/auth_service.dart';
import 'package:kirux/src/widgets/post/post_card.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:visibility_detector/visibility_detector.dart';

void main() {
  testWidgets('a post opens its comments and can receive an inline reply',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final detector = VisibilityDetectorController.instance;
    final oldInterval = detector.updateInterval;
    detector.updateInterval = Duration.zero;
    addTearDown(() => detector.updateInterval = oldInterval);

    const postBody = 'El parque ya esta abierto';
    final post = <String, Object>{
      'id': 'post-1',
      'user_id': 'author-1',
      'username': 'luna',
      'content': postBody,
      'created_at': '2026-01-03T11:15:00Z',
    };
    final comments = <Map<String, Object>>[];
    String? submittedReply;
    await http.runWithClient(() async {
      await tester.pumpWidget(ChangeNotifierProvider(
          create: (_) => AuthService(),
          child: MaterialApp(
            home: Scaffold(
              body: ListView(children: [
                PostCard(
                  post: PostModel.fromJson(post),
                  currentUser: null,
                  onLikeToggled: () {},
                ),
              ]),
            ),
          )));
      await tester.pumpAndSettle();
      final share = find.byTooltip('Compartir publicación');
      final repost = find.byTooltip('Repostear');
      expect(tester.getCenter(share).dx, lessThan(tester.getCenter(repost).dx));

      await tester.tap(find.text(postBody, findRichText: true));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Publicación'), findsOneWidget);
      expect(find.text('Sin comentarios aún'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Ver comentarios'));
      await tester.pumpAndSettle();
      expect(
          tester.widget<TextField>(find.byType(TextField)).focusNode?.hasFocus,
          isTrue);
      await tester.enterText(find.byType(TextField), 'Nos vemos en el parque');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();
      expect(submittedReply, 'Nos vemos en el parque');
      expect(find.text('Nos vemos en el parque', findRichText: true),
          findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
        () => MockClient((request) async {
              final path = request.url.path;
              if (path == '/api/posts/post-1')
                return http.Response(jsonEncode(post), 200);
              if (path == '/api/posts/post-1/comments') {
                if (request.method == 'POST') {
                  submittedReply =
                      (jsonDecode(request.body) as Map)['content'] as String;
                  comments.add({
                    'id': 'comment-1',
                    'post_id': 'post-1',
                    'user_id': 'author-2',
                    'username': 'maria',
                    'content': submittedReply!,
                    'created_at': '2026-01-03T12:15:00Z',
                  });
                  return http.Response('{}', 201);
                }
                return http.Response(
                    jsonEncode({'comments': comments, 'hasMore': false}), 200);
              }
              return http.Response('[]', 200);
            }));
  });
}

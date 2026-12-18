import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kirux/src/models/post/poll_model.dart';
import 'package:kirux/src/models/post/post_model.dart';
import 'package:kirux/src/widgets/common/user_avatar.dart';
import 'package:kirux/src/widgets/post/post_card.dart';
import 'package:visibility_detector/visibility_detector.dart';

void main() {
  testWidgets('anonymous poll labels stay centered without an avatar',
      (tester) async {
    final detector = VisibilityDetectorController.instance;
    final interval = detector.updateInterval;
    detector.updateInterval = Duration.zero;
    addTearDown(() => detector.updateInterval = interval);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Future<void> showPost(bool anonymous, int? vote) async {
      final post = PostModel(
        id: 'demo',
        userId: 'writer',
        username: 'test',
        avatarUrl: '',
        content: '',
        createdAt: DateTime.now(),
        likeCount: 0,
        commentCount: 0,
        userHasLiked: false,
        isAnonymous: anonymous,
        isOwnPost: true,
        pollData: PollModel(
          id: 'poll',
          question: 'Elige',
          options: const [
            PollOption(id: 'a', text: 'Uno', votes: 1),
            PollOption(id: 'b', text: 'Dos', votes: 0),
          ],
          totalVotes: 1,
          userVotedIndex: vote,
        ),
      );
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: PostCard(
            key: ValueKey(anonymous),
            post: post,
            currentUser: null,
            onLikeToggled: () {},
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 350));
    }

    for (final width in [390.0, 430.0, 768.0]) {
      tester.view.physicalSize = Size(width, 844);
      for (final vote in <int?>[null, 0]) {
        await showPost(true, vote);
        expect(find.text('Anónimo'), findsOneWidget);
        expect(find.byType(UserAvatar), findsNothing);
        expect(find.text('@test'), findsNothing);
        for (final label in ['Uno', 'Dos']) {
          final text = find.text(label);
          final box =
              find.ancestor(of: text, matching: find.byType(ClipRRect)).first;
          expect(tester.widget<Text>(text).textAlign, TextAlign.center);
          expect(
              tester.getCenter(text).dx, closeTo(tester.getCenter(box).dx, .5));
          expect(
              tester.getCenter(text).dy, closeTo(tester.getCenter(box).dy, .5));
        }
        if (vote != null) {
          expect(find.text('100%'), findsOneWidget);
          expect(find.text('0%'), findsOneWidget);
        }
      }
    }
    await showPost(false, null);
    expect(find.text('@test'), findsOneWidget);
    expect(find.byType(UserAvatar), findsOneWidget);
    expect(tester.widget<Text>(find.text('Uno')).textAlign, TextAlign.start);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kirux/src/services/api/api_service.dart';
import 'package:kirux/src/services/api/communities_api.dart';
import 'package:kirux/src/services/auth/auth_service.dart';
import 'package:kirux/src/services/auth/auth_session_store.dart';
import 'package:kirux/src/services/offline/bluetooth_offline_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await AuthService.init();
  });
  final user = {'id': 'A', 'email': 'a@example.test', 'username': 'a'};
  Future<void> selectUser(String id) async {
    await (await SharedPreferences.getInstance())
        .setString('kirux_user', jsonEncode({'id': id}));
  }

  test('feed cache does not cross account, mode or filter boundaries',
      () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'kirux_cached_feed_v2_A_publico_algoritmo',
        jsonEncode([
          {
            'id': 'post-A',
            'user_id': 'A',
            'content': 'private cache',
            'userHasLiked': true
          }
        ]));
    await prefs.setString(
        'kirux_cached_feed_latest',
        jsonEncode([
          {'id': 'legacy'}
        ]));
    await selectUser('B');
    expect(await ApiService.getCachedFeed(), isEmpty);
    await selectUser('A');
    expect((await ApiService.getCachedFeed()).single.id, 'post-A');
    expect(await ApiService.getCachedFeed(mode: 'anonimos'), isEmpty);
    expect(await ApiService.getCachedFeed(filter: 'siguiendo'), isEmpty);
  });

  test(
      'session and account credentials are migrated out of plaintext preferences',
      () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('kirux_session',
        jsonEncode({'access_token': 'access', 'refresh_token': 'refresh'}));
    expect((await AuthSessionStore.readSession())!['access_token'], 'access');
    expect(prefs.getString('kirux_session'), isNot(contains('access')));
    expect(prefs.getString('kirux_session'), isNot(contains('refresh')));
    await prefs.setString(
        'kirux_saved_accounts_v1',
        jsonEncode([
          {
            'userId': 'A',
            'refreshToken': 'saved-refresh',
            'username': 'a',
          }
        ]));
    expect((await AuthSessionStore.readAccounts()).single.refreshToken,
        'saved-refresh');
    expect(prefs.containsKey('kirux_saved_accounts_v1'), isFalse);
    await AuthSessionStore.clearAll();
    expect(await AuthSessionStore.readSession(), isNull);
  });

  test('persisted session restores after AuthService is recreated', () async {
    await AuthSessionStore.writePair(
      {'access_token': 'access', 'refresh_token': 'refresh'},
      user,
    );

    final restored = await http.runWithClient(
      AuthService.init,
      () => MockClient((request) async =>
          request.url.path.contains('/api/profiles/')
              ? http.Response(jsonEncode(user), 200)
              : http.Response('{}', 200)),
    );

    expect(restored.isAuthenticated, isTrue);
    expect(restored.currentUserId, 'A');
    expect(restored.token, 'access');
    expect((await AuthSessionStore.readSession())?['refresh_token'], 'refresh');
  });

  test('community cache does not transfer owner role to another account',
      () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'kirux_cached_communities_v3_v4_A',
        jsonEncode([
          {
            'id': 'community',
            'name': 'A',
            'slug': 'community',
            'creator_id': 'A',
            'is_member': true,
            'is_owner': true,
            'user_role': 'owner'
          }
        ]));
    await selectUser('B');
    expect(await CommunitiesApi.getCachedCommunities(), isEmpty);
    await selectUser('A');
    expect(
        (await CommunitiesApi.getCachedCommunities()).single.isOwner, isTrue);
  });

  test(
      'authoritative empty or forbidden community posts never resurrect cached posts',
      () async {
    await selectUser('A');
    await CommunitiesApi.saveCommunityPostsToCache('community', [
      {'id': 'deleted', 'content': 'old'}
    ]);
    await http.runWithClient(() async {
      expect(await CommunitiesApi.getCommunityPosts('community'), isEmpty);
    }, () => MockClient((_) async => http.Response('{"posts":[]}', 200)));
    expect(await CommunitiesApi.getCachedCommunityPosts('community'), isEmpty);
    await CommunitiesApi.saveCommunityPostsToCache('community', [
      {'id': 'revoked'}
    ]);
    await http.runWithClient(() async {
      expect(await CommunitiesApi.getCommunityPosts('community'), isEmpty);
    }, () => MockClient((_) async => http.Response('{}', 403)));
    expect(await CommunitiesApi.getCachedCommunityPosts('community'), isEmpty);
  });

  test(
      'post request refreshes expired access token and retries the identical intent once',
      () async {
    await AuthSessionStore.writePair(
        {'access_token': 'expired', 'refresh_token': 'refresh'}, user);
    final sent = <http.Request>[];
    await http.runWithClient(() async {
      await AuthService.init();
      await ApiService.createPost(
          content: 'hello',
          isAnonymous: true,
          communityId: 'community',
          showInFeed: false,
          pollQuestion: 'Q?',
          pollOptions: ['A', 'B'],
          clientRequestId: 'request');
    },
        () => MockClient((request) async {
              if (request.url.path.endsWith('/api/auth/refresh')) {
                return http.Response(
                    jsonEncode({
                      'session': {
                        'access_token': 'fresh',
                        'refresh_token': 'fresh-refresh'
                      }
                    }),
                    200);
              }
              if (request.url.path.contains('/api/profiles/')) {
                return http.Response(jsonEncode(user), 200);
              }
              sent.add(request);
              return http.Response(
                  '{}',
                  request.headers['Authorization'] == 'Bearer fresh'
                      ? 200
                      : 401);
            }));
    expect(sent.length, 2);
    expect(sent.first.headers['Authorization'], 'Bearer expired');
    expect(sent.last.headers['Authorization'], 'Bearer fresh');
    expect(sent.first.body, sent.last.body);
    final body = jsonDecode(sent.last.body);
    expect(body['isAnonymous'], isTrue);
    expect(body['community_id'], 'community');
    expect(body['show_in_feed'], isFalse);
    expect(body['content'], contains('[POLL:'));
  });

  test('quick photo and banner uploads use the active profile identity',
      () async {
    await AuthSessionStore.writePair(
      {'access_token': 'access', 'refresh_token': 'refresh'},
      user,
    );
    final image = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 0]);
    final uploads = <String>[];
    await http.runWithClient(() async {
      await AuthService.init();
      final photo = await ApiService.uploadAvatar(image, throwOnError: true);
      final banner = await ApiService.uploadBanner(image, throwOnError: true);
      await ApiService.updateProfile(
        avatarUrl: photo,
        bannerUrl: banner,
      );
    },
        () => MockClient((request) async {
              if (request.url.path.endsWith('/api/upload')) {
                final bucket = request.url.queryParameters['bucket']!;
                uploads.add(bucket);
                expect(request.headers['authorization'], 'Bearer access');
                expect(request.headers['x-user-id'], 'A');
                expect(latin1.decode(request.bodyBytes),
                    contains('name="userId"\r\n\r\nA'));
                return http.Response(
                    jsonEncode({'url': '/uploads/$bucket/image.png'}), 201);
              }
              if (request.url.path.endsWith('/api/profiles/update')) {
                final body = jsonDecode(request.body);
                expect(body['userId'], 'A');
                expect(body.containsKey('username'), isFalse);
                expect(body.containsKey('fullName'), isFalse);
                expect(body['avatarUrl'], '/uploads/avatars/image.png');
                expect(body['bannerUrl'], '/uploads/banners/image.png');
                return http.Response('{}', 200);
              }
              return http.Response(jsonEncode(user), 200);
            }));
    expect(uploads, ['avatars', 'banners']);
  });

  test('community toggle handles explicit and absent membership responses',
      () async {
    await selectUser('A');
    final paths = <String>[];
    final responses = [
      '{"isMember":1,"membersCount":"42"}',
      '{}',
      '{"success":false,"error":"No autorizado"}',
    ].iterator;
    await http.runWithClient(() async {
      final joined = await CommunitiesApi.joinCommunity('c');
      expect(joined['is_member'], isTrue);
      expect(joined['members_count'], 42);
      final left = await CommunitiesApi.leaveCommunity('c');
      expect(left['is_member'], isFalse);
      final rejected = await CommunitiesApi.joinCommunity('c');
      expect(rejected['success'], isFalse);
    },
        () => MockClient((request) async {
              paths.add(request.url.pathSegments.last);
              expect(responses.moveNext(), isTrue);
              return http.Response(responses.current, 200);
            }));
    expect(paths, ['join', 'leave', 'join']);
  });

  test('trending hashtags fall back to the active search suggestions route',
      () async {
    final requestedPaths = <String>[];
    final hashtags = await http.runWithClient(
      ApiService.getTrendingHashtags,
      () => MockClient((request) async {
        requestedPaths.add(request.url.path);
        if (request.url.path.endsWith('/api/trending-hashtags')) {
          return http.Response('{"error":"Endpoint no encontrado"}', 404);
        }
        if (request.url.path.endsWith('/api/search/suggestions')) {
          return http.Response(
            jsonEncode({
              'hashtags': [
                {'tag': '#kirux', 'count': 7},
              ],
              'users': [],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      }),
    );

    expect(requestedPaths, hasLength(2));
    expect(requestedPaths.last, endsWith('/api/search/suggestions'));
    expect(hashtags, hasLength(1));
    expect(hashtags.single['hashtag'], 'kirux');
    expect(hashtags.single['count'], 7);
  });

  test('pending 2FA challenge is not persisted as an authenticated account',
      () async {
    final auth = await AuthService.init();
    await http.runWithClient(() async {
      expect(await auth.login('a', 'password'), isTrue);
    },
        () => MockClient((_) async => http.Response(
            jsonEncode({
              'requires_2fa': true,
              'userId': 'A',
              'challenge': 'restricted'
            }),
            200)));
    expect(auth.requiresSecondFactor, isTrue);
    expect(auth.isAuthenticated, isFalse);
    expect(await AuthSessionStore.readSession(), isNull);
    expect(auth.savedAccounts, isEmpty);
    auth.cancelPendingLogin();
    expect(auth.requiresSecondFactor, isFalse);
  });

  test(
      'rejected startup session clears authentication instead of retaining a stale identity',
      () async {
    await AuthSessionStore.writePair(
        {'access_token': 'expired', 'refresh_token': 'rejected'}, user);
    await http.runWithClient(() async {
      final auth = await AuthService.init();
      expect(await auth.checkLoggedIn(), isFalse);
      expect(auth.isAuthenticated, isFalse);
      expect(await AuthSessionStore.readSession(), isNull);
    },
        () => MockClient((r) async => r.url.path.startsWith('/api/profiles/')
            ? http.Response(jsonEncode(user), 200)
            : http.Response('{}', 401)));
  });

  test('queued post retains visibility and is sent only by its author',
      () async {
    await selectUser('A');
    final queue = BluetoothOfflineSyncService.instance;
    final id = PendingPost.newRequestId();
    expect(
        await queue.enqueueAndTryBluetooth(
            type: 'post',
            authorId: 'A',
            requestId: id,
            target: 'community',
            payload: {
              'content': 'anonymous poll',
              'isAnonymous': true,
              'communityId': 'community',
              'showInFeed': false,
              'pollQuestion': 'Q',
              'pollOptions': ['A', 'B'],
              'videoUrl': 'https://example.test/video.mp4',
            }),
        isTrue);
    final sent = <Map<String, dynamic>>[];
    await http.runWithClient(() async {
      await selectUser('B');
      await queue.flushQueue();
      expect(sent, isEmpty);
      expect(queue.pendingCount, 1);
      await selectUser('A');
      await queue.flushQueue();
    },
        () => MockClient((r) async {
              sent.add(Map<String, dynamic>.from(jsonDecode(r.body) as Map));
              return http.Response('{}', 200);
            }));
    expect(sent.single['client_request_id'], id);
    expect(sent.single['isAnonymous'], isTrue);
    expect(sent.single['community_id'], 'community');
    expect(sent.single['show_in_feed'], isFalse);
    expect(sent.single['content'], contains('[VIDEO:'));
    expect(sent.single['content'], contains('[POLL:'));
    expect(queue.pendingCount, 0);
    queue.dispose();
  });

  test('message deletion and reporting surface HTTP rejection', () async {
    await http.runWithClient(() async {
      await expectLater(ApiService.deleteMessage('message'), throwsException);
      await expectLater(
          ApiService.reportConversation(
              conversationId: 'conversation',
              reportedUserId: 'A',
              reason: 'spam'),
          throwsException);
    }, () => MockClient((_) async => http.Response('{"error":"denied"}', 403)));
  });
}

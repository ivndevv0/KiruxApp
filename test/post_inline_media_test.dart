import 'package:flutter_test/flutter_test.dart';
import 'package:kirux/src/models/post/post_model.dart';
import 'package:kirux/src/services/api/stickers_api.dart';
import 'package:kirux/src/utils/url_helper.dart';

void main() {
  group('inline post media', () {
    test('recognizes sticker URLs without file extensions as images', () {
      const url = 'https://db.kirux.eu/uploads/stickers/1790452334420_abc';
      final post = PostModel.fromJson(_postJson('Mira el sticker: $url'));

      expect(UrlHelper.isImageUrl(url), isTrue);
      expect(post.stickerUrl, url);
      expect(post.cleanContent, 'Mira el sticker:');
    });

    test('renders stickers returned as dedicated API fields', () {
      const url = 'https://cdn.example.com/uploads/stickers/abc123';
      final post = PostModel.fromJson({
        ..._postJson('🎨 Sticker'),
        'sticker_url': url,
      });

      expect(post.stickerUrl, url);
      expect(post.imageUrls, isEmpty);
    });

    test('recognizes media extensions before query strings and fragments', () {
      expect(
          UrlHelper.isImageUrl('https://cdn.example.com/photo.GIF?size=large'),
          isTrue);
      expect(
          UrlHelper.isVideoUrl(
              'https://cdn.example.com/clip.MP4?token=abc#play'),
          isTrue);

      final gif = 'https://cdn.example.com/loop.gif?size=large';
      final post = PostModel.fromJson(_postJson(gif));
      expect(post.imageUrls, [gif]);
      expect(post.cleanContent, isEmpty);
    });

    test('normalizes relative sticker catalogue URLs before rendering', () {
      final sticker = StickersApi.normalizeStickerRecord({
        'id': 'sticker-1',
        'sticker_url': '/uploads/stickers/abc123.webp',
      });

      expect(
        sticker['url'], 'https://node1.flamehosting.es/kirux/uploads/stickers/abc123.webp');
    });
  });
}

Map<String, dynamic> _postJson(String content) => {
      'id': 'post-1',
      'user_id': 'user-1',
      'username': 'tester',
      'content': content,
      'created_at': '2026-10-12T10:00:00Z',
      'like_count': 0,
      'comment_count': 0,
      'user_has_liked': false,
      'is_anonymous': false,
      'is_own_post': false,
    };

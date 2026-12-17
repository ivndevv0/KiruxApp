import 'dart:math';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class ClipMusicTrack {
  final String id, title, author;
  final Duration duration;
  ClipMusicTrack(this.id, this.title, this.author, this.duration);
}

class _CachedMusic {
  final Uri uri;
  final DateTime expires;
  _CachedMusic(this.uri, this.expires);
}

class ClipMusicService {
  static final _cache = <String, _CachedMusic>{};

  static Future<List<ClipMusicTrack>> search(String query) async {
    final yt = YoutubeExplode();
    try {
      final results =
          await yt.search.search(query).timeout(const Duration(seconds: 20));
      return results
          .take(15)
          .map((v) => ClipMusicTrack(
              v.id.value, v.title, v.author, v.duration ?? Duration.zero))
          .toList();
    } finally {
      yt.close();
    }
  }

  static Future<List<ClipMusicTrack>> recommended() async {
    final queries = [
      'pop hits music',
      'latin music canciones',
      'indie music',
      'lofi beats',
      'dance music',
      'reggaeton canciones',
      'afrobeats music',
      'rock songs',
      'electronic music',
      'rnb music'
    ]..shuffle(Random());
    final groups = await Future.wait(queries.take(4).map((query) async {
      try {
        return await search(query);
      } catch (_) {
        return <ClipMusicTrack>[];
      }
    }));
    final unique = <String, ClipMusicTrack>{};
    for (final tracks in groups) {
      for (final track in tracks) {
        unique[track.id] = track;
      }
    }
    final result = unique.values.toList()..shuffle(Random());
    if (result.isEmpty)
      throw StateError('No se pudieron cargar las canciones.');
    return result;
  }

  /// Resolve on each device; expiring YouTube stream URLs are never stored in a post.
  static Future<Uri> resolve(String id) async {
    final cached = _cache[id];
    if (cached != null && cached.expires.isAfter(DateTime.now()))
      return cached.uri;
    final yt = YoutubeExplode();
    try {
      final manifest = await yt.videos.streams
          .getManifest(id,
              ytClients: [
                YoutubeApiClient.androidVr,
                YoutubeApiClient.androidSdkless
              ],
              requireWatchPage: false)
          .timeout(const Duration(seconds: 40));
      final streams =
          manifest.audioOnly.where((s) => s.container.name == 'mp4').toList();
      if (streams.isEmpty)
        throw StateError('Esta canción no tiene una pista compatible.');
      streams.sort(
          (a, b) => b.bitrate.bitsPerSecond.compareTo(a.bitrate.bitsPerSecond));
      final uri = streams.first.url;
      _cache[id] =
          _CachedMusic(uri, DateTime.now().add(const Duration(minutes: 20)));
      return uri;
    } finally {
      yt.close();
    }
  }
}

import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../api/clips_api.dart';

class ClipMusicTrack {
  final String id, title, author;
  final Duration duration;
  final String? artworkUrl;
  final String? previewUrl;

  ClipMusicTrack(
    this.id,
    this.title,
    this.author,
    this.duration, {
    this.artworkUrl,
    this.previewUrl,
  });

  factory ClipMusicTrack.fromMap(Map<String, dynamic> map) {
    final rawDur = (map['durationMs'] as num? ?? 30000).toInt();
    return ClipMusicTrack(
      '${map['id'] ?? ''}',
      '${map['title'] ?? 'Sin título'}',
      '${map['author'] ?? 'Artista'}',
      Duration(milliseconds: rawDur > 0 ? rawDur : 30000),
      artworkUrl: map['artworkUrl']?.toString(),
      previewUrl: map['previewUrl']?.toString(),
    );
  }
}

class _CachedMusic {
  final Uri uri;
  final DateTime expires;
  _CachedMusic(this.uri, this.expires);
}

class ClipMusicService {
  static final _cache = <String, _CachedMusic>{};
  static const _fallbackQueries = [
    'pop hits',
    'reggaeton',
    'latin pop',
    'lofi beats',
    'indie pop',
    'electronic dance',
    'rock hits',
    'rnb',
  ];

  static Future<List<ClipMusicTrack>> _directItunesSearch(String query) async {
    final uri = Uri.https('itunes.apple.com', '/search', {
      'term': query,
      'media': 'music',
      'entity': 'song',
      'limit': '24',
    });
    final response = await http.get(uri).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw StateError('iTunes ${response.statusCode}');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final results = data['results'] as List? ?? const [];
    final tracks = <ClipMusicTrack>[];
    for (final raw in results) {
      if (raw is! Map) continue;
      final preview = raw['previewUrl']?.toString().trim() ?? '';
      final trackId = raw['trackId']?.toString().trim() ?? '';
      if (preview.isEmpty || trackId.isEmpty) continue;
      final artRaw =
          (raw['artworkUrl100'] ?? raw['artworkUrl60'])?.toString().trim() ??
              '';
      final artwork = artRaw.isEmpty
          ? null
          : artRaw
              .replaceAll('100x100bb', '300x300bb')
              .replaceAll('60x60bb', '300x300bb');
      tracks.add(ClipMusicTrack(
        'itunes:$trackId',
        '${raw['trackName'] ?? 'Sin título'}',
        '${raw['artistName'] ?? 'Artista'}',
        const Duration(seconds: 30),
        artworkUrl: artwork,
        previewUrl: preview,
      ));
    }
    return tracks;
  }

  static Future<List<ClipMusicTrack>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return recommended();
    try {
      final raw = await ClipsApi.searchMusic(query: trimmed);
      final tracks = raw
          .map(ClipMusicTrack.fromMap)
          .where((t) => t.id.isNotEmpty && (t.previewUrl?.isNotEmpty ?? false))
          .toList();
      if (tracks.isNotEmpty) return tracks;
    } catch (_) {}
    final direct = await _directItunesSearch(trimmed);
    return direct;
  }

  static Future<List<ClipMusicTrack>> recommended() async {
    try {
      final raw = await ClipsApi.searchMusic();
      final tracks = raw
          .map(ClipMusicTrack.fromMap)
          .where((t) => t.id.isNotEmpty && (t.previewUrl?.isNotEmpty ?? false))
          .toList();
      if (tracks.isNotEmpty) return tracks;
    } catch (_) {}

    final picked = List<String>.from(_fallbackQueries)..shuffle(Random());
    final groups = await Future.wait(picked.take(2).map((q) async {
      try {
        return await _directItunesSearch(q);
      } catch (_) {
        return <ClipMusicTrack>[];
      }
    }));
    final unique = <String, ClipMusicTrack>{};
    for (final list in groups) {
      for (final track in list) {
        unique[track.id] = track;
      }
    }
    final result = unique.values.toList()..shuffle(Random());
    if (result.isEmpty) {
      throw StateError('No se pudieron cargar las canciones.');
    }
    return result;
  }

  static Future<Uri> resolve(String id, {String? previewUrl}) async {
    final direct = previewUrl?.trim() ?? '';
    if (direct.startsWith('https://') || direct.startsWith('http://')) {
      final parsed = Uri.tryParse(direct);
      if (parsed != null) {
        _cache[id] = _CachedMusic(
            parsed, DateTime.now().add(const Duration(minutes: 45)));
        return parsed;
      }
    }
    final cached = _cache[id];
    if (cached != null && cached.expires.isAfter(DateTime.now())) {
      return cached.uri;
    }
    if (id.startsWith('itunes:')) {
      final trackId = id.substring('itunes:'.length);
      final uri = Uri.https('itunes.apple.com', '/lookup', {'id': trackId});
      final resp = await http.get(uri).timeout(const Duration(seconds: 12));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final results = data['results'] as List? ?? const [];
        if (results.isNotEmpty && results.first is Map) {
          final found = (results.first as Map)['previewUrl']?.toString() ?? '';
          final parsed = Uri.tryParse(found);
          if (parsed != null) {
            _cache[id] = _CachedMusic(
                parsed, DateTime.now().add(const Duration(minutes: 45)));
            return parsed;
          }
        }
      }
      throw StateError('No se pudo cargar la pista de audio.');
    }
    // Legacy YouTube track fallback
    final yt = YoutubeExplode();
    try {
      final manifest = await yt.videos.streams
          .getManifest(
            id,
            ytClients: [
              YoutubeApiClient.androidVr,
              YoutubeApiClient.androidSdkless,
            ],
            requireWatchPage: false,
          )
          .timeout(const Duration(seconds: 30));
      final streams =
          manifest.audioOnly.where((s) => s.container.name == 'mp4').toList();
      if (streams.isEmpty) {
        throw StateError('Esta canción no tiene una pista compatible.');
      }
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

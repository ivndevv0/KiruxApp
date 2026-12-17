import '../../utils/url_helper.dart';

class ClipText {
  String text;
  double x, y, size;
  int color;
  String font;

  ClipText({
    required this.text,
    this.x = .5,
    this.y = .45,
    this.size = 28,
    this.color = 0xFFFFFFFF,
    this.font = 'default',
  });

  Map<String, dynamic> toJson() => {
        'text': text,
        'x': x,
        'y': y,
        'size': size,
        'color': color,
        'font': font,
      };

  factory ClipText.fromJson(Map<String, dynamic> json) => ClipText(
        text: '${json['text'] ?? ''}',
        x: (json['x'] as num? ?? .5).toDouble(),
        y: (json['y'] as num? ?? .45).toDouble(),
        size: (json['size'] as num? ?? 28).toDouble(),
        color: (json['color'] as num? ?? 0xFFFFFFFF).toInt(),
        font: (json['font']?.toString().trim().isNotEmpty == true)
            ? json['font'].toString().trim()
            : 'default',
      );
}

class ClipEdit {
  int startMs, endMs, musicOffsetMs;
  double originalVolume, musicVolume, speed;
  double scale, panX, panY;
  String? musicId, musicTitle, musicUrl, musicCover;
  String? title, coverUrl;
  List<String> hashtags;
  bool cover;
  final List<ClipText> texts;

  ClipEdit({
    this.startMs = 0,
    this.endMs = 0,
    this.musicOffsetMs = 0,
    this.originalVolume = 1,
    this.musicVolume = .7,
    this.speed = 1,
    this.scale = 1,
    this.panX = 0,
    this.panY = 0,
    this.musicId,
    this.musicTitle,
    this.musicUrl,
    this.musicCover,
    this.title,
    this.coverUrl,
    List<String>? hashtags,
    this.cover = true,
    List<ClipText>? texts,
  })  : hashtags = hashtags ?? [],
        texts = texts ?? [];

  Map<String, dynamic> toJson() => {
        'startMs': startMs,
        'endMs': endMs,
        'musicOffsetMs': musicOffsetMs,
        'originalVolume': originalVolume,
        'musicVolume': musicVolume,
        'speed': speed,
        'scale': scale,
        'panX': panX,
        'panY': panY,
        'musicId': musicId,
        'musicTitle': musicTitle,
        'musicUrl': musicUrl,
        'musicCover': musicCover,
        'title': title,
        'coverUrl': coverUrl,
        'hashtags': hashtags,
        'cover': cover,
        'texts': texts.map((t) => t.toJson()).toList(),
      };

  factory ClipEdit.fromJson(Map<String, dynamic> j) => ClipEdit(
        startMs: (j['startMs'] as num? ?? 0).toInt(),
        endMs: (j['endMs'] as num? ?? 0).toInt(),
        musicOffsetMs: (j['musicOffsetMs'] as num? ?? 0).toInt(),
        originalVolume: (j['originalVolume'] as num? ?? 1).toDouble(),
        musicVolume: (j['musicVolume'] as num? ?? .7).toDouble(),
        speed: (j['speed'] as num? ?? 1).toDouble(),
        scale: (j['scale'] as num? ?? 1).toDouble().clamp(0.5, 4.0),
        panX: (j['panX'] as num? ?? 0).toDouble().clamp(-1.0, 1.0),
        panY: (j['panY'] as num? ?? 0).toDouble().clamp(-1.0, 1.0),
        musicId: j['musicId'] as String?,
        musicTitle: j['musicTitle'] as String?,
        musicUrl: j['musicUrl'] as String?,
        musicCover: j['musicCover'] as String?,
        title: j['title']?.toString(),
        coverUrl: j['coverUrl'] != null
            ? UrlHelper.fixMediaUrl(j['coverUrl'].toString())
            : null,
        hashtags: (j['hashtags'] as List? ?? const [])
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        cover: j['cover'] != false,
        texts: (j['texts'] as List? ?? [])
            .map((t) => ClipText.fromJson(Map<String, dynamic>.from(t as Map)))
            .toList(),
      );
}

class ClipModel {
  final String id, userId, username, avatarUrl, videoUrl, coverUrl, caption;
  final ClipEdit edit;
  final int likes, commentCount, bookmarkCount;
  final bool liked, bookmarked;

  ClipModel.fromJson(Map<String, dynamic> j)
      : id = '${j['id']}',
        userId = '${j['user_id']}',
        username = '${j['username'] ?? 'usuario'}',
        avatarUrl = UrlHelper.fixMediaUrl(j['avatar_url']?.toString()),
        videoUrl = UrlHelper.fixMediaUrl(j['video_url']?.toString()),
        coverUrl = UrlHelper.fixMediaUrl(
            (j['cover_url'] ?? (j['edit'] is Map ? j['edit']['coverUrl'] : null))
                ?.toString()),
        caption = '${j['content'] ?? ''}',
        edit = ClipEdit.fromJson(
            Map<String, dynamic>.from(j['edit'] as Map? ?? {})),
        likes = (j['like_count'] as num? ?? 0).toInt(),
        commentCount = (j['comment_count'] as num? ?? 0).toInt(),
        bookmarkCount = (j['bookmark_count'] as num? ?? 0).toInt(),
        liked = j['user_has_liked'] == true || j['user_has_liked'] == 1,
        bookmarked =
            j['user_has_bookmarked'] == true || j['user_has_bookmarked'] == 1;
}

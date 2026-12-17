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
  final String id, userId, username, fullName, avatarUrl, videoUrl, coverUrl, caption;
  final ClipEdit edit;
  final int likes, commentCount, bookmarkCount;
  final bool liked, bookmarked;
  final bool isVerified, isMod, isDev, isCeo, isBetaTester, isSponsor;
  final String? equippedBadgeId;

  const ClipModel({
    required this.id,
    required this.userId,
    required this.username,
    required this.fullName,
    required this.avatarUrl,
    required this.videoUrl,
    required this.coverUrl,
    required this.caption,
    required this.edit,
    required this.likes,
    required this.commentCount,
    required this.bookmarkCount,
    required this.liked,
    required this.bookmarked,
    this.isVerified = false,
    this.isMod = false,
    this.isDev = false,
    this.isCeo = false,
    this.isBetaTester = false,
    this.isSponsor = false,
    this.equippedBadgeId,
  });

  static bool _asBool(dynamic v) => v == true || v == 1 || v == '1' || v == 'true';

  ClipModel copyWith({
    int? likes,
    int? commentCount,
    int? bookmarkCount,
    bool? liked,
    bool? bookmarked,
  }) =>
      ClipModel(
        id: id,
        userId: userId,
        username: username,
        fullName: fullName,
        avatarUrl: avatarUrl,
        videoUrl: videoUrl,
        coverUrl: coverUrl,
        caption: caption,
        edit: edit,
        likes: likes ?? this.likes,
        commentCount: commentCount ?? this.commentCount,
        bookmarkCount: bookmarkCount ?? this.bookmarkCount,
        liked: liked ?? this.liked,
        bookmarked: bookmarked ?? this.bookmarked,
        isVerified: isVerified,
        isMod: isMod,
        isDev: isDev,
        isCeo: isCeo,
        isBetaTester: isBetaTester,
        isSponsor: isSponsor,
        equippedBadgeId: equippedBadgeId,
      );

  ClipModel.fromJson(Map<String, dynamic> j)
      : id = '${j['id']}',
        userId = '${j['user_id']}',
        username = '${j['username'] ?? 'usuario'}',
        fullName = '${j['full_name'] ?? j['username'] ?? 'usuario'}'.trim(),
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
        liked = _asBool(j['user_has_liked']),
        bookmarked = _asBool(j['user_has_bookmarked']),
        isVerified = _asBool(j['is_verified']),
        isMod = _asBool(j['is_mod']),
        isDev = _asBool(j['is_dev']),
        isCeo = _asBool(j['is_ceo']) || _asBool(j['is_founder']),
        isBetaTester = _asBool(j['is_betatester']) || _asBool(j['is_beta_tester']),
        isSponsor = _asBool(j['is_sponsor']),
        equippedBadgeId = j['equipped_badge_id']?.toString();
}

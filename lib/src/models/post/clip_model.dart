class ClipText {
  String text;
  double x, y, size;
  int color;
  ClipText(
      {required this.text,
      this.x = .5,
      this.y = .45,
      this.size = 28,
      this.color = 0xFFFFFFFF});
  Map<String, dynamic> toJson() =>
      {'text': text, 'x': x, 'y': y, 'size': size, 'color': color};
  factory ClipText.fromJson(Map<String, dynamic> json) => ClipText(
      text: '${json['text'] ?? ''}',
      x: (json['x'] as num? ?? .5).toDouble(),
      y: (json['y'] as num? ?? .45).toDouble(),
      size: (json['size'] as num? ?? 28).toDouble(),
      color: (json['color'] as num? ?? 0xFFFFFFFF).toInt());
}

class ClipEdit {
  int startMs, endMs, musicOffsetMs;
  double originalVolume, musicVolume, speed;
  String? musicId, musicTitle;
  bool cover;
  final List<ClipText> texts;
  ClipEdit(
      {this.startMs = 0,
      this.endMs = 0,
      this.musicOffsetMs = 0,
      this.originalVolume = 1,
      this.musicVolume = .7,
      this.speed = 1,
      this.musicId,
      this.musicTitle,
      this.cover = true,
      List<ClipText>? texts})
      : texts = texts ?? [];
  Map<String, dynamic> toJson() => {
        'startMs': startMs,
        'endMs': endMs,
        'musicOffsetMs': musicOffsetMs,
        'originalVolume': originalVolume,
        'musicVolume': musicVolume,
        'speed': speed,
        'musicId': musicId,
        'musicTitle': musicTitle,
        'cover': cover,
        'texts': texts.map((t) => t.toJson()).toList()
      };
  factory ClipEdit.fromJson(Map<String, dynamic> j) => ClipEdit(
      startMs: (j['startMs'] as num? ?? 0).toInt(),
      endMs: (j['endMs'] as num? ?? 0).toInt(),
      musicOffsetMs: (j['musicOffsetMs'] as num? ?? 0).toInt(),
      originalVolume: (j['originalVolume'] as num? ?? 1).toDouble(),
      musicVolume: (j['musicVolume'] as num? ?? .7).toDouble(),
      speed: (j['speed'] as num? ?? 1).toDouble(),
      musicId: j['musicId'] as String?,
      musicTitle: j['musicTitle'] as String?,
      cover: j['cover'] != false,
      texts: (j['texts'] as List? ?? [])
          .map((t) => ClipText.fromJson(Map<String, dynamic>.from(t as Map)))
          .toList());
}

class ClipModel {
  final String id, userId, username, videoUrl, caption;
  final ClipEdit edit;
  final int likes;
  final bool liked;
  ClipModel.fromJson(Map<String, dynamic> j)
      : id = '${j['id']}',
        userId = '${j['user_id']}',
        username = '${j['username'] ?? 'usuario'}',
        videoUrl = '${j['video_url']}',
        caption = '${j['content'] ?? ''}',
        edit = ClipEdit.fromJson(
            Map<String, dynamic>.from(j['edit'] as Map? ?? {})),
        likes = (j['like_count'] as num? ?? 0).toInt(),
        liked = j['user_has_liked'] == true || j['user_has_liked'] == 1;
}

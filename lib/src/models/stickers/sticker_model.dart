class StickerModel {
  final String id;
  final String url;
  final String type;
  final List<String> tags;
  final String userId;
  final String? username;
  final String? avatarUrl;
  final DateTime createdAt;
  final bool approved;

  StickerModel({
    required this.id,
    required this.url,
    required this.type,
    required this.tags,
    required this.userId,
    this.username,
    this.avatarUrl,
    required this.createdAt,
    this.approved = false,
  });

  factory StickerModel.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map<String, dynamic>?;
    return StickerModel(
      id: json['id']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
      type: json['type']?.toString() ?? 'image',
      tags: (json['tags'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      userId: json['user_id']?.toString() ?? '',
      username: profile?['username']?.toString(),
      avatarUrl: profile?['avatar_url']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      approved: json['status']?.toString() == 'approved' || json['status'] == null,
    );
  }
}

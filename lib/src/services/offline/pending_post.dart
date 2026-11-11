import 'dart:math';

class PendingPost {
  final String authorId;
  final String requestId;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final int attempts;
  final DateTime? retryAfter;
  PendingPost(
      {required this.authorId,
      required this.requestId,
      required Map<String, dynamic> payload,
      DateTime? createdAt,
      this.attempts = 0,
      this.retryAfter})
      : payload = Map.unmodifiable(payload),
        createdAt = createdAt ?? DateTime.now();

  PendingPost copyWith({int? attempts, DateTime? retryAfter}) => PendingPost(
        authorId: authorId,
        requestId: requestId,
        payload: payload,
        createdAt: createdAt,
        attempts: attempts ?? this.attempts,
        retryAfter: retryAfter ?? this.retryAfter,
      );
  static String newRequestId() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final h = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  Map<String, dynamic> toJson() => {
        'authorId': authorId,
        'requestId': requestId,
        'payload': payload,
        'createdAt': createdAt.toIso8601String(),
        'attempts': attempts,
        if (retryAfter != null) 'retryAfter': retryAfter!.toIso8601String(),
      };
  factory PendingPost.fromJson(Map<String, dynamic> json) => PendingPost(
      authorId: json['authorId'] as String,
      requestId: json['requestId'] as String,
      payload: Map<String, dynamic>.from(json['payload'] as Map),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      attempts: int.tryParse(json['attempts']?.toString() ?? '') ?? 0,
      retryAfter: DateTime.tryParse(json['retryAfter']?.toString() ?? ''));
}

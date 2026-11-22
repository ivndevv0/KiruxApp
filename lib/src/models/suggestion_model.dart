class SuggestionModel {
  final String id;
  final String title;
  final String description;
  final String creatorId;
  final String creatorUsername;
  final String? creatorAvatarUrl;
  final int voteCount;
  final bool hasVoted;
  final DateTime createdAt;

  const SuggestionModel({
    required this.id,
    required this.title,
    required this.description,
    required this.creatorId,
    required this.creatorUsername,
    required this.creatorAvatarUrl,
    required this.voteCount,
    required this.hasVoted,
    required this.createdAt,
  });

  factory SuggestionModel.fromJson(Map<String, dynamic> json) {
    final rawDate = json['created_at'] ?? json['createdAt'];
    final parsedDate = rawDate == null ? null : DateTime.tryParse('$rawDate');
    return SuggestionModel(
      id: '${json['id'] ?? ''}',
      title: '${json['title'] ?? ''}',
      description: '${json['description'] ?? ''}',
      creatorId: '${json['creator_id'] ?? json['creatorId'] ?? ''}',
      creatorUsername:
          '${json['creator_username'] ?? json['creatorUsername'] ?? 'usuario'}',
      creatorAvatarUrl:
          (json['creator_avatar_url'] ?? json['creatorAvatarUrl'])?.toString(),
      voteCount:
          int.tryParse('${json['vote_count'] ?? json['voteCount'] ?? 0}') ?? 0,
      hasVoted: json['has_voted'] == true ||
          json['has_voted'] == 1 ||
          json['hasVoted'] == true,
      createdAt: parsedDate?.toLocal() ?? DateTime.now(),
    );
  }
}

class SuggestionsPage {
  final List<SuggestionModel> suggestions;
  final bool hasMore;

  const SuggestionsPage({required this.suggestions, required this.hasMore});
}

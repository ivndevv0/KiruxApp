class PollOption {
  final String id;
  final String text;
  final int votes;

  const PollOption({
    required this.id,
    required this.text,
    required this.votes,
  });

  factory PollOption.fromJson(Map<String, dynamic> json, int index) {
    return PollOption(
      id: json['id']?.toString() ?? 'opt_$index',
      text: json['text']?.toString() ?? '',
      votes: json['votes'] is int ? json['votes'] : (int.tryParse(json['votes']?.toString() ?? '') ?? 0),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'text': text,
      'votes': votes,
    };
  }
}

class PollModel {
  final String id;
  final String question;
  final List<PollOption> options;
  final int totalVotes;
  final int? userVotedIndex;
  final DateTime? expiresAt;

  const PollModel({
    required this.id,
    required this.question,
    required this.options,
    required this.totalVotes,
    this.userVotedIndex,
    this.expiresAt,
  });

  bool get hasVoted => userVotedIndex != null;

  double getPercentage(int index) {
    if (totalVotes == 0 || index < 0 || index >= options.length) return 0.0;
    return (options[index].votes / totalVotes) * 100.0;
  }

  factory PollModel.fromJson(Map<String, dynamic> json, {String? currentUserId}) {
    final rawOptions = json['options'] as List? ?? [];
    int calculatedTotal = 0;
    final List<PollOption> parsedOptions = [];
    for (int i = 0; i < rawOptions.length; i++) {
      final opt = rawOptions[i];
      if (opt is Map<String, dynamic>) {
        final po = PollOption.fromJson(opt, i);
        calculatedTotal += po.votes;
        parsedOptions.add(po);
      } else if (opt is String) {
        parsedOptions.add(PollOption(id: 'opt_$i', text: opt, votes: 0));
      }
    }

    final total = json['total_votes'] is num
        ? (json['total_votes'] as num).toInt()
        : (int.tryParse(json['total_votes']?.toString() ?? '') ?? calculatedTotal);

    int? votedIndex;
    if (currentUserId != null && json['voters'] is Map) {
      final voters = json['voters'] as Map;
      if (voters.containsKey(currentUserId)) {
        final v = voters[currentUserId];
        votedIndex = v is num ? v.toInt() : int.tryParse(v?.toString() ?? '');
      }
    }
    if (votedIndex == null && json['user_voted_index'] is num) {
      votedIndex = (json['user_voted_index'] as num).toInt();
    } else if (votedIndex == null && json['user_voted_index'] != null) {
      votedIndex = int.tryParse(json['user_voted_index'].toString());
    }

    return PollModel(
      id: json['id']?.toString() ?? '',
      question: json['question']?.toString() ?? '',
      options: parsedOptions,
      totalVotes: total,
      userVotedIndex: votedIndex,
      expiresAt: json['expires_at'] != null ? DateTime.tryParse(json['expires_at'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'question': question,
      'options': options.map((e) => e.toJson()).toList(),
      'total_votes': totalVotes,
      'user_voted_index': userVotedIndex,
      'expires_at': expiresAt?.toIso8601String(),
    };
  }

  PollModel copyWithVotedIndex(int optionIndex) {
    final List<PollOption> newOptions = [];
    int newTotal = totalVotes;
    for (int i = 0; i < options.length; i++) {
      if (i == optionIndex) {
        newOptions.add(PollOption(
          id: options[i].id,
          text: options[i].text,
          votes: options[i].votes + (userVotedIndex == null ? 1 : 0),
        ));
      } else if (userVotedIndex != null && i == userVotedIndex) {
        newOptions.add(PollOption(
          id: options[i].id,
          text: options[i].text,
          votes: (options[i].votes - 1).clamp(0, 999999),
        ));
      } else {
        newOptions.add(options[i]);
      }
    }
    if (userVotedIndex == null) {
      newTotal++;
    }
    return PollModel(
      id: id,
      question: question,
      options: newOptions,
      totalVotes: newTotal,
      userVotedIndex: optionIndex,
      expiresAt: expiresAt,
    );
  }
}

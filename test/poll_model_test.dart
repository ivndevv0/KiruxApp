import 'package:flutter_test/flutter_test.dart';
import 'package:kirux/src/models/post/poll_model.dart';

void main() {
  test('poll percentages use option counts and round to exactly 100%', () {
    final poll = PollModel.fromJson({
      'total_votes': 9,
      'options': [
        {'id': 'a', 'text': 'A', 'votes': 1},
        {'id': 'b', 'text': 'B', 'votes': 1},
        {'id': 'c', 'text': 'C', 'votes': 1},
      ],
    });

    final percentages = List.generate(poll.options.length, poll.getPercentage);

    expect(poll.totalVotes, 3);
    expect(percentages, [34.0, 33.0, 33.0]);
    expect(percentages.reduce((sum, percentage) => sum + percentage), 100.0);
  });

  test('changing a vote moves it without changing the total', () {
    final poll = PollModel.fromJson({
      'total_votes': 2,
      'user_voted_index': 0,
      'options': [
        {'id': 'a', 'text': 'A', 'votes': 1},
        {'id': 'b', 'text': 'B', 'votes': 1},
      ],
    });

    final changedVote = poll.copyWithVotedIndex(1);

    expect(changedVote.options.map((option) => option.votes), [0, 2]);
    expect(changedVote.totalVotes, 2);
  });
}

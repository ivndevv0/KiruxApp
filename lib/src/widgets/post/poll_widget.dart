import 'package:flutter/material.dart';
import 'package:kirux/src/widgets/common/adaptive_icon.dart';
import '../../models/post/poll_model.dart';
import '../../services/api/api_service.dart';
import '../../theme/app_theme.dart';

class PostPollWidget extends StatefulWidget {
  final PollModel poll;
  final String postId;
  final bool centerOptions;

  const PostPollWidget({
    super.key,
    required this.poll,
    required this.postId,
    this.centerOptions = false,
  });

  @override
  State<PostPollWidget> createState() => _PostPollWidgetState();
}

class _PostPollWidgetState extends State<PostPollWidget> {
  late PollModel _poll;
  bool _voting = false;

  @override
  void initState() {
    super.initState();
    _poll = widget.poll;
  }

  @override
  void didUpdateWidget(covariant PostPollWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.poll != widget.poll) {
      setState(() => _poll = widget.poll);
    }
  }

  Future<void> _vote(int index) async {
    if (_voting) return;
    if (_poll.hasVoted && _poll.userVotedIndex == index) return;
    setState(() => _voting = true);
    try {
      final updated = await ApiService.votePoll(widget.postId, index);
      if (updated != null && mounted) {
        setState(() => _poll = updated);
      } else if (mounted) {
        throw StateError('El servidor no devolvió el resultado de la encuesta.');
      }
    } catch (error) {
      if (mounted) {
        final message = error
            .toString()
            .replaceFirst(RegExp(r'^(Exception|StateError):\s*'), '');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('No se pudo registrar el voto: $message'),
          backgroundColor: AppTheme.errorColor,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _voting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final hasVoted = _poll.hasVoted;
    final total = _poll.totalVotes;
    // Keep the label on the same axis before and after the vote.
    final sideWidth = widget.centerOptions && hasVoted
        ? (MediaQuery.textScalerOf(context).scale(12) * 3.75).clamp(44.0, 68.0)
        : null;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.inputBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_poll.question.isNotEmpty) ...[
            Text(
              _poll.question,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: colors.text,
              ),
            ),
            const SizedBox(height: 10),
          ],
          ...List.generate(_poll.options.length, (idx) {
            final opt = _poll.options[idx];
            final pct = _poll.getPercentage(idx);
            final isSelected = _poll.userVotedIndex == idx;

            return GestureDetector(
              onTap: () => _vote(idx),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.only(bottom: 8),
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected
                        ? colors.primary
                        : colors.border.withValues(alpha: 0.8),
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: Stack(
                    alignment: widget.centerOptions
                        ? Alignment.centerLeft
                        : Alignment.topLeft,
                    children: [
                      if (hasVoted)
                        FractionallySizedBox(
                          widthFactor: (pct / 100.0).clamp(0.0, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? colors.primary.withValues(alpha: 0.25)
                                  : colors.subtext.withValues(alpha: 0.12),
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            if (isSelected || sideWidth != null)
                              SizedBox(
                                width: sideWidth ?? 24,
                                child: isSelected
                                    ? Align(
                                        alignment: Alignment.centerLeft,
                                        child: AdaptiveIcon(
                                          Icons.check_circle_rounded,
                                          size: 16,
                                          color: colors.primary,
                                        ),
                                      )
                                    : null,
                              ),
                            Expanded(
                              child: Text(
                                opt.text,
                                textAlign: widget.centerOptions
                                    ? TextAlign.center
                                    : TextAlign.start,
                                maxLines: widget.centerOptions ? 1 : null,
                                style: TextStyle(
                                  color: isSelected ? colors.primary : colors.text,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  fontSize: 13,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (hasVoted)
                              SizedBox(
                                width: sideWidth,
                                child: FittedBox(
                                  alignment: Alignment.centerRight,
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${pct.toStringAsFixed(0)}%',
                                    style: TextStyle(
                                      color: isSelected
                                          ? colors.primary
                                          : colors.subtext,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$total ${total == 1 ? 'voto' : 'votos'}',
                style: TextStyle(
                  color: colors.subtext,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (hasVoted)
                Text(
                  'Encuesta respondida',
                  style: TextStyle(
                    color: colors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

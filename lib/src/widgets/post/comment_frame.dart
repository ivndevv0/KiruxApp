import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../common/adaptive_icon.dart';

class CommentFrame extends StatelessWidget {
  final Widget body;
  final VoidCallback onReply;
  final List<Widget> leadingActions;
  final int replyCount;
  final bool expanded;
  final VoidCallback? onToggleReplies;

  const CommentFrame({
    super.key,
    required this.body,
    required this.onReply,
    this.leadingActions = const [],
    this.replyCount = 0,
    this.expanded = false,
    this.onToggleReplies,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        body,
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ...leadingActions,
            TextButton(
              onPressed: onReply,
              style: TextButton.styleFrom(
                foregroundColor: colors.primary,
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const Text('Responder'),
            ),
          ],
        ),
        if (replyCount > 0 && onToggleReplies != null)
          TextButton.icon(
            onPressed: onToggleReplies,
            style: TextButton.styleFrom(
              foregroundColor: colors.subtext,
              minimumSize: const Size(44, 44),
              padding: EdgeInsets.zero,
            ),
            icon: AdaptiveIcon(
                expanded
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                size: 18),
            label: Text(expanded
                ? 'Ocultar respuestas'
                : replyCount == 1
                    ? 'Ver 1 respuesta'
                    : 'Ver $replyCount respuestas'),
          ),
      ],
    );
  }
}

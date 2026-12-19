import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../common/adaptive_icon.dart';

class CommentFrame extends StatelessWidget {
  final Widget body;
  final VoidCallback onReply;
  final int replyCount;
  final bool expanded;
  final VoidCallback? onToggleReplies;
  const CommentFrame(
      {super.key,
      required this.body,
      required this.onReply,
      this.replyCount = 0,
      this.expanded = false,
      this.onToggleReplies});
  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final border = BorderSide(color: colors.border.withValues(alpha: .5));
    final hasReplies = replyCount > 0 && onToggleReplies != null;
    const outerRadius = BorderRadius.all(Radius.circular(14));
    Widget action(
      String label,
      IconData icon,
      VoidCallback onTap,
      BorderRadius radius,
    ) =>
        Expanded(
          child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 10),
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AdaptiveIcon(icon, size: 16, color: colors.primary),
                          const SizedBox(width: 5),
                          Flexible(
                              child: Text(label,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: colors.primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700))),
                        ])),
              )),
        );
    return Container(
      decoration: BoxDecoration(
        color: colors.inputBg,
        borderRadius: outerRadius,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: outerRadius,
        border: Border.fromBorderSide(border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: body,
          ),
          SizedBox(height: 1, child: ColoredBox(color: border.color)),
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: .06),
            ),
            child: Material(
              color: Colors.transparent,
              child: Row(children: [
                action(
                  'Responder',
                  Icons.reply_rounded,
                  onReply,
                  hasReplies
                      ? const BorderRadius.only(bottomLeft: Radius.circular(13))
                      : const BorderRadius.vertical(
                          bottom: Radius.circular(13)),
                ),
                if (hasReplies) ...[
                  SizedBox(
                      width: 1,
                      height: 26,
                      child: ColoredBox(color: border.color)),
                  action(
                    expanded
                        ? 'Ocultar respuestas'
                        : '$replyCount ${replyCount == 1 ? 'respuesta' : 'respuestas'}',
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    onToggleReplies!,
                    const BorderRadius.only(bottomRight: Radius.circular(13)),
                  ),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

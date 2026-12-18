import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../common/adaptive_icon.dart';

class QuotedResponseCard extends StatelessWidget {
  final AppColors colors;
  final String? author;
  final String content;
  final bool isPoll;
  final VoidCallback? onOpen;
  final Widget? media;

  const QuotedResponseCard(
      {super.key,
      required this.colors,
      this.author,
      required this.content,
      this.isPoll = false,
      this.onOpen,
      this.media});

  @override
  Widget build(BuildContext context) {
    final name = author?.trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Material(
        color: colors.card,
        shape: RoundedRectangleBorder(
            side: BorderSide(color: colors.border),
            borderRadius: BorderRadius.circular(14)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      AdaptiveIcon(
                          isPoll
                              ? Icons.poll_outlined
                              : Icons.subdirectory_arrow_right_rounded,
                          size: 18,
                          color: colors.subtext),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(
                              name == null || name.isEmpty
                                  ? 'Publicación original'
                                  : '@$name',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: colors.text,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700))),
                      if (isPoll) ...[
                        const SizedBox(width: 8),
                        Text('Encuesta',
                            style:
                                TextStyle(color: colors.subtext, fontSize: 12)),
                      ],
                    ]),
                    if (content.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(content,
                          maxLines: 8,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: colors.text,
                              fontSize: 14.5,
                              height: 1.45)),
                    ],
                    if (content.isEmpty && media == null) ...[
                      const SizedBox(height: 10),
                      Text('Ver el contenido de la publicación original',
                          style: TextStyle(
                              color: colors.subtext,
                              fontSize: 14,
                              height: 1.4)),
                    ],
                  ]),
            ),
            if (media != null) media!,
            if (onOpen != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 40),
                  child: Row(children: [
                    Expanded(
                        child: Text('Ver publicación original',
                            style: TextStyle(
                                color: colors.subtext, fontSize: 12.5))),
                    AdaptiveIcon(Icons.chevron_right_rounded,
                        size: 18, color: colors.subtext),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../screens/clips/clips_screen.dart';
import '../../screens/home/post_thread_screen.dart';
import '../common/adaptive_icon.dart';

class KiruxSharedMessageCard extends StatelessWidget {
  final String content;
  final Color color;
  const KiruxSharedMessageCard(
      {super.key, required this.content, required this.color});
  static RegExp get pattern =>
      RegExp(r'^\[KIRUX_(POST|CLIP):([a-zA-Z0-9_-]{1,128})\]$');
  static bool recognizes(String content) => pattern.hasMatch(content.trim());
  @override
  Widget build(BuildContext context) {
    final match = pattern.firstMatch(content.trim());
    if (match == null) return Text(content);
    final clip = match.group(1) == 'CLIP', id = match.group(2)!;
    return Semantics(
        button: true,
        label: clip ? 'Abrir clip en Kirux' : 'Abrir publicación en Kirux',
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => clip
                  ? ClipsScreen(active: true, initialClipId: id)
                  : PostThreadScreen(postId: id))),
          child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                AdaptiveIcon(
                    clip ? Icons.play_circle_outline : Icons.article_outlined,
                    color: color,
                    size: 30),
                const SizedBox(width: 12),
                Flexible(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                      Text(clip ? 'Clip de Kirux' : 'Publicación de Kirux',
                          style: TextStyle(
                              color: color, fontWeight: FontWeight.w700)),
                      Text('Toca para abrir',
                          style: TextStyle(
                              color: color.withValues(alpha: .8), fontSize: 12))
                    ])),
                const SizedBox(width: 12),
                AdaptiveIcon(Icons.chevron_right, color: color),
              ])),
        ));
  }
}

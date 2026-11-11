import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

List<TextSpan> parseRichText(
  String text, {
  TextStyle? baseStyle,
  TextStyle? highlightStyle,
  void Function(String hashtag)? onHashtag,
  void Function(String username)? onMention,
}) {
  final spans = <TextSpan>[];
  final regex = RegExp(r'(#[a-zA-Z0-9_\u00C0-\u017F]+|@[a-zA-Z0-9_\u00C0-\u017F]+|[^\s#@]+|\s+)');
  for (final match in regex.allMatches(text)) {
    final token = match.group(0)!;
    if (token.startsWith('#')) {
      final tag = token.substring(1);
      spans.add(
        TextSpan(
          text: token,
          style: highlightStyle ??
              const TextStyle(
                color: Color(0xFF00C853),
                fontWeight: FontWeight.w700,
              ),
          recognizer: onHashtag != null
              ? (TapGestureRecognizer()..onTap = () => onHashtag(tag))
              : null,
        ),
      );
    } else if (token.startsWith('@')) {
      final user = token.substring(1);
      spans.add(
        TextSpan(
          text: token,
          style: highlightStyle ??
              const TextStyle(
                color: Color(0xFF00C853),
                fontWeight: FontWeight.w700,
              ),
          recognizer: onMention != null
              ? (TapGestureRecognizer()..onTap = () => onMention(user))
              : null,
        ),
      );
    } else {
      spans.add(TextSpan(text: token, style: baseStyle));
    }
  }
  return spans;
}

List<String> extractMentions(String text) {
  final regex = RegExp(r'@([a-zA-Z0-9_\u00C0-\u017F]+)');
  return regex.allMatches(text).map((m) => m.group(1)!).toList();
}

List<String> extractHashtags(String text) {
  final regex = RegExp(r'#([a-zA-Z0-9_\u00C0-\u017F]+)');
  return regex.allMatches(text).map((m) => m.group(1)!).toList();
}

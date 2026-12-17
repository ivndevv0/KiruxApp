import 'package:flutter_test/flutter_test.dart';
import 'package:kirux/src/widgets/chat/send_to_kirux_sheet.dart';
import 'package:kirux/src/widgets/chat/kirux_shared_message_card.dart';

void main() {
  test('shared post and clip messages retain type and internal identifier', () {
    const id = '17d11f46-3440-4bf0-b7e1-61279ddf83a9';
    expect(kiruxSharedContent(id), '[KIRUX_POST:$id]');
    expect(kiruxSharedContent(id, isClip: true), '[KIRUX_CLIP:$id]');
    expect(KiruxSharedMessageCard.recognizes(kiruxSharedContent(id)), isTrue);
    expect(
        KiruxSharedMessageCard.recognizes(kiruxSharedContent(id, isClip: true)),
        isTrue);
  });
  test('share payload rejects external destinations and malformed identifiers',
      () {
    for (final id in ['', 'https://example.com', '../post', 'id]extra']) {
      expect(() => kiruxSharedContent(id), throwsArgumentError);
    }
    expect(
        KiruxSharedMessageCard.recognizes('[KIRUX_POST:https://example.com]'),
        isFalse);
    expect(KiruxSharedMessageCard.recognizes('prefix [KIRUX_CLIP:valid]'),
        isFalse);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kirux/src/services/api/krix_conversation_store.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('restores a conversation and isolates accounts', () async {
    final conversation = [
      {'text': 'Explica ese post', 'isUser': true}
    ];
    await KrixConversationStore.save('one', conversation);
    expect(await KrixConversationStore.load('one'), conversation);
    expect(await KrixConversationStore.load('two'), isEmpty);
    await KrixConversationStore.save('two', [
      {'text': 'Otro chat', 'isUser': true}
    ]);
    await KrixConversationStore.save('one', []);
    expect(await KrixConversationStore.load('one'), isEmpty);
    expect(
        (await KrixConversationStore.load('two')).single['text'], 'Otro chat');
  });
  test('keeps the most recent 100 messages', () async {
    await KrixConversationStore.save('one',
        List.generate(120, (i) => {'text': 'Mensaje $i', 'isUser': i.isEven}));
    final restored = await KrixConversationStore.load('one');
    expect(restored.length, 100);
    expect(restored.first['text'], 'Mensaje 20');
    expect(restored.last['text'], 'Mensaje 119');
  });
}

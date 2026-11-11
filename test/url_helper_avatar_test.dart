import 'package:flutter_test/flutter_test.dart';
import 'package:kirux/src/config/app_config.dart';
import 'package:kirux/src/utils/url_helper.dart';

void main() {
  test('un avatar placeholder inexistente activa el fallback local', () {
    expect(UrlHelper.fixMediaUrl('/media/noimg.png'), isEmpty);
    expect(
      UrlHelper.fixMediaUrl('${AppConfig.backendUrl}/media/noimg.png'),
      isEmpty,
    );
  });

  test('mantiene intactas las URLs de avatares personalizados', () {
    const avatar = 'https://cdn.example.test/avatars/persona.webp';
    expect(UrlHelper.fixMediaUrl(avatar), avatar);
  });
}

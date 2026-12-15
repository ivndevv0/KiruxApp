import 'package:flutter_test/flutter_test.dart';
import 'package:kirux/src/models/system/update_model.dart';
import 'package:kirux/src/services/system/update_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('la lista de espejos usa solo HTTPS y descarta duplicados', () {
    final urls = UpdateService.apkCandidateUrls(
      primaryUrl: 'https://update.kirux.eu/kirux/releases/Kirux-Android.apk',
    );

    expect(
      urls.first,
      'https://update.kirux.eu/kirux/releases/Kirux-Android.apk',
    );
    expect(
      urls,
      contains('https://updates.kirux.eu/kirux/releases/Kirux-Android.apk'),
    );
    expect(urls.every((url) => url.startsWith('https://')), isTrue);
    expect(
      urls,
      contains('https://update.kirux.eu/kirux/releases/Kirux-Android.apk'),
    );
    expect(urls.toSet().length, urls.length);
  });

  test('resuelve rutas relativas del manifiesto contra el backend', () {
    final urls = UpdateService.apkCandidateUrls(
      primaryUrl: '/kirux/releases/Kirux-Android.apk',
    );

    expect(
      urls.first,
      'https://updates.kirux.eu/kirux/releases/Kirux-Android.apk',
    );
  });

  test('ignora URLs inválidas o vacías del manifiesto', () {
    final urls = UpdateService.apkCandidateUrls(primaryUrl: '   ');

    expect(urls.contains(''), isFalse);
    expect(urls, isNotEmpty);
  });

  test(
    'el último espejo que funcionó se intenta primero para la misma build',
    () async {
      SharedPreferences.setMockInitialValues({
        UpdateService.prefKeyLastGoodApkUrl:
            'https://updates.kirux.eu/kirux/releases/Kirux-Android.apk|155',
      });

      final urls = await UpdateService.buildApkCandidates(
        primaryUrl: 'https://update.kirux.eu/kirux/releases/Kirux-Android.apk',
        versionCode: 155,
      );

      expect(
        urls.first,
        'https://updates.kirux.eu/kirux/releases/Kirux-Android.apk',
      );
    },
  );

  test('no prioriza un espejo guardado del servidor retirado', () async {
    SharedPreferences.setMockInitialValues({
      UpdateService.prefKeyLastGoodApkUrl:
          'https://legacy.example/kirux/releases/Kirux-Android.apk|4235',
    });

    final urls = await UpdateService.buildApkCandidates(
      primaryUrl: 'https://update.kirux.eu/kirux/releases/Kirux-Android.apk',
      versionCode: 4235,
    );

    expect(
      urls.first,
      'https://update.kirux.eu/kirux/releases/Kirux-Android.apk',
    );
    expect(urls.any((url) => url.contains('legacy.example')), isFalse);
  });

  test('detecta builds nuevas aunque la versión semántica sea igual', () {
    expect(
      UpdateModel.isNewerVersion(
        currentVersion: '0.4.46',
        currentBuild: 4230,
        remoteVersion: '0.4.46',
        remoteBuild: 4234,
      ),
      isTrue,
    );
    expect(
      UpdateModel.isNewerVersion(
        currentVersion: '0.4.46',
        currentBuild: 4234,
        remoteVersion: '0.4.46',
        remoteBuild: 4234,
      ),
      isFalse,
    );
  });

  test('conserva la versión publicada aunque ya esté instalada', () {
    final update = UpdateModel.upToDate(
      currentVersion: '0.5.19',
      currentBuild: 6301,
      publishedVersion: '0.5.19',
      publishedBuild: 6301,
      apkUrl: 'https://updates.kirux.eu/releases/Kirux-Android.apk',
    );

    expect(update.updateAvailable, isFalse);
    expect(update.version, '0.5.19');
    expect(update.versionCode, 6301);
    expect(update.apkUrl, 'https://updates.kirux.eu/releases/Kirux-Android.apk');
  });

  test('lee versión y checksum del manifiesto estático publicado', () {
    final checksum = List.filled(64, 'a').join();
    final update = UpdateModel.fromJson(
      {
        'publishedAt': '2026-12-15T12:00:00Z',
        'android': {
          'version': '0.5.19',
          'versionCode': 6302,
          'apkUrl':
              'https://updates.kirux.eu/kirux/releases/Kirux-Android.apk',
          'apkName': 'Kirux-Android.apk',
          'fileSize': 12345,
          'sha256': checksum,
          'changelog': ['Interfaz simplificada.'],
        },
      },
      currentVersion: '0.5.19',
      currentBuild: 6301,
    );

    expect(update.updateAvailable, isTrue);
    expect(update.versionCode, 6302);
    expect(update.apkUrl,
        'https://updates.kirux.eu/kirux/releases/Kirux-Android.apk');
    expect(update.fileSize, 12345);
    expect(update.sha256, checksum);
  });

  test('rechaza URLs HTTP aunque vengan del manifiesto', () {
    expect(
      UpdateService.normalizeApkUrl('http://evil.example/app.apk'),
      isNull,
    );
    expect(
      UpdateService.apkCandidateUrls(
        primaryUrl: 'https://update.kirux.eu/kirux/releases/Kirux-Android.apk',
      ).every((url) => url.startsWith('https://')),
      isTrue,
    );
  });

  test('un espejo con APK dañado no se reintenta en la misma build', () async {
    const broken = 'https://updates.kirux.eu/kirux/releases/Kirux-Android.apk';
    SharedPreferences.setMockInitialValues({
      UpdateService.prefKeyBadApkUrls:
          '[{"url":"$broken","build":155,"ts":${DateTime.now().millisecondsSinceEpoch}}]',
    });

    final urls = await UpdateService.buildApkCandidates(
      primaryUrl: broken,
      versionCode: 155,
    );

    expect(urls, isNot(contains(broken)));
    expect(urls, isEmpty);
  });

  test('usa el espejo sano si otro ya entregó un APK dañado', () async {
    const broken = 'https://update.kirux.eu/kirux/releases/Kirux-Android.apk';
    const healthy = 'https://updates.kirux.eu/kirux/releases/Kirux-Android.apk';
    SharedPreferences.setMockInitialValues({
      UpdateService.prefKeyBadApkUrls:
          '[{"url":"$broken","build":155,"ts":${DateTime.now().millisecondsSinceEpoch}}]',
    });

    final urls = await UpdateService.buildApkCandidates(
      primaryUrl: broken,
      versionCode: 155,
    );

    expect(urls, [healthy]);
  });

  test('el registro de espejos dañados caduca pasadas 6 horas', () async {
    const broken = 'https://updates.kirux.eu/kirux/releases/Kirux-Android.apk';
    final staleTs = DateTime.now()
        .subtract(UpdateService.badApkUrlTtl + const Duration(minutes: 5))
        .millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      UpdateService.prefKeyBadApkUrls:
          '[{"url":"$broken","build":155,"ts":$staleTs}]',
    });

    final urls = await UpdateService.buildApkCandidates(
      primaryUrl: broken,
      versionCode: 155,
    );

    expect(urls, contains(broken));
  });

  test('describeDownloadError expone el mensaje de un APK descartado', () {
    final message = UpdateService.describeDownloadError(
      const ApkDownloadException('paquete dañado en todos los espejos'),
    );

    expect(message, contains('paquete dañado'));
  });

  test('describeDownloadError traduce fallos de red genéricos', () {
    final message = UpdateService.describeDownloadError(StateError('boom'));

    expect(message, contains('boom'));
  });
}

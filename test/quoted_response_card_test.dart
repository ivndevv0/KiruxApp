import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kirux/src/models/post/post_model.dart';
import 'package:kirux/src/theme/app_theme.dart';
import 'package:kirux/src/widgets/post/quoted_response_card.dart';

void main() {
  setUpAll(() async {
    final font = File(
        'E:/Flutter/bin/cache/artifacts/material_fonts/roboto-regular.ttf');
    if (font.existsSync()) {
      final loader = FontLoader('Roboto')
        ..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync())));
      await loader.load();
    }
  });
  test('legacy replies preserve original author and separate commentary', () {
    final info = PostModel.extractRepostInfo(
        '[REPOST:abc] RT @lunavega: La ciudad después de la lluvia. [Repost opinion]: Esta foto merece una portada.');
    expect(info!.originalAuthor, 'lunavega');
    expect(info.originalContent, 'La ciudad después de la lluvia.');
    expect(info.commentary, 'Esta foto merece una portada.');
    expect(info.originalPostId, 'abc');
  });
  for (final dark in [true, false]) {
    for (final width in [320.0, 390.0]) {
      testWidgets('reply card ${dark ? "dark" : "light"} $width',
          (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final colors = dark ? AppColors.dark : AppColors.light;
        var opened = false;
        final key = GlobalKey();
        await tester.pumpWidget(MaterialApp(
          theme:
              ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
          home: MediaQuery(
            data: MediaQueryData(
                size: Size(width, 844),
                textScaler: TextScaler.linear(width == 320 ? 1.5 : 1)),
            child: Scaffold(
                backgroundColor: colors.bg,
                body: SafeArea(
                  child: RepaintBoundary(
                      key: key,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text('Esta foto merece una portada.',
                                    style: TextStyle(
                                        color: colors.text, fontSize: 17))),
                            QuotedResponseCard(
                                colors: colors,
                                author: 'lunavega',
                                content:
                                    'La ciudad después de la lluvia. Un paseo, la cámara y todos esos colores.',
                                onOpen: () => opened = true),
                          ])),
                )),
          ),
        ));
        await tester.pumpAndSettle();
        expect(find.text('@lunavega'), findsOneWidget);
        expect(tester.takeException(), isNull);
        if (Platform.environment['KIRUX_UI_SHOTS'] == '1') {
          final boundary =
              key.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          Directory('build/response-preview').createSync(recursive: true);
          File('build/response-preview/${dark ? "dark" : "light"}-${width.toInt()}.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        }
        await tester.tap(find.text('Ver publicación original'));
        expect(opened, isTrue);
      });
    }
  }
}

// The strings the durability cover card prints, in Arabic, as a picture.
// The word changed, so the picture is the check: the title, the field label and
// the condition the engine names all say one thing.
@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _load(String family, String path) async {
  final File f = File(path);
  if (!f.existsSync()) return;
  final FontLoader l = FontLoader(family);
  l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
  await l.load();
}

void main() {
  setUpAll(() async {
    await _load('Inter', 'assets/fonts/Inter.ttf');
    await _load('IBM Plex Sans Arabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
  });

  testWidgets('the cover card in Arabic', (WidgetTester tester) async {
    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    await tester.binding.setSurfaceSize(const Size(360, 230));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final ThemeData theme =
        AppTheme.build(Brightness.dark, isAr: true, webFonts: false);
    await tester.pumpWidget(MaterialApp(
      theme: theme,
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(
          key: const ValueKey<String>('shot'),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(tr('Durability cover'), style: theme.textTheme.titleMedium),
                  const SizedBox(height: 10),
                  Text(tr('Cover to durability'), style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 10),
                  Text(tr('Durability condition'), style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 10),
                  Text(tr('slab.cover.bothLegs'), style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final RenderRepaintBoundary boundary = tester
        .renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey<String>('shot')));
    final Uint8List? bytes = await tester.runAsync<Uint8List?>(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    });
    expect(bytes, isNotNull);
    Directory('/downloads').createSync(recursive: true);
    File('/downloads/cover-words-ar.png').writeAsBytesSync(bytes!);
    // ignore: avoid_print
    print('SHOT /downloads/cover-words-ar.png');
  });
}

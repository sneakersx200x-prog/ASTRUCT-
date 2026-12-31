// The tie page's section at the card's own width: the picture main asks for.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/painters/tie_beam_sketch_painter.dart';
import 'package:astruct/screens/foundation/tie_beams_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

import '../support/screen_png.dart';

Future<void> _fonts() async {
  const Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Roboto': 'assets/fonts/Inter.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

final GlobalKey shot = GlobalKey();

void main() {
  setUpAll(_fonts);

  testWidgets('the tie section, 360 wide', (WidgetTester t) async {
    t.view.devicePixelRatio = 2.0;
    t.view.physicalSize = const Size(720, 3000);
    addTearDown(t.view.reset);
    useLanguageForSession('ar');

    final AppState app = AppState(webFonts: false)..isAr = true;
    app.openProject(referenceProject());
    addTearDown(app.dispose);

    await t.pumpWidget(AppScope(
      state: app,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: RepaintBoundary(
            key: shot, child: const Scaffold(body: TieBeamsScreen())),
      ),
    ));
    await t.pumpAndSettle();

    final Finder paint = find.byWidgetPredicate(
        (Widget w) => w is CustomPaint && w.painter is TieBeamSketchPainter);
    expect(paint, findsOneWidget, reason: 'the page opens on its section');
    final Size box = t.getSize(paint);
    // ignore: avoid_print
    print('DRAWN ${box.width.toStringAsFixed(0)}x${box.height.toStringAsFixed(0)} px');

    final File png = await savePng(t, shot, 'tie_beams_360');
    expect(png.existsSync(), isTrue);
  });
}

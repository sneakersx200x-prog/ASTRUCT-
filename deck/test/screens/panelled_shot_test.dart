// The panelled floor's plan at the card's own width: the picture main asks for.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/painters/panelled_sketch_painter.dart';
import 'package:astruct/screens/panelled/panelled_screen.dart';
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

Future<void> _open(WidgetTester t, Project p) async {
  final AppState app = AppState(webFonts: false)..isAr = true;
  app.openProject(p);
  addTearDown(app.dispose);
  await t.pumpWidget(AppScope(
    state: app,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: RepaintBoundary(
          key: shot, child: const Scaffold(body: PanelledScreen())),
    ),
  ));
  await t.pumpAndSettle();
}

Finder get _plans => find.byWidgetPredicate(
    (Widget w) => w is CustomPaint && w.painter is PanelledSketchPainter);

void main() {
  setUpAll(_fonts);

  testWidgets('the panel and its two beams, 360 wide', (WidgetTester t) async {
    t.view.devicePixelRatio = 2.0;
    t.view.physicalSize = const Size(720, 3000);
    addTearDown(t.view.reset);
    useLanguageForSession('ar');

    await _open(t, Project(name: 'لوحة', modules: <String, Map<String, dynamic>>{}));

    expect(_plans, findsOneWidget, reason: 'the page opens on its panel');
    final PanelledSketchPainter p =
        t.widget<CustomPaint>(_plans).painter! as PanelledSketchPainter;
    // ignore: avoid_print
    print('PAINTER Lx=${p.shortSpanM} Ly=${p.longSpanM} b=${p.beamWidthMm} '
        'drawn=${p.drawnPlan!.width.toStringAsFixed(0)}x'
        '${p.drawnPlan!.height.toStringAsFixed(0)}');

    final File png = await savePng(t, shot, 'panelled_360');
    expect(png.existsSync(), isTrue);
  });

  testWidgets('the drawing prints the project it was given, not the defaults',
      (WidgetTester t) async {
    t.view.devicePixelRatio = 2.0;
    t.view.physicalSize = const Size(720, 3000);
    addTearDown(t.view.reset);
    useLanguageForSession('ar');

    await _open(t, Project(name: 'لوحة', modules: <String, Map<String, dynamic>>{
      'panelled': <String, dynamic>{
        'shortSpan': 3.7,
        'longSpan': 8.3,
        'width': 377.0,
      },
    }));

    final PanelledSketchPainter p =
        t.widget<CustomPaint>(_plans).painter! as PanelledSketchPainter;
    expect(p.shortSpanM, 3.7);
    expect(p.longSpanM, 8.3);
    expect(p.beamWidthMm, 377.0);
  });
}

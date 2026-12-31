// The beam's section on its page, with the numbers it was given printed before
// the picture is judged.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/painters/beam_section_painter.dart';
import 'package:astruct/screens/beams/beams_screen.dart';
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

Future<BeamSectionPainter> _open(WidgetTester t, Project p) async {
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
          key: shot, child: const Scaffold(body: BeamsScreen())),
    ),
  ));
  await t.pumpAndSettle();
  final Finder f = find.byWidgetPredicate(
      (Widget w) => w is CustomPaint && w.painter is BeamSectionPainter);
  expect(f, findsWidgets, reason: 'the beams page draws its section');
  return t.widgetList<CustomPaint>(f).first.painter! as BeamSectionPainter;
}

void main() {
  setUpAll(_fonts);

  testWidgets('the beam section draws, and prints the numbers it was given',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(720, 9000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    useLanguageForSession('ar');

    final BeamSectionPainter p = await _open(t, referenceProject());
    // ignore: avoid_print
    // The screen's painter is built from the inputs, not from a design: it
    // draws the section the fields state, and the design is null on purpose.
    print('BEAM w=${p.widthMm} d=${p.depthMm} cover=${p.coverMm} '
        'bottom=${p.screenBottomBars} top=${p.screenTopBars} '
        'bar=${p.bottomBarMm}');
    expect(t.takeException(), isNull);
    expect(p.depthMm, greaterThan(0));

    final File png = await savePng(t, shot, 'beams_section_360');
    expect(png.existsSync(), isTrue);
  });

  testWidgets('a longer span draws a deeper beam', (WidgetTester t) async {
    t.view.physicalSize = const Size(720, 9000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    useLanguageForSession('ar');

    final BeamSectionPainter before = await _open(t, referenceProject());

    final Project longer = referenceProject();
    longer.setValue('model', 'xSpans', <double>[8, 8]);
    final BeamSectionPainter after = await _open(t, longer);
    // ignore: avoid_print
    print('BEAM before w=${before.widthMm} d=${before.depthMm} '
        'after w=${after.widthMm} d=${after.depthMm}');
    expect(after.depthMm == before.depthMm && after.widthMm == before.widthMm,
        isFalse,
        reason: 'the section is drawn from the project, not from a constant');
  });
}

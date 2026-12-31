// The flat slab's section is drawn from the numbers on the page.
//
// The painter takes an input and a result, and the page builds both from its
// own fields. So the only thing to hold the drawing to is the fields: what the
// engineer typed is what the section is drawn at. A section drawn on the app's
// suggestions while the fields say something else is a drawing of a different
// slab, and it looks exactly like a correct one.
//
// The numbers below are chosen so a wrong source cannot pass: 213 mm is not a
// thickness anybody types and not the page's default 200, 7.3 by 5.9 m is not
// its 6.0 by 5.0, and Ø13 over 37 MPa is not its Ø12 over 30.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/painters/flat_slab_section_painter.dart';
import 'package:astruct/screens/flat_slab_screen.dart';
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

Project _flat() {
  final Project p = referenceProject();
  p.setValue('flatSlab', 'spanX', 7.3);
  p.setValue('flatSlab', 'spanY', 5.9);
  p.setValue('flatSlab', 'thickness', 213);
  p.setValue('flatSlab', 'barDia', 13);
  p.setValue('flatSlab', 'fcu', 37);
  p.setValue('flatSlab', 'fy', 430);
  p.setValue('flatSlab', 'cover', 27);
  return p;
}

Future<void> _open(WidgetTester t, Project p) async {
  useLanguageForSession('ar');
  final AppState app = AppState(webFonts: false)
    ..isAr = true
    ..openProject(p);
  addTearDown(app.dispose);
  t.view.devicePixelRatio = 2.0;
  t.view.physicalSize = const Size(720, 2600);
  addTearDown(t.view.reset);
  await t.pumpWidget(AppScope(
    state: app,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: RepaintBoundary(
          key: shot, child: const Scaffold(body: FlatSlabScreen())),
    ),
  ));
  await t.pumpAndSettle();
}

List<FlatSlabSectionPainter> _sections(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((CustomPaint c) => c.painter)
    .whereType<FlatSlabSectionPainter>()
    .toList();

void main() {
  setUpAll(_fonts);

  testWidgets('the section is drawn at the numbers on the page',
      (WidgetTester t) async {
    await _open(t, _flat());
    final List<FlatSlabSectionPainter> sections = _sections(t);
    // ignore: avoid_print
    print('FLAT SLAB sections=${sections.length} '
        't=${sections.map((FlatSlabSectionPainter s) => s.input.thicknessMm).toList()} '
        'sx=${sections.map((FlatSlabSectionPainter s) => s.input.spanXM).toList()} '
        'sy=${sections.map((FlatSlabSectionPainter s) => s.input.spanYM).toList()} '
        'bar=${sections.map((FlatSlabSectionPainter s) => s.input.barDiaMm).toList()} '
        'fcu=${sections.map((FlatSlabSectionPainter s) => s.input.fcu).toList()}');
    expect(sections, isNotEmpty,
        reason: 'the flat slab page drew no section at all');
    final FlatSlabSectionPainter s = sections.first;
    expect(s.input.thicknessMm, 213,
        reason: 'the page holds 213 mm and the section was drawn at '
            '${s.input.thicknessMm}');
    expect(s.input.spanXM, 7.3,
        reason: 'the page holds 7.3 m and the section was drawn at '
            '${s.input.spanXM} m');
    expect(s.input.spanYM, 5.9,
        reason: 'the page holds 5.9 m and the section was drawn at '
            '${s.input.spanYM} m');
    expect(s.input.barDiaMm, 13,
        reason: 'the page holds Ø13 and the section was drawn at '
            'Ø${s.input.barDiaMm}');
    expect(s.input.fcu, 37,
        reason: 'the page holds 37 MPa and the section was drawn at '
            '${s.input.fcu}');
    expect(t.takeException(), isNull);

    final File png = await savePng(t, shot, 'flat_slab_section_360');
    expect(png.existsSync(), isTrue);
  });
}

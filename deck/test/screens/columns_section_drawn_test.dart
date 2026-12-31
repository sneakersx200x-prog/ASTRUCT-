// The column's section on its page, with the numbers it was given printed
// before the picture is judged: a drawing read by eye alone says nothing about
// whether it drew the design or a default.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/painters/column_section_painter.dart';
import 'package:astruct/screens/column/columns_screen.dart';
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

Future<ColumnSectionPainter> _open(WidgetTester t, Project p) async {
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
          key: shot, child: const Scaffold(body: ColumnsScreen())),
    ),
  ));
  await t.pumpAndSettle();
  final Finder f = find.byWidgetPredicate(
      (Widget w) => w is CustomPaint && w.painter is ColumnSectionPainter);
  expect(f, findsWidgets, reason: 'the column page draws its section');
  return t.widgetList<CustomPaint>(f).first.painter! as ColumnSectionPainter;
}

void main() {
  setUpAll(_fonts);

  testWidgets('the column section draws, and prints the numbers it was given',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(720, 9000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    useLanguageForSession('ar');

    final ColumnSectionPainter p = await _open(t, referenceProject());
    // ignore: avoid_print
    print('COLUMN b=${p.bMm} h=${p.hMm} bars=${p.barCount} '
        'bar=${p.barDiaMm} cover=${p.coverMm} tie=${p.tieDiaMm}');
    expect(t.takeException(), isNull);
    expect(p.bMm, greaterThan(0));
    expect(p.hMm, greaterThan(0));
    expect(p.barCount, greaterThan(0));

    final File png = await savePng(t, shot, 'columns_section_360');
    expect(png.existsSync(), isTrue);
  });

  testWidgets('a wider building draws a wider column', (WidgetTester t) async {
    t.view.physicalSize = const Size(720, 9000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    useLanguageForSession('ar');

    final ColumnSectionPainter before =
        await _open(t, referenceProject());

    // The same building with a different column: a number that cannot come out
    // of the reference, so a section drawn from a default cannot pass.
    final Project wider = referenceProject();
    wider.setValue('model', 'columnSideM', 0.4);
    final ColumnSectionPainter after = await _open(t, wider);
    // ignore: avoid_print
    print('COLUMN before b=${before.bMm} h=${before.hMm} '
        'after b=${after.bMm} h=${after.hMm}');
    expect(after.bMm == before.bMm && after.hMm == before.hMm, isFalse,
        reason: 'the section is drawn from the project, not from a constant');
  });
}

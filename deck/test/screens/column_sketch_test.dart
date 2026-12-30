import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/painters/column_sketch_painter.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import '../support/screen_png.dart';

Project _bare() {
  final Project p = Project(name: 'عارية');
  p.modules['model'] = <String, dynamic>{
    'xSpans': <double>[4.0, 4.0, 4.0],
    'ySpans': <double>[4.0, 4.0],
    'storeyHeights': <double>[3.0],
    'floors': 1.0,
    'columnSideM': 0.4,
    'beamWidthM': 0.25,
    'slabThicknessM': 0.14,
  };
  return p;
}

Future<void> _load(String family, String path) async {
  final File f = File(path);
  if (!f.existsSync()) return;
  final FontLoader l = FontLoader(family)
    ..addFont(Future<ByteData>.value(
        ByteData.view(Uint8List.fromList(f.readAsBytesSync()).buffer)));
  await l.load();
}

// The columns page draws the column it has, before any design runs.
//
// The page drew nothing until the design existed: on a project with a grid and
// no materials it opened on a card and no shape, so a reader could not tell a
// page waiting for him from a page with nothing on it. The sketch is the size
// the model holds, and it says the bars and the cover are still to come.
void main() {
  testWidgets('the columns page draws before the design', (WidgetTester t) async {
    await _load('IBM Plex Sans Arabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _load('Inter', 'assets/fonts/Inter.ttf');
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    final AppState state = AppState(isAr: true, webFonts: false)
      ..openProject(_bare())
      ..navId = 'columns';
    addTearDown(state.dispose);
    final GlobalKey key = GlobalKey();
    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: key,
          child: const Directionality(
            textDirection: TextDirection.rtl,
            child: AppShell(),
          ),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));

    final Finder paint = find.byWidgetPredicate(
      (Widget w) => w is CustomPaint && w.painter is ColumnSketchPainter,
    );
    expect(paint, findsOneWidget, reason: 'the page draws the column it has');
    final Size s = t.getSize(paint);
    // ignore: avoid_print
    final Rect r = t.getRect(paint);
    expect(s.width, greaterThan(280), reason: 'the section takes the card');
    expect(s.height, greaterThan(180));
    expect(r.top, greaterThan(0));
    await savePng(t, key, 'colsketch');
  });
}

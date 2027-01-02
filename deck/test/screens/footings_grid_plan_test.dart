import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/painters/footings_grid_painter.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/widgets/section_card.dart';
import 'package:astruct/theme/app_theme.dart';
import '../support/screen_png.dart';

Future<void> _load(String family, String path) async {
  final File f = File(path);
  if (!f.existsSync()) return;
  final FontLoader l = FontLoader(family)
    ..addFont(Future<ByteData>.value(
        ByteData.view(Uint8List.fromList(f.readAsBytesSync()).buffer)));
  await l.load();
}

// A footings page whose design has sized no pad still has a drawing.
//
// The page opened on the soil card and a list of checks and drew nothing, so a
// reader could not tell a page waiting for him from a page with nothing on it.
// The grid the columns stand on is the one drawing that exists before a pad
// does, and it carries the building's two dimensions and the column's size.
void main() {
  testWidgets('footings page on a project with no pads', (WidgetTester t) async {
    await _load('IBM Plex Sans Arabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _load('Inter', 'assets/fonts/Inter.ttf');
    await _load('MaterialIcons', 'test/fixtures/fonts/MaterialIcons-Regular.otf');
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    // No safe bearing: the footings cannot be sized, so there is no pad to
    // draw and the page shows the grid the columns stand on.
    final Project p = referenceProject()..setValue('soil', 'bearing', 0.0);
    final AppState state = AppState(isAr: true, webFonts: false)
      ..openProject(p)
      ..navId = 'footings';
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
        (Widget w) => w is CustomPaint && w.painter is FootingsGridPainter);
    expect(paint, findsOneWidget,
        reason: 'a project with no sized footing still draws the grid its '
            'columns stand on');
    final Size box = t.getSize(paint);
    expect(box.width, greaterThan(280));
    expect(box.height, greaterThan(180));
    final Rect plan = t.getRect(paint);
    final Rect fields = t.getRect(find.byType(SectionCard).first);
    expect(plan.top, lessThan(fields.top),
        reason: 'the plan is the first thing on the page, not the last');
    await savePng(t, key, 'footgrid');
  });
}

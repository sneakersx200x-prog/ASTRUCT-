import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/plan_editor/plan_source.dart';
import 'package:astruct/screens/plan_editor_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _loadFonts() async {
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
    if (e.key == 'Roboto') {
      final File ar = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
      if (ar.existsSync()) {
        l.addFont(Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

Widget _app(AppState s) => AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const PlanEditorScreen(),
      ),
    );

Future<AppState> _open(WidgetTester t) async {
  useLanguageForSession('ar');
  final AppState app = AppState(webFonts: false)
    ..isAr = true
    ..openProject(Project(name: 'جديد'));
  addTearDown(app.dispose);
  t.view.devicePixelRatio = 1.0;
  t.view.physicalSize = const Size(360, 780);
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(app));
  await t.pumpAndSettle();
  return app;
}

/// Five walls and one opening: a whole room from the library (four walls and
/// the door in the first one), and one wall drawn by hand.
Future<AppState> _fiveWalls(WidgetTester t) async {
  final AppState app = await _open(t);
  await t.tap(find.byTooltip(tr('Add')));
  await t.pumpAndSettle();
  await t.tap(find.text(tr('A whole room')).last);
  await t.pumpAndSettle();

  await t.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
  await t.pumpAndSettle();
  final Rect r = t.getRect(find.byType(PlanCanvas));
  final TestGesture g = await t.startGesture(r.topLeft + const Offset(60, 300));
  await t.pump();
  await g.moveBy(const Offset(60, 10));
  await t.pump();
  await g.moveBy(const Offset(120, 40));
  await t.pump();
  await g.up();
  await t.pumpAndSettle();
  return app;
}

void main() {
  setUpAll(_loadFonts);

  // The number the man read as zero. It was five all along - `arCount(5)` is
  // U+0665 and the bar hides the count outright when the sheet is empty, so a
  // ٠ could not be printed beside five walls. What was wrong is the size: the
  // count sat at 11 px muted, and ٥ at 11 px is a hair-thin ring that reads as
  // a dot. So the count now takes the size and weight of the rows count in the
  // bar under the sheet, and the two are compared here rather than the number
  // being checked against a picture.
  testWidgets('the wall count is the same size as the rows count beside it', (
    WidgetTester t,
  ) async {
    final AppState app = await _fiveWalls(t);
    final PlanSource src = planSourceOf(app.project);
    expect(src.walls.length, 5, reason: 'four from the room and one drawn');
    expect(src.openings.length, 1, reason: 'the door the room cuts in its first wall');

    final String walls = arCount(
      5,
      en: 'wall',
      enPlural: 'walls',
      one: tr('one wall'),
      two: tr('two walls'),
      few: tr('walls (3-10)'),
      many: tr('walls (11+)'),
    );
    expect(walls.contains('\u0665'), isTrue,
        reason: 'five in Arabic-Indic digits is U+0665, not U+0660');
    expect(find.text(walls), findsOneWidget,
        reason: 'the bar prints the count for five walls');

    final Text wallText = t.widget<Text>(find.text(walls));
    final Text rowsText = t.widget<Text>(find.text(trf('rows ({0})', <String>['6'])));
    expect(wallText.style?.fontSize, rowsText.style?.fontSize,
        reason: 'the two counts sit one above the other and must match');
    expect(wallText.style?.fontWeight, rowsText.style?.fontWeight);
    expect(wallText.style?.fontSize, 12,
        reason: '11 px is where ٥ reads as ٠');

    // A count shrunk to fit is a count back at a size nobody can read, so the
    // bar is checked for the shrink and not only for the style it was given:
    // each count must lay out at its own height inside the width it was given.
    // The counts moved to the rows bar under the drawing, where nothing shares
    // their row: the header is seven fingertip targets wide on a phone. What
    // still has to hold is that they are drawn at their own size and sit
    // beside the row total.
    final Finder rowsRow = find
        .ancestor(
            of: find.text(trf('rows ({0})', <String>['6'])),
            matching: find.byType(Row))
        .first;
    expect(find.descendant(of: rowsRow, matching: find.text(walls)), findsOneWidget,
        reason: 'the wall count is in the rows bar, beside the total');
    expect(t.getSize(find.text(walls)).height, greaterThanOrEqualTo(16.0),
        reason: '17 px is 12 px type; anything less is a shrunk count');
    expect(t.getSize(find.text(walls)).width, lessThanOrEqualTo(360.0),
        reason: 'the count fits the bar at its own size');

    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('goldens/plan_counter_bar.png'));
  });
}

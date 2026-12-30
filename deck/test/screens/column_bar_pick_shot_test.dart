// A bar picked in the column's section: the drawing rings it, and the screen
// knows which bar it is.
//
//   flutter test test/screens/column_bar_pick_shot_test.dart --update-goldens
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/painters/column_section_painter.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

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

Project _project() => Project(
  name: 'columns page',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
      'columnBraceX': 1,
      'columnBraceY': 1,
      'braceConditions': true,
    },
    'loads': <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.995,
      'plaster': 0.4,
      'partitions': 1.0,
      'extra': 0.0,
      'roofFinishes': 2.0,
      'live': 2.0,
      'roofLive': 2.0,
    },
    'slab': <String, dynamic>{'fcu': 30, 'fy': 420},
  },
);

Widget _host(AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
    debugShowCheckedModeBanner: false,
    builder: (BuildContext c, Widget? w) =>
        Directionality(textDirection: TextDirection.rtl, child: w!),
    home: const Scaffold(body: ColumnsScreen()),
  ),
);

void main() {
  setUpAll(_fonts);

  testWidgets('a picked bar is ringed and the screen knows which one', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');

    final AppState state = AppState(webFonts: false)..isAr = true;
    state.openProject(_project());
    addTearDown(state.dispose);
    await tester.pumpWidget(_host(state));
    await tester.pumpAndSettle();

    // The section lives in the mode where the engineer states it; the engine
    // mode is a table of rows and draws no section to pick in.
    await tester.tap(find.text(tr('I have a section')));
    await tester.pumpAndSettle();

    // The section the screen drew, and the bar under a point on it. The point
    // is found with the painter's own hit-test, so the test picks a bar the
    // same way a finger does.
    // The section is below the tables; the list builds only what it shows, so
    // the page is scrolled to it the way he would.
    for (int i = 0; i < 12; i++) {
      if (find
          .byWidgetPredicate(
            (Widget w) => w is CustomPaint && w.painter is ColumnSectionPainter,
          )
          .evaluate()
          .isNotEmpty) {
        break;
      }
      await tester.drag(find.byType(ListView).first, const Offset(0, -320));
      await tester.pumpAndSettle();
    }

    final Finder sections = find.byWidgetPredicate(
      (Widget w) => w is CustomPaint && w.painter is ColumnSectionPainter,
    );
    expect(sections, findsWidgets, reason: 'the page draws a section to pick in');
    final Finder first = sections.first;
    // In the viewport, not merely in the tree: a list keeps items alive off the
    // screen, and a finger on those coordinates lands on whatever is drawn
    // there - which is not the section, and reads as a tap the page ignored.
    await tester.ensureVisible(first);
    await tester.pumpAndSettle();
    final Rect rect = tester.getRect(first);
    final ColumnSectionPainter painter =
        (tester.widget<CustomPaint>(first)).painter! as ColumnSectionPainter;

    Offset? onBar;
    // Every pixel, not every third: the section is drawn to the card, and on a
    // page with more than one group the section is small enough that a 3 px
    // step walks between the bars and reports that none can be reached.
    for (double y = 1; y < rect.height && onBar == null; y += 1) {
      for (double x = 1; x < rect.width; x += 1) {
        if (painter.barIndexAt(Offset(x, y), rect.size) != null) {
          onBar = Offset(x, y);
          break;
        }
      }
    }
    expect(onBar, isNotNull, reason: 'no bar of the section can be reached');

    await tester.tapAt(rect.topLeft + onBar!);
    await tester.pumpAndSettle();

    final ColumnSectionPainter after =
        (tester.widget<CustomPaint>(first)).painter! as ColumnSectionPainter;
    expect(after.selectedBar, isNotNull,
        reason: 'the drawing does not know a bar was picked, so it rings none');
    expect(find.textContaining('${after.selectedBar! + 1}'),
        findsWidgets,
        reason: 'the page does not name the bar it picked');

    // The section and the line naming the bar, both in the picture: a shot of
    // the top of the page would show neither.
    await tester.drag(find.byType(ListView).first, const Offset(0, -260));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(ColumnsScreen),
      matchesGoldenFile('goldens/column_bar_pick_360.png'),
    );
    clearLanguageOverride();
  });
}

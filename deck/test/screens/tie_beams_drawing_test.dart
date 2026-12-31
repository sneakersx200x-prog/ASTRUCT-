import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/painters/tie_beam_sketch_painter.dart';
import 'package:astruct/screens/foundation/tie_beams_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The tie page opens on its member, and it names the clause that governs it.
///
/// Two things this test exists for. A page that opens on a list of empty fields
/// is a page that reads as broken even when every field is right. And the page
/// used to say the code has no clause for a foundation tie beam - a denial
/// nobody had read off the paper, and one that hid 6-7-5-2 from the engineer
/// who was looking for it.
void main() {
  testWidgets('the page opens on a section, and names 6-7-5-2', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    useLanguageForSession('en');

    final AppState app = AppState(webFonts: false);
    app.openProject(referenceProject());
    await tester.pumpWidget(AppScope(
      state: app,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        home: const Scaffold(body: TieBeamsScreen()),
      ),
    ));
    await tester.pumpAndSettle();

    final Iterable<CustomPaint> paints =
        tester.widgetList<CustomPaint>(find.byType(CustomPaint));
    final int sketches = paints
        .where((CustomPaint c) => c.painter is TieBeamSketchPainter)
        .length;
    // ignore: avoid_print
    print('TIE sketch=$sketches');
    expect(sketches, greaterThan(0),
        reason: 'the tie page opens without a drawing of the member');

    // The section on the first screen is the fields' own b and h.
    final TieBeamSketchPainter sketch = paints
        .map((CustomPaint c) => c.painter)
        .whereType<TieBeamSketchPainter>()
        .first;
    expect(sketch.bMm, 250);
    expect(sketch.hMm, 500);

    // The clause card is below the fold, and a list builds only what it shows:
    // the page is scrolled the way a reader scrolls it.
    final Iterable<ScrollableState> scs =
        tester.stateList<ScrollableState>(find.byType(Scrollable));
    scs.first.position.jumpTo(scs.first.position.maxScrollExtent);
    await tester.pumpAndSettle();

    // The denial is gone, and the clause is named.
    expect(find.textContaining('no clause for foundation tie beams'), findsNothing,
        reason: 'the page still denies a clause the code has');
    expect(find.textContaining('6-7-5-2'), findsWidgets,
        reason: 'the page does not name the clause that governs a tie');
    clearLanguageOverride();
  });
}

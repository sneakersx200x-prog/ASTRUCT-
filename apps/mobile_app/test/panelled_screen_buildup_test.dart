import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/panelled_screen.dart';
import 'package:astruct/project_store.dart';


// The build-up, the slab, the method and the two checks are rows on the sheet,
// and a row is a claim the engineer reads. These pump the screen with and
// without the fields each section needs, so a section that stops appearing -
// or one that appears with no reason beside it - is caught here and not on his
// phone.
//
// The engine's own numbers are tested in panelled_beams_test.dart; what is
// tested here is what the sheet says about them.

Map<String, Object?> _fields() => {
  'wAverageKnm2': 13.87,
  'shortSpanM': 10.5,
  'longSpanM': 12.0,
  'b1SpacingM': 4.0,
  'b2SpacingM': 3.5,
  'beamWidthMm': 250.0,
  'beamDepthMm': 700.0,
  'slabThicknessMm': 100.0,
  'coverMm': 50.0,
  'fcu': 25.0,
  'fy': 360.0,
  'areaFactorM': 2.625,
  'perimeterWidthMm': 300.0,
  'perimeterDepthMm': 700.0,
  'b4AreaFactorM': 2.953,
  'b4ExtraKNm': 12.0,
  'b3SpanM': 5.25,
  'b4SpanM': 6.0,
};

/// The fields the build-up needs, on top of the grid's own.
Map<String, Object?> _builtUp({
  double covering = 1.5,
  double live = 4.0,
  double length = 45.0,
}) => {
  ..._fields(),
  'coveringKnm2': covering,
  'liveKnm2': live,
  'totalBeamLengthM': length,
};

Future<void> _pump(WidgetTester tester, Map<String, Object?> fields) async {
  AppState.instance.project = Project(
    name: 'Grid',
    modules: {'panelled': fields},
  );
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  // A key per pump: two identical const trees are the same widget, so the
  // second pump reuses the element and the screen keeps the first project's
  // numbers - the page said "the live load 4.0 is at or under the 5.0" while
  // the project held 5.1.
  await tester.pumpWidget(
    MaterialApp(key: UniqueKey(), home: const PanelledScreen()),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 60));
}

void main() {
  testWidgets('the build-up is drawn and names its combination equation', (
    tester,
  ) async {
    await _pump(tester, _builtUp());
    expect(find.textContaining('THE PANEL LOAD'), findsWidgets);
    // The live load is equal to the dead here, so Eq (3-1) is the one that
    // applied and the row has to say so.
    expect(find.textContaining('Eq (3-1)'), findsWidgets);
    // 12.0 slab + 236.25 kN of grid over 126 m2 = 13.88 kN/m2.
    expect(find.textContaining('13.88'), findsWidgets);
    expect(find.textContaining('Eq (3-2)'), findsNothing);
  });

  testWidgets('without the build-up the section is absent, not zero', (
    tester,
  ) async {
    await _pump(tester, _fields());
    expect(find.textContaining('THE PANEL LOAD'), findsNothing);
    expect(find.textContaining('THE SLAB'), findsNothing);
    expect(find.textContaining('Eq (3-1)'), findsNothing);
  });

  testWidgets('a live load under 75 % of the dead brings Eq (3-2)', (
    tester,
  ) async {
    // dead = 0.10 x 25 + 1.5 = 4.0, and 3.0 is exactly 75 % of it.
    await _pump(tester, _builtUp(live: 3.0));
    expect(find.textContaining('Eq (3-2)'), findsWidgets);
    expect(find.textContaining('Eq (3-1)'), findsNothing);
  });

  testWidgets('the method follows the live load and says which number', (
    tester,
  ) async {
    await _pump(tester, _builtUp(live: 4.0));
    expect(find.textContaining('at or under the 5.0'), findsWidgets);

    await _pump(tester, _builtUp(live: 5.1));
    expect(find.textContaining('above the 5.0'), findsWidgets);
  });

  testWidgets('a choice of his own changes the method and is named as his', (
    tester,
  ) async {
    await _pump(tester, {..._builtUp(live: 4.0), 'sharesMethod': 'grashoff'});
    // The rule would pick the table at 4.0; he picked Grashoff, and the row
    // says the method is his and what the lecture would have said.
    expect(find.textContaining('your choice'), findsWidgets);
    expect(find.textContaining("the user's choice"), findsWidgets);
  });

  testWidgets('the span ratio carries its number and its limit', (
    tester,
  ) async {
    // Grashoff, because the table refuses a ratio it does not print and the
    // row would then say "not set" instead of the number this test is about.
    await _pump(tester, {
      ..._fields(),
      'longSpanM': 20.0,
      'sharesMethod': 'grashoff',
    });
    expect(find.textContaining('is outside the 1.0 to 1.5'), findsWidgets);
    expect(find.textContaining('6-2-4 p.6-16'), findsWidgets);
  });

  testWidgets('the area is computed and compared with the lecture 400', (
    tester,
  ) async {
    await _pump(tester, {..._fields(), 'shortSpanM': 25.0, 'longSpanM': 20.0});
    expect(find.textContaining('is over the 400'), findsWidgets);
    expect(find.textContaining('lecture slide 1'), findsWidgets);
  });

  testWidgets('a beam over three bays prints its governing moment', (
    tester,
  ) async {
    await _pump(tester, {..._fields(), 'bays': 3.0});
    expect(find.textContaining('OVER SEVERAL BAYS'), findsWidgets);
    expect(find.textContaining('Governing moment'), findsWidgets);
    // The reduction line has to say what to do about RF, not only that it was
    // not applied.
    expect(find.textContaining('apply it to this result'), findsWidgets);
  });

  testWidgets('one bay draws no continuous row at all', (tester) async {
    await _pump(tester, {..._fields(), 'bays': 1.0});
    expect(find.textContaining('OVER SEVERAL BAYS'), findsNothing);
  });

  testWidgets('a slab under the code floor draws no slab section', (
    tester,
  ) async {
    await _pump(tester, {..._builtUp(), 'slabThicknessMm': 90.0});
    expect(find.textContaining('THE SLAB'), findsNothing);
  });
}

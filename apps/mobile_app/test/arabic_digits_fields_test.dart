// Every field that takes a number reads it the way his keyboard types it.
//
// His phone is Arabic, so the keyboard offers ٠١٢٣٤٥٦٧٨٩ and the decimal
// separator ٫. `double.tryParse` returns null for all of those, and a field
// that falls back on null writes a zero (or leaves the old number standing)
// while the screen still shows what he typed. He reads that as "the app does
// not save" or, worse, designs on a number he never entered.
//
// The test is a real screen, a real field and a real keystroke: the field is
// found on the screen, «٢٥٠» is typed into it, and the assertion is on what the
// project holds afterwards - not on what a parsing function returns in
// isolation. Each case names the screen it covers.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/design/sheet_scaffold.dart';
import 'package:astruct/layout_screen.dart';
import 'package:astruct/panelled_screen.dart';
import 'package:astruct/plan_screen.dart';
import 'package:astruct/project_store.dart';

import 'app_frame.dart';

/// A field on the screen showing exactly this text.
Finder fieldShowing(String text) => find.byWidgetPredicate(
  (w) => w is TextField && w.controller?.text == text,
  description: 'a field showing "$text"',
);

/// The field inside the sheet row whose label reads [label].
Finder sheetFieldLabelled(String label) => find.descendant(
  of: find.ancestor(
    of: find.text(label),
    matching: find.byType(SheetField),
  ),
  matching: find.byType(TextField),
);

/// The field whose own decoration carries this label (the panelled sheet).
Finder formFieldLabelled(String label) => find.byWidgetPredicate(
  (w) => w is TextField && w.decoration?.labelText == label,
  description: 'a field labelled "$label"',
);

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('astruct-arabic-fields');
    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore(root: tmp);
    AppState.instance.project = null;
  });

  tearDown(() async {
    AppState.instance.store.dispose();
    if (await tmp.exists()) await tmp.delete(recursive: true);
    AppState.instance.store = ProjectStore();
    AppState.instance.project = null;
  });

  void phone(WidgetTester tester, {double height = 3400}) {
    tester.view.physicalSize = Size(1080, height);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('the site layout screen stores ٧ floors and ٢٥٠ mm as numbers', (
    tester,
  ) async {
    AppState.instance.project = Project(
      name: 'Site',
      modules: {
        'layout': {'floors': 5, 'thickness': 140.0, 'fy': 400.0, 'live': 2.0},
        'slab': {'fcu': 30.0},
      },
    );
    AppState.instance.setLanguage('en');
    phone(tester);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const MaterialApp(home: LayoutScreen()));
    await tester.pump();

    // The inputs sit under the drawing, so the list has to reach each row.
    final scrollable = find.byType(Scrollable).first;

    await tester.scrollUntilVisible(
      find.text('Floors'),
      300,
      scrollable: scrollable,
      maxScrolls: 80,
    );
    await tester.pump();
    await tester.enterText(sheetFieldLabelled('Floors'), '٧');
    await tester.pump();
    expect(
      AppState.instance.project!.number('layout', 'floors', 0),
      7,
      reason: 'floors typed as ٧ must be seven floors',
    );

    await tester.scrollUntilVisible(
      find.text('Slab thickness'),
      300,
      scrollable: scrollable,
      maxScrolls: 80,
    );
    await tester.pump();
    await tester.enterText(sheetFieldLabelled('Slab thickness'), '٢٥٠');
    await tester.pump();
    expect(
      AppState.instance.project!.number('layout', 'thickness', 0),
      250,
      reason:
          'slab thickness typed as ٢٥٠ must be 250 mm; the project holds '
          '${AppState.instance.project!.number('layout', 'thickness', 0)}',
    );

    // The screen writes the project on a short timer; a test that ends with it
    // pending fails on the timer rather than on anything it asserted.
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('the panelled sheet reads ٢٥٠ mm and ٦٫٥ m as numbers', (
    tester,
  ) async {
    AppState.instance.project = Project(
      name: 'Grid',
      modules: {
        'panelled': {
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
        },
      },
    );
    AppState.instance.setLanguage('en');
    phone(tester, height: 5000);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(appFrame(const PanelledScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    // The fields are on the sheet's INPUTS tab; the screen opens on the result.
    await tester.tap(find.text('INPUTS'));
    await tester.pumpAndSettle();

    final slab = formFieldLabelled('Slab mm');
    await tester.ensureVisible(slab);
    await tester.pump();
    await tester.enterText(slab, '٢٥٠');
    await tester.pump();
    expect(
      AppState.instance.project!.number('panelled', 'slabThicknessMm', 0),
      250,
      reason: 'a slab typed as ٢٥٠ mm is 250 mm',
    );

    final shortSpan = formFieldLabelled('Short span m');
    await tester.ensureVisible(shortSpan);
    await tester.pump();
    await tester.enterText(shortSpan, '٦٫٥');
    await tester.pump();
    expect(
      AppState.instance.project!.number('panelled', 'shortSpanM', 0),
      6.5,
      reason: 'the Arabic decimal separator is a decimal point',
    );

    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('the plan screen reads ٧ floors as seven, not one', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await AppState.instance.ensureLoaded();
      await AppState.instance.createProject(
        name: 'مشروع الأرقام',
        xSpans: const [4.00, 6.50, 5.25],
        ySpans: const [7.00, 5.50],
        floors: 6,
        storeyHeightM: 3.20,
      );
      await AppState.instance.flush();
    });
    AppState.instance.setLanguage('en');
    phone(tester);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const MaterialApp(home: PlanScreen()));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('THE GRID'),
      300,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 80,
    );
    await tester.pump();

    await tester.enterText(fieldShowing('6'), '٧');
    await tester.pump();
    expect(
      AppState.instance.model.floors,
      7,
      reason:
          'floors typed as ٧ must be seven storeys, not the one-floor fallback',
    );

    await tester.pump(const Duration(milliseconds: 600));
  });
}

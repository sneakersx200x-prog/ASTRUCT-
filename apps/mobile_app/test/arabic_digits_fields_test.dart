// Every field that takes a number reads it the way his keyboard types it.
//
// His phone is Arabic, so the keyboard offers ٠١٢٣٤٥٦٧٨٩ and the decimal
// separator ٫. `double.tryParse` returns null for all of those, and a field
// that falls back on null writes a zero (or leaves the old number standing)
// while the screen still shows what he typed. He reads that as "the app does
// not save" or, worse, designs on a number he never entered.
//
// Every case below is a real screen, a real field and a real keystroke: the
// field is found on the screen, ٢٥٠ (or ٧ in a counting field) is typed into
// it, and the assertion is on what the project holds afterwards - not on what a
// parsing function returns in isolation. The names of the fields covered here
// are listed in test/number_boundaries_test.dart, which fails if a name in that
// list is not typed into somewhere in this file.
//
// What is not here: the screens whose fields live behind a state this file
// cannot set up cheaply (geotech samples, the charts field, the beam torsion
// box, the influence frame, the materials page). Those sites are still held by
// number_boundaries_test.dart, which fails if any of them goes back to a raw
// parse; the behavioural case for each is worth adding as its screen's own test
// grows a setup helper.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/column_screen.dart';
import 'package:astruct/design/sheet_scaffold.dart';
import 'package:astruct/influence/truss_custom.dart';
import 'package:astruct/l10n.dart';
import 'package:astruct/layout_screen.dart';
import 'package:astruct/panelled_screen.dart';
import 'package:astruct/plan_screen.dart';
import 'package:astruct/project_store.dart';
import 'package:astruct/ribbed_screen.dart';

import 'app_frame.dart';

/// A field on the screen showing exactly this text.
Finder fieldShowing(String text) => find.byWidgetPredicate(
  (w) => w is TextField && w.controller?.text == text,
  description: 'a field showing "$text"',
);

/// The field inside the sheet row whose label reads [label].
Finder sheetFieldLabelled(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(SheetField)),
  matching: find.byType(TextField),
);

/// Every field whose own decoration carries this label.
Finder allLabelled(String label) => find.byWidgetPredicate(
  (w) => w is TextField && w.decoration?.labelText == label,
  description: 'a field labelled "$label"',
);

/// The field whose own decoration carries this label. [nth] picks between the
/// labels a screen uses twice ("Width mm" is the beam's and the perimeter
/// beam's).
Finder formFieldLabelled(String label, {int nth = 0}) =>
    allLabelled(label).at(nth);

/// Brings a field into view whether the screen scrolls or fits the viewport.
Future<void> reveal(WidgetTester tester, Finder field) async {
  final scrollers = find.byType(Scrollable);
  if (field.evaluate().isNotEmpty || scrollers.evaluate().isEmpty) {
    await tester.ensureVisible(field);
    await tester.pump();
    return;
  }
  await tester.scrollUntilVisible(
    field,
    300,
    scrollable: scrollers.first,
    maxScrolls: 80,
  );
  await tester.pump();
}

/// ٢٥٠, the number he types into a millimetre field.
const String twoFifty = '٢٥٠';

/// The five numbers the screen needs before it will suggest a grid.
///
/// `problems()` in layout_engine.dart lists them: floors, live load, slab
/// thickness, steel grade and the concrete grade (the last one defaults to 30).
/// A test that types the plot and then asks for the grid without these is
/// asking a question the screen answers by naming what is missing - which is
/// the right answer, not a fault.
Future<void> fillRequirements(WidgetTester tester) async {
  final scrollable = find.byType(Scrollable).first;
  const values = <String, String>{
    'Floors': '٧',
    'Live load': '٣',
    'Slab thickness': '١٤٠',
    'Steel grade  fy': '٤٠٠',
  };
  for (final e in values.entries) {
    await tester.scrollUntilVisible(
      find.text(e.key),
      300,
      scrollable: scrollable,
      maxScrolls: 80,
    );
    await tester.pump();
    await tester.enterText(sheetFieldLabelled(e.key), e.value);
    await tester.pump();
  }
  // Back to the top: the plot fields are the first rows.
  await tester.drag(scrollable, const Offset(0, 4000));
  await tester.pump();
}

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('astruct-arabic-fields');
    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore(root: tmp);
    AppState.instance.project = null;
    AppState.instance.setLanguage('en');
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

  group('the site layout screen', () {
    Future<void> open(WidgetTester tester) async {
      AppState.instance.project = Project(
        name: 'Site',
        modules: {
          'layout': {'floors': 5, 'thickness': 140.0, 'fy': 400.0, 'live': 2.0},
          'slab': {'fcu': 30.0},
        },
      );
      phone(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(const MaterialApp(home: LayoutScreen()));
      await tester.pump();
    }

    // label, the project key the screen writes, what is typed, what is stored.
    const fields = <(String, String, String, double)>[
      ('Floors', 'floors', '٧', 7),
      ('Live load', 'live', twoFifty, 250),
      ('Slab thickness', 'thickness', twoFifty, 250),
      ('Steel grade  fy', 'fy', twoFifty, 250),
      ('Smallest bay, if you want one', 'minBay', twoFifty, 250),
      ('Ground slope', 'slope', twoFifty, 250),
      ('The ground falls towards', 'slopeDir', twoFifty, 250),
      ('Opening from x', 'opX', twoFifty, 250),
      ('Opening from y', 'opY', twoFifty, 250),
      ('Opening width', 'opW', twoFifty, 250),
      ('Opening depth', 'opD', twoFifty, 250),
    ];

    testWidgets('every input row stores what he typed as a number', (
      tester,
    ) async {
      await open(tester);
      final scrollable = find.byType(Scrollable).first;
      for (final (label, key, typed, expected) in fields) {
        await tester.scrollUntilVisible(
          find.text(label),
          300,
          scrollable: scrollable,
          maxScrolls: 80,
        );
        await tester.pump();
        await tester.enterText(sheetFieldLabelled(label), typed);
        await tester.pump();
        // Two of these rows are not the layout's own numbers any more. The one
        // live load is written to the loads screen's key and the slab thickness
        // to model/slabThicknessM, because a copy under `layout/` is a number
        // he types that nothing else can see. Reading `layout/live` here was
        // reading the stale copy, not a field that failed to parse.
        final stored = switch (key) {
          'live' => AppState.instance.loadsInputs.live,
          'thickness' => AppState.instance.slabThicknessMm,
          _ => AppState.instance.project!.number('layout', key, 0),
        };
        expect(
          stored,
          expected,
          reason: '$label typed as $typed must store $expected',
        );
      }
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('the plot keeps a width and a depth typed in Arabic', (
      tester,
    ) async {
      await open(tester);
      await fillRequirements(tester);
      final scrollable = find.byType(Scrollable).first;

      await tester.scrollUntilVisible(
        find.text('Width'),
        300,
        scrollable: scrollable,
        maxScrolls: 80,
      );
      await tester.pump();

      // A plot with no width is a plot the screen refuses to grid. The refusal
      // is the control: the same field, before and after the Arabic number.
      await tester.enterText(sheetFieldLabelled('Width'), '');
      await tester.pump();
      expect(
        find.text('No grid is suggested until these are in:'),
        findsOneWidget,
        reason: 'a plot with no width has no grid',
      );

      await tester.enterText(sheetFieldLabelled('Width'), '٢٠');
      await tester.pump();
      await tester.enterText(sheetFieldLabelled('Depth'), '٢٥');
      await tester.pump();
      // The screen grew a row with the one-home work, so the grid section can
      // sit below the fold; the list builds what it shows, so the finder has
      // to bring it in before asking whether it is there.
      await tester.scrollUntilVisible(
        find.text(tr('THE GRID')),
        300,
        scrollable: scrollable,
        maxScrolls: 80,
      );
      await tester.pump();
      expect(
        find.text(tr('THE GRID')),
        findsOneWidget,
        reason: '٢٠ m by ٢٥ m is a plot, and a plot is gridded',
      );
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('a plot typed as corners in Arabic is read as corners', (
      tester,
    ) async {
      await open(tester);
      await fillRequirements(tester);
      final scrollable = find.byType(Scrollable).first;

      await tester.scrollUntilVisible(
        find.text('Corners'),
        300,
        scrollable: scrollable,
        maxScrolls: 80,
      );
      await tester.pump();
      await tester.tap(find.text('Corners'));
      await tester.pump();

      final corners = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.labelText ?? '').startsWith('Corners, x,y'),
        description: 'the corners box',
      );
      await tester.scrollUntilVisible(
        corners,
        300,
        scrollable: scrollable,
        maxScrolls: 80,
      );
      await tester.pump();

      // The box opens on a default plot, so it is emptied first: an empty box
      // is the control the Arabic number is measured against.
      await tester.enterText(corners, '');
      await tester.pump();
      expect(
        find.text('No grid is suggested until these are in:'),
        findsOneWidget,
        reason: 'no corners typed is no plot',
      );

      await tester.enterText(corners, '٠,٠; ٢٠,٠; ٢٠,٢٥; ٠,٢٥');
      await tester.pump();
      expect(
        find.text(tr('THE GRID')),
        findsOneWidget,
        reason: 'four corners typed in Arabic digits are four corners',
      );
      await tester.pump(const Duration(milliseconds: 600));
    });
  });

  group('the panelled sheet', () {
    // label, index among fields sharing that label, the project key.
    const fields = <(String, int, String)>[
      ('W_av kN/m²', 0, 'wAverageKnm2'),
      ('Covering kN/m²', 0, 'coveringKnm2'),
      ('Live load kN/m²', 0, 'liveKnm2'),
      ('Grid length m', 0, 'totalBeamLengthM'),
      ('Short span m', 0, 'shortSpanM'),
      ('Long span m', 0, 'longSpanM'),
      ('B1 spacing m', 0, 'b1SpacingM'),
      ('B2 spacing m', 0, 'b2SpacingM'),
      ('Width mm', 0, 'beamWidthMm'),
      ('Depth mm', 0, 'beamDepthMm'),
      ('Slab mm', 0, 'slabThicknessMm'),
      ('Cover mm', 0, 'coverMm'),
      ('fcu', 0, 'fcu'),
      ('fy', 0, 'fy'),
      ('Area factor m', 0, 'areaFactorM'),
      ('B4 area factor m', 0, 'b4AreaFactorM'),
      ('B4 extra kN/m', 0, 'b4ExtraKNm'),
      ('Width mm', 1, 'perimeterWidthMm'),
      ('Depth mm', 1, 'perimeterDepthMm'),
      ('B3 span m', 0, 'b3SpanM'),
      ('B4 span m', 0, 'b4SpanM'),
    ];

    testWidgets('every input on the sheet stores ٢٥٠ as 250', (tester) async {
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
      phone(tester, height: 5000);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(appFrame(const PanelledScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      // The fields are on the sheet's INPUTS tab; the screen opens on the result.
      await tester.tap(find.text('INPUTS'));
      await tester.pumpAndSettle();

      for (final (label, nth, key) in fields) {
        final field = formFieldLabelled(label, nth: nth);
        await tester.ensureVisible(field);
        await tester.pump();
        await tester.enterText(field, twoFifty);
        await tester.pump();
        expect(
          AppState.instance.project!.number('panelled', key, 0),
          250,
          reason: '$label typed as ٢٥٠ must store 250 in $key',
        );
      }
      await tester.pump(const Duration(milliseconds: 600));
    });
  });

  group('the ribbed sheet', () {
    testWidgets('its inputs store ٢٥٠ as 250', (tester) async {
      AppState.instance.project = Project(
        name: 'ribbed',
        modules: {
          'app': {'language': 'en'},
          'slab': {'fcu': 30.0, 'fy': 400.0},
          'loads': {
            'gConc': 25.0,
            'finishes': 1.995,
            'plaster': 0.4,
            'partitions': 1.0,
            'extra': 0.0,
            'roofFinishes': 2.0,
            'live': 2.0,
            'roofLive': 2.0,
          },
          'cover': {
            'slab': 20.0,
            'beam': 25.0,
            'column': 25.0,
            'footing': 50.0,
            'fireHours': 2.0,
            'slabThickness': 160.0,
            'exposure': 'carbonation',
            'aggregate': 'carbonate',
          },
          'ribbed': {
            'shortSpanM': 5.0,
            'longSpanM': 7.0,
            'liveKnm2': 3.0,
            'ribSpacingMm': 500.0,
            'ribWidthMm': 120.0,
            'toppingMm': 70.0,
            'depthMm': 300.0,
            'ccShortSpanM': 5.4,
            'ccLongSpanM': 7.4,
            'bearingMm': 250.0,
            'colAMm': 400.0,
            'colBMm': 400.0,
            'flange': 'complete',
            'support': 'continuous',
          },
        },
      );
      phone(tester, height: 5000);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(appFrame(const RibbedScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      // The fields are on the sheet's INPUTS tab; the screen opens on the design.
      await tester.tap(find.text('INPUTS'));
      await tester.pumpAndSettle();

      for (final (label, key) in const <(String, String)>[
        ('Clear short m', 'shortSpanM'),
        ('Bearing mm', 'bearingMm'),
        ('Topping mm', 'toppingMm'),
      ]) {
        await reveal(tester, allLabelled(label));
        await tester.enterText(formFieldLabelled(label), twoFifty);
        await tester.pump();
        expect(
          AppState.instance.project!.number('ribbed', key, 0),
          250,
          reason: '$label typed as ٢٥٠ must store 250 in $key',
        );
      }

      // A clear span is a fraction as often as not: ٦٫٥ m.
      final span = formFieldLabelled('Clear short m');
      await reveal(tester, allLabelled('Clear short m'));
      await tester.enterText(span, '٦٫٥');
      await tester.pump();
      expect(
        AppState.instance.project!.number('ribbed', 'shortSpanM', 0),
        6.5,
        reason: '٦٫٥ m is six and a half',
      );
      await tester.pump(const Duration(milliseconds: 600));
    });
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
    phone(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const MaterialApp(home: PlanScreen()));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text(tr('THE GRID')),
      300,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 80,
    );
    await tester.pump();

    // Field: Floors, the storey count of the building.
    await tester.enterText(fieldShowing('6'), '٧');
    await tester.pump();
    expect(
      AppState.instance.model.floors,
      7,
      reason:
          'floors typed as ٧ must be seven storeys, not the one-floor fallback',
    );

    // The storey height on the same screen takes a fraction.
    await tester.enterText(fieldShowing('3.2'), '٦٫٥');
    await tester.pump();
    expect(
      AppState.instance.model.storeyHeightM,
      6.5,
      reason: '٦٫٥ m is six and a half, and this box takes a fraction',
    );
    await tester.pump(const Duration(milliseconds: 600));
  });

  group('the columns screen', () {
    testWidgets('the critical-region floor is stored as typed', (tester) async {
      final project = Project(name: 'columns');
      project.setValue('slab', 'fcu', 30);
      project.setValue('slab', 'fy', 400);
      for (final e in <String, double>{
        'gConc': 25,
        'finishes': 1.995,
        'plaster': 0.4,
        'partitions': 1,
        'extra': 0,
        'roofFinishes': 2,
        'live': 2,
        'roofLive': 2,
      }.entries) {
        project.setValue('loads', e.key, e.value);
      }
      AppState.instance.project = project;

      phone(tester, height: 7200);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(const MaterialApp(home: ColumnScreen()));
      await tester.pumpAndSettle();

      // The detail card is on its own tab, and the field is a row in it.
      // A group code in the list is the row that opens its detail.
      final row = find.byWidgetPredicate(
        (w) => w is Text && RegExp(r'^C\d').hasMatch(w.data ?? ''),
        description: 'a column group row',
      );
      await tester.tap(row.first);
      await tester.pumpAndSettle();

      final label = find.textContaining('Critical region floor');
      await tester.scrollUntilVisible(
        label,
        300,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 120,
      );
      await tester.pump();

      final field = find.descendant(
        of: find.ancestor(of: label, matching: find.byType(SheetField)),
        matching: find.byType(TextField),
      );
      await tester.enterText(field, twoFifty);
      await tester.pump();
      expect(
        AppState.instance.project!.number('columns', 'confineMin', 0),
        250,
        reason: 'the critical region floor typed as ٢٥٠ must store 250 mm',
      );
      await tester.pump(const Duration(milliseconds: 600));
    });
  });

  group('the custom truss text', () {
    test('joints and members typed in Arabic digits are read', () {
      final t = parseTrussInput(
        jointsText: '٠,٠; ٤٫٥,٠; ٠,٣',
        membersText: '٠,١; ١,٢; ٢,٠',
      );
      expect(t.error, isNull, reason: 'the text is three joints and three members');
      expect(t.joints.length, 3);
      expect(t.joints[1].x, 4.5);
      expect(t.joints[2].y, 3);
      expect(t.members.length, 3);
    });

    test('the extended Persian digits are read too', () {
      final t = parseTrussInput(
        jointsText: '۰,۰; ۶٫۵,۰; ۰,۴',
        membersText: '۰,۱; ۱,۲; ۲,۰',
      );
      expect(t.error, isNull, reason: '۰-۹ is the other digit set a keyboard offers');
      expect(t.joints[1].x, 6.5);
    });
  });
}

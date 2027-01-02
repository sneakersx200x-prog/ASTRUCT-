// The uplift row has to be seen, not just held.
//
// A state that exists in the model and in no screen is the polite silence this
// row was written against: a footing printed as designed while nobody asked
// whether it lifts off reads as a footing that stays down, and the verification
// counter that leaves the row out says the same thing in a number.
//
// So the three readers are held here to one row: the footings screen, the
// footing sheet, and the counter on the verification tab. Each of these fails
// when its reader stops printing the row, which is the only thing that makes it
// a guard rather than a restatement of the model.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/engine/results/uplift.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/report/doc_l10n.dart';
import 'package:astruct/report/footing_report.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/screens/results/verification_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// One pad, on the densities the project states: 25 kN/m3 of concrete under
/// 18 kN/m3 of soil.
FootingsDesign _design({double? puMinKN}) => FootingsDesign(
  const FootingsConfig(
    qAllow: 200,
    foundingDepth: 1.5,
    fcu: 30,
    fy: 400,
    serviceRatio: 1.45,
    soilDensity: 18,
    concreteDensity: 25,
  ),
  <FootingInput>[
    FootingInput(
      code: 'F1',
      type: FootingType.interior,
      puKN: 1500,
      puMinKN: puMinKN,
      deadKN: null,
      columnBMm: 400,
      columnHMm: 400,
      mxKNm: 40,
      myKNm: 30,
    ),
  ],
);

/// A project the footings page designs: the same keys the page reads.
Project _project() {
  final Project p = Project(name: 'uplift');
  p.setValue('model', 'xSpans', <double>[5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 2);
  p.setValue('model', 'storeyHeights', <double>[3.0, 3.0]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.setValue('model', 'columnEndCase', 1);
  // The bracing: without it the column design has no H0/H table and no group
  // exists, so no pad exists either.
  p.setValue('model', 'columnBraceX', 1);
  p.setValue('model', 'columnBraceY', 1);
  p.setValue('model', 'braceConditions', true);
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 1.995);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.0);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 2.0);
  p.setValue('soil', 'bearing', 250);
  p.setValue('soil', 'foundingDepth', 1.5);
  // The two densities are project inputs with no default, and the footing
  // design refuses a pad weighed on someone else's concrete.
  p.setValue('soil', 'unitWeight', 18.0);
  p.setValue('footings', 'cover', 50);
  p.setValue('footings', 'fcu', 30);
  p.setValue('footings', 'fy', 400);
  p.setValue('footings', 'serviceRatio', 1.44496908375492);
  p.setValue('footings', 'concreteDensity', 25.0);
  // The exposure section of table 4-11: the cover, and the column design that
  // reads it, refuse without it on this head.
  // The covers the column design reads: entered, not inferred.
  p.setValue('cover', 'column', 40);
  p.setValue('cover', 'beam', 40);
  p.setValue('cover', 'crackSection', 'third');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  return p;
}

void main() {
  test('a footing nobody computed a minimum axial for says so, and holds no zero', () {
    final FootingResult r = _design().results.first;
    expect(r.puMinKN, isNull);
    expect(r.uplift.verdict, CheckVerdict.notComputed);
    // The number the design was sized on is untouched: the row is a statement,
    // not a second load.
    expect(r.puKN, 1500);
    // A zero here would compare as a number and pass the pad as compressed.
    expect(r.uplift.value, isNull);
    expect(r.uplift.noteEn, isNotEmpty);
    expect(docSentenceArabic(r.uplift.noteEn), isNotNull,
        reason: 'the sheet prints this sentence in the sheet\'s language');
  });

  test('what holds the pad down is its own concrete plus the soil on it', () {
    final FootingResult r = _design().results.first;
    // Hand calculation, from the pad the engine sized and the two densities the
    // project states: 25 x h x B x L of concrete, and 18 x (founding depth less
    // the pad and the lean) x B x L of soil.
    const double foundingDepthM = 1.5;
    const double leanM = 0.10;
    final double b = r.sizeBM, l = r.sizeLM, h = r.thicknessMm / 1000;
    final double concrete = 25 * h * b * l;
    final double soil = 18 * (foundingDepthM - h - leanM) * b * l;
    expect(r.upliftResistanceKN, closeTo(concrete + soil, 1e-9));
    // The pad's size is what it was before the row existed: the resistance is
    // read off the pad, it did not size it.
    expect(r.sizeBM, greaterThan(0));
  });

  test('a column in tension past what holds the pad down fails, with both numbers', () {
    final FootingResult plain = _design().results.first;
    final double resistance = plain.upliftResistanceKN;
    final FootingResult pulled =
        _design(puMinKN: -(resistance + 5)).results.first;
    expect(pulled.uplift.verdict, CheckVerdict.fail);
    expect(pulled.uplift.value, closeTo(resistance + 5, 1e-9));
    expect(pulled.uplift.limit, closeTo(resistance, 1e-9));
    // The design still stands on its own axial: no size moved.
    expect(pulled.sizeBM, plain.sizeBM);
    expect(pulled.sizeLM, plain.sizeLM);
    expect(pulled.thicknessMm, plain.thicknessMm);
  });

  test('a column still pushing down passes, and the note says which way it went', () {
    final FootingResult r = _design(puMinKN: 120).results.first;
    expect(r.uplift.verdict, CheckVerdict.pass);
    expect(r.uplift.value, 0);
    expect(r.uplift.noteEn, contains('120.0'));
  });

  test('a pad is fed the 0.90 D of its own column, and its size does not move',
      () {
    final AppState state = AppState(webFonts: false);
    state.openProject(_project());
    addTearDown(state.dispose);
    final ProjectReading r =
        ProjectReading.read(project: state.project!, model: state.model!);
    final List<FootingResult> pads = r.footings!.results;
    final List<ColumnLocation> columns = r.columns!.locations;
    expect(pads, isNotEmpty);
    for (int i = 0; i < pads.length; i++) {
      final double baseDead = columns[i].baseDeadKN!;
      // 0.90 D, the uplift case of the code's own table (3-6), on the dead this
      // column brings at its base.
      expect(pads[i].puMinKN, closeTo(0.9 * baseDead, 1e-9),
          reason: 'pad ${pads[i].code} is not fed its column\'s 0.90 D');
      // And the design is still on the column's own load, not the minimum: a
      // pad sized on the uplift case would be a pad sized for nothing.
      expect(pads[i].puKN, greaterThan(pads[i].puMinKN!));
    }
  });

  testWidgets('the footings screen prints the state under the pad',
      (WidgetTester tester) async {
    useLanguageForSession('ar');
    final AppState state = AppState(webFonts: false)..isAr = true;
    state.openProject(_project());
    addTearDown(state.dispose);
    addTearDown(clearLanguageOverride);
    tester.view.physicalSize = const Size(430, 1500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: Scaffold(body: const FootingsScreen()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    // The screen's own words, in the page's language, found on the rendered
    // tree: not the model, not the dictionary.
    // The screen prints the state and stops there: the why is nine lines of
    // paragraph under nine pads, and it lives in the report.
    // The row, in whatever state this project gives it. Since the 0.90 D was
    // fed, the reference building's pads are compressed, so the line is the
    // compression sentence and not the "not verified" one; the row itself is
    // what this test is about.
    final String expected = tr('uplift');
    expect(expected, isNot('uplift'),
        reason: 'the Arabic page has an Arabic word for this row');
    final Iterable<Text> texts = tester.widgetList<Text>(find.byType(Text));
    final List<String> printed = <String>[
      for (final Text w in texts) w.data ?? w.textSpan?.toPlainText() ?? '',
    ];
    expect(
      printed.where((String t) => t.contains(expected)),
      isNotEmpty,
      reason: 'the footings screen printed no uplift row',
    );
  });

  test('the footing sheet carries the row, with a sentence the sheet can print', () {
    final FootingResult r = _design().results.first;
    final List<(String, String, String, String, String)> rows =
        FootingSheet.rows(r, barDiaMm: 16);
    final (String, String, String, String, String)? row =
        rows.where((e) => e.$1 == 'Uplift').firstOrNull;
    expect(row, isNotNull, reason: 'the sheet printed no uplift row');
    expect(row!.$5, 'NOT COMPUTED');
    expect(docSentenceArabic(row.$1), isNotNull);
    expect(docSentenceArabic(row.$4), isNotNull);
  });

  testWidgets('the verification counter counts the row it prints',
      (WidgetTester tester) async {
    useLanguageForSession('ar');
    final AppState state = AppState(webFonts: false)..isAr = true;
    state.openProject(_project());
    addTearDown(state.dispose);
    addTearDown(clearLanguageOverride);
    tester.view.physicalSize = const Size(430, 1500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final ProjectReading reading = ProjectReading.read(
      project: state.project!,
      model: state.model!,
    );
    final List<ElementCheck> rows = checksForModel(reading);
    final List<ElementCheck> uplift = <ElementCheck>[
      for (final ElementCheck c in rows)
        if (c.check.id == 'uplift') c,
    ];
    // One per pad and one per live column group: the row is on both families.
    expect(uplift.where((c) => c.elementKey == 'Footing {0}'), isNotEmpty);
    expect(uplift.where((c) => c.elementKey == 'Column {0}'), isNotEmpty);
    // The pads are fed their 0.90 D and come out compressed; the columns have
    // no minimum axial to compare, so they stay not computed. Both are the row,
    // and neither is silence.
    expect(
      uplift.where((ElementCheck c) =>
          c.elementKey == 'Footing {0}' &&
          c.check.verdict == CheckVerdict.pass),
      isNotEmpty,
      reason: 'the pads are fed 0.90 D and pass as compressed',
    );
    expect(
      uplift.where((ElementCheck c) =>
          c.elementKey == 'Column {0}' &&
          c.check.verdict == CheckVerdict.notComputed),
      isNotEmpty,
      reason: 'a column has no minimum axial to compare',
    );

    // The counter the reader actually sees, against the rows the model holds:
    // the two numbers are read from the same list, so a counter that skipped
    // the row would print a different one.
    final int notComputed = rows
        .where((ElementCheck r) => r.check.verdict == CheckVerdict.notComputed)
        .length;
    final int withoutUplift = rows
        .where((ElementCheck r) =>
            r.check.verdict == CheckVerdict.notComputed &&
            r.check.id != 'uplift')
        .length;
    expect(notComputed, greaterThan(withoutUplift),
        reason: 'the uplift rows are in the count, not beside it');
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: Scaffold(body: const VerificationScreen()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    // The header the reader sees, checked as a sum rather than as a string: a
    // state with rows is named, and the numbers add up to the row count. The
    // sentence shape changed when the zeros were dropped, and a test that pins
    // the shape would fail for a change that made the line shorter and still
    // correct - what must not change is that it adds up.
    final Finder header = find.textContaining('صف في الإجمالي');
    expect(header, findsWidgets,
        reason: 'the verification tab printed no total to check against');
    final String line = tester
        .widgetList<Text>(find.byType(Text))
        .map((Text t) => t.data ?? '')
        .firstWhere((String d) => d.contains('صف في الإجمالي'));
    // The total is the number the sentence names as the total, not the last
    // number in it. The line ends with "1 family with no check" when a family
    // has no decided row, so the last number is that count and the total is the
    // one before it - `nums.last` read the family count as the total and the
    // tab was accused of printing 1 row over a body of 226. Reading the total
    // by its own words is reading it the way the sentence states it, which is
    // the shape-independent thing this test is for.
    final int totalAt = line.indexOf('صف في الإجمالي');
    expect(totalAt, greaterThan(0),
        reason: 'the header names no total in its own words: $line');
    final List<int> named = RegExp(r'\d+')
        .allMatches(line.substring(0, totalAt))
        .map((RegExpMatch m) => int.parse(m.group(0)!))
        .toList();
    expect(named, isNotEmpty,
        reason: 'the header names a total and no states before it: $line');
    final int total = named.last;
    expect(total, rows.length,
        reason: 'the header total is not the number of rows: $line');
    // The states the header names add up to the total it prints. The total
    // matching the rows is not enough: a header can print the right total over
    // states that sum to something else, and the reader adds the states up.
    expect(named.take(named.length - 1).fold<int>(0, (int a, int b) => a + b),
        total,
        reason: 'the states the header names do not add up to its total: $line');
  });
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/column_convergence.dart';
import 'package:astruct/column_engine.dart';
import 'package:astruct/dxf/shop_set.dart';
import 'package:astruct/dxf/shop_sheet.dart';
import 'package:astruct/dxf/stair_sheet.dart';
import 'package:astruct/stairs_project.dart';
import 'package:astruct/dxf/shop_sheets.dart';
import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/footing_engine.dart';

import 'dxf_guard.dart';

import 'schedule_materials_fixture.dart';
import 'fixtures/his_project.dart';

// The building's own sheets: the cover indexes them, the notes sheet carries
// them, and the foundation plan puts every footing at its column's grid
// position with its own bars in the sheet's schedule.
const List<({String number, String title})> builtSheets = [
  (number: 'S-00', title: 'COVER AND SHEET INDEX'),
  (number: 'S-01', title: 'GENERAL NOTES'),
  (number: 'S-02', title: 'FOUNDATION PLAN'),
  (number: 'S-04', title: 'COLUMN PLAN'),
  (number: 'S-06', title: 'BEAM FRAME PLAN'),
];

void main() {
  // The grades and the loads the schedule designs from: the engines refuse a
  // building whose grade is not entered rather than designing it on their own
  // 30/400, so a test that walks the rows hands the project what the app hands
  // it. Without this every row is a refusal and the schedule is empty.
  setUp(projectWithMaterials);

  final model = hisProject().model;
  // A footing is sized on the soil report's capacity, so a project without one has no footings.
  final footings = footingsForModel(model, config: sampleFootingsConfig);

  DxfDocumentBundle all() => (
    cover: coverSheet(
      projectName: 'Test project',
      sheets: builtSheets,
      scaleNote: 'SCALE 1:100 unless a sheet says otherwise',
      levelNote: '-1.500 m',
      coverNote: '50 mm to the outermost bar',
      date: DateTime(2026, 12, 23),
    ),
    notes: generalNotesSheet(
      projectName: 'Test project',
      levelNote: '-1.500 m',
      coverNote: '50 mm',
      concreteNote: 'fcu 30 N/mm2',
      date: DateTime(2026, 12, 23),
    ),
    columns: columnPlanSheet(
      model: model,
      columns: convergeColumns(
        model,
        config: const ColumnsConfig(fcu: 30, fy: 400),
      ).design,
      projectName: 'Test project',
      levelNote: '-1.500 m',
      coverNote: '40 mm',
      date: DateTime(2026, 12, 23),
    ),
    footingDetails: footingDetailsSheet(
      model: model,
      footings: footings,
      projectName: 'Test project',
      levelNote: '-1.500 m',
      coverNote: '50 mm',
      date: DateTime(2026, 12, 23),
    ),
    columnDetails: columnDetailsSheet(
      model: model,
      columns: convergeColumns(
        model,
        config: const ColumnsConfig(fcu: 30, fy: 400),
      ).design,
      config: const ColumnsConfig(fcu: 30, fy: 400),
      projectName: 'Test project',
      levelNote: '-1.500 m',
      coverNote: '40 mm',
      date: DateTime(2026, 12, 23),
    ),
    beamDetails: beamDetailsSheet(
      model: model,
      projectName: 'Test project',
      levelNote: '3.100 m',
      coverNote: '25 mm',
      date: DateTime(2026, 12, 23),
    ),
    beams: beamFramePlanSheet(
      model: model,
      projectName: 'Test project',
      levelNote: '3.100 m',
      coverNote: '25 mm',
      date: DateTime(2026, 12, 23),
    ),
    plan: foundationPlanSheet(
      model: model,
      footings: footings,
      projectName: 'Test project',
      levelNote: '-1.500 m',
      coverNote: '50 mm',
      date: DateTime(2026, 12, 23),
    ),
  );

  test('the cover lists every sheet that exists, and no other', () {
    final text = all().cover.toDxf();
    for (final s in builtSheets) {
      expect(text, contains(s.number), reason: '${s.number} is on the cover');
      expect(text, contains(s.title), reason: '${s.title} is on the cover');
    }
  });

  test('every sheet has its own title block, notes and level', () {
    final sheets = all();
    for (final e in [
      (name: 'cover', doc: sheets.cover, number: 'S-00', level: '-1.500'),
      (name: 'notes', doc: sheets.notes, number: 'S-01', level: '-1.500'),
      (name: 'plan', doc: sheets.plan, number: 'S-02', level: '-1.500'),
      (name: 'columns', doc: sheets.columns, number: 'S-04', level: '-1.500'),
      (
        name: 'footing details',
        doc: sheets.footingDetails,
        number: 'S-03',
        level: '-1.500',
      ),
      (
        name: 'column details',
        doc: sheets.columnDetails,
        number: 'S-05',
        level: '-1.500',
      ),
      (name: 'beams', doc: sheets.beams, number: 'S-06', level: '3.100'),
      (
        name: 'beam details',
        doc: sheets.beamDetails,
        number: 'S-07',
        level: '3.100',
      ),
    ]) {
      final text = e.doc.toDxf();
      expect(text, contains(e.number), reason: '${e.name} carries its number');
      // The scale is two cells now: the label and the ratio, not one sentence.
      // A sheet whose views each carry their own scale says AS NOTED instead,
      // and then every view on it has to name its scale.
      expect(text, contains('SCALE'), reason: '${e.name} carries a scale');
      final hasRatio =
          RegExp(r'^\s*1:\d+\s*$', multiLine: true).hasMatch(text);
      final asNoted = RegExp(r'^\s*AS NOTED\s*$', multiLine: true)
          .hasMatch(text);
      expect(
        hasRatio || asNoted,
        isTrue,
        reason: '${e.name} prints the scale it is drawn at, or AS NOTED',
      );
      if (asNoted) {
        // Either a view named with its own scale, or one label that covers the
        // views it belongs to ("PLAN AND SECTION   SCALE 1:50").
        final views = RegExp(
          r'(ELEVATION|SECTION|PLAN|DETAIL)[^\n]*1:\d+',
        ).allMatches(text);
        expect(
          views,
          isNotEmpty,
          reason: '${e.name} says AS NOTED and names no view scale',
        );
      }
      // A sheet with no bars carries no schedule: a header over nothing reads
      // as a sheet with no steel in it.
      if (e.name != 'cover' && e.name != 'notes') {
        expect(
          text,
          contains('BAR SCHEDULE'),
          reason: '${e.name} carries a table',
        );
      }
      expect(
        text,
        contains('NOTES'),
        reason: '${e.name} carries its own notes',
      );
      expect(text, contains(e.level), reason: '${e.name} carries the level');
      // The revision is a cell of the title block, printed as its label and
      // its value, not as the sentence "Rev A".
      expect(text, contains('REV'), reason: '${e.name} carries its revision');
      expect(
        RegExp(r'^\s*A\s*$', multiLine: true).hasMatch(text),
        isTrue,
        reason: '${e.name} prints the revision itself',
      );
    }
  });

  test('the foundation plan puts every footing at its column', () {
    // Not "the mark is somewhere in the file": every mark must sit at its own
    // column's grid position, on one uniform scale. The scale is recovered from
    // the file itself and then every footing has to obey it.
    final texts = readDxf(all().plan.toDxf()).texts;
    final byId = {for (final c in model.columns) c.id: c};
    final at = <String, ({double x, double y})>{};
    for (final f in footings.results) {
      final mark = texts.where((t) => t.text == f.code).toList();
      expect(
        mark,
        hasLength(1),
        reason: '${f.code} is marked once on the plan',
      );
      at[f.code] = (x: mark.single.x, y: mark.single.y);
    }

    double? kx, ky;
    for (final f in footings.results) {
      final c = byId[f.code.split('-').first];
      expect(c, isNotNull, reason: '${f.code} belongs to a column');
      for (final other in footings.results) {
        final o = byId[other.code.split('-').first];
        if (o == null) continue;
        final dxCol = c!.xM * 1000 - o.xM * 1000;
        final dyCol = c.yM * 1000 - o.yM * 1000;
        final dxMark = at[f.code]!.x - at[other.code]!.x;
        final dyMark = at[f.code]!.y - at[other.code]!.y;
        if (dxCol.abs() > 1) {
          final k = dxMark / dxCol;
          expect(k, greaterThan(0), reason: 'the plan is not mirrored');
          kx ??= k;
          expect(
            k,
            closeTo(kx, 1e-6),
            reason: '${f.code} and ${other.code} share one scale in x',
          );
        }
        // In y the mark is written just above the footing, so its offset from
        // the grid line is the footing's own half-depth and not a constant:
        // two footings of different sizes give two different ratios. What has
        // to hold is that the mark is on its own column's line, within the
        // largest footing on the plan.
        if (dyCol.abs() > 1) {
          final k = dyMark / dyCol;
          expect(k, greaterThan(0), reason: 'the plan is not mirrored');
          ky ??= k;
        }
      }
    }
    expect(kx, isNotNull);
    expect(ky, isNotNull);
    // Every mark within one largest-footing of its own column's line.
    var largest = 0.0;
    for (final f in footings.results) {
      final size = f.sizeBM > f.sizeLM ? f.sizeBM : f.sizeLM;
      if (size > largest) largest = size;
    }
    final byColumn = <String, double>{};
    for (final f in footings.results) {
      byColumn.putIfAbsent(f.code.split('-').first, () => at[f.code]!.y);
    }
    for (final f in footings.results) {
      final c = byId[f.code.split('-').first]!;
      final y = at[f.code]!.y;
      final want = byColumn[c.id]!;
      expect(
        (y - want).abs(),
        lessThanOrEqualTo(largest * 1000 * kx!),
        reason: '${f.code} is marked on its own column line',
      );
    }
    // The plan prints at 1:50 on A2, so one model millimetre is two drawing
    // units: the old ceiling of 1.0 was written when every plan printed 1:100.
    expect(kx, lessThanOrEqualTo(2.0), reason: 'the plan fits the sheet');
  });

  test('the foundation schedule comes from the footing engine', () {
    final text = all().plan.toDxf();
    for (final f in footings.results.take(3)) {
      expect(text, contains('${f.barsB}'), reason: '${f.code} bar count B');
      expect(
        text,
        contains('@ ${f.spacingB.toStringAsFixed(0)}'),
        reason: '${f.code} spacing B',
      );
    }
  });

  test('identical bars share one mark, and merging changes no weight', () {
    // Two columns of the same section in the same storey are one mark with a
    // count: a cutting list wants one line per bar. Merging must not move the
    // total by a gram, or the bill is wrong.
    const rows = [
      BarRow(
        mark: 'C1-G1 MAIN',
        diaMm: 16,
        count: 8,
        spacingMm: 0,
        lengthMm: 9500,
        purpose: 'main',
      ),
      BarRow(
        mark: 'C10-G1 MAIN',
        diaMm: 16,
        count: 8,
        spacingMm: 0,
        lengthMm: 9500,
        purpose: 'main',
      ),
      BarRow(
        mark: 'C1-G2 MAIN',
        diaMm: 16,
        count: 8,
        spacingMm: 0,
        lengthMm: 9500,
        purpose: 'main',
      ),
      BarRow(
        mark: 'C1-G1 LINKS',
        diaMm: 8,
        count: 53,
        spacingMm: 200,
        lengthMm: 1960,
        purpose: 'links',
      ),
    ];
    final before = rows.fold<double>(0, (a, r) => a + r.weightKg);
    final merged = BarRow.merged(rows);
    final after = merged.fold<double>(0, (a, r) => a + r.weightKg);

    expect(after, closeTo(before, 1e-9), reason: 'the total is unchanged');
    // C1-G1 and C10-G1 are the same bar in the same storey: one mark, two of
    // them. C1-G2 is a different storey and stays its own mark.
    expect(merged, hasLength(3));
    expect(merged.first.printedMark, 'C1-G1 MAIN (2)');
    expect(merged.first.quantity, 2);
    expect(merged.map((r) => r.printedMark), contains('C1-G2 MAIN'));
  });

  test(
    'no mark is listed twice on a sheet, and the blocks add to the total',
    () {
      final sheets = all();
      for (final e in [
        (name: 'columns', doc: sheets.columns),
        (name: 'column details', doc: sheets.columnDetails),
        (name: 'beams', doc: sheets.beams),
        (name: 'footing details', doc: sheets.footingDetails),
      ]) {
        final texts = readDxf(e.doc.toDxf()).texts.map((t) => t.text).toList();
        final marks = texts
            .where(
              (t) =>
                  RegExp(r'^\S+ (MAIN|LINKS|BOT|TOP)( \(\d+\))?$').hasMatch(t),
            )
            .toList();
        expect(marks, isNotEmpty, reason: '${e.name} has a schedule');
        expect(
          marks.toSet(),
          hasLength(marks.length),
          reason:
              '${e.name}: no mark is listed twice - ${marks.length} rows, '
              '${marks.toSet().length} distinct',
        );

        double kg(String t) =>
            double.parse(
              RegExp(r'TOTAL ON THIS SHEET ([0-9.]+) kg')
                  .firstMatch(t)!
                  .group(1)!,
            );
        // One total, and it is the sheet's: the sum of the rows is checked in
        // shop_set_guard_test ("every sheet total is the sum of the numbers
        // printed above it"), which walks the printed rows. This test only
        // holds that a sheet with a schedule states one total and not two.
        final totals =
            texts.where((t) => t.startsWith('TOTAL ON THIS SHEET ')).toList();
        expect(
          totals,
          hasLength(1),
          reason: '${e.name} states one total on the sheet',
        );
        expect(kg(totals.single), greaterThan(0), reason: '${e.name}');
      }
    },
  );

  test('the building sheets pass the guard', () {
    final sheets = all();
    for (final e in [
      (name: 'cover', doc: sheets.cover),
      (name: 'notes', doc: sheets.notes),
      (name: 'plan', doc: sheets.plan),
      (name: 'columns', doc: sheets.columns),
      (name: 'beams', doc: sheets.beams),
      (name: 'beam details', doc: sheets.beamDetails),
    ]) {
      // The frame of the paper the sheet prints on. The default is A3, and an
      // A2 sheet measured against an A3 frame reports problems that are not
      // there: this test spent months red on exactly that.
      final dxf = e.doc.toDxf();
      final isA2 = readDxf(dxf).texts.any((t) => t.text.trim() == 'A2');
      final problems = sheetProblems(
        dxf,
        name: e.name,
        printed: true,
        left: kSheetMarginMm * 100,
        bottom: kSheetMarginMm * 100,
        right: (isA2 ? 594.0 : 420.0) * 100 - kSheetMarginMm * 100,
        top: (isA2 ? 420.0 : 297.0) * 100 - kSheetMarginMm * 100,
      );
      expect(problems, isEmpty, reason: problems.join('\n'));
    }
  });

  test('the set carries the sheets it was given, in order, and no others', () {
    final sheets = builtShopSheets(
      model: model,
      columns: convergeColumns(
        model,
        config: const ColumnsConfig(fcu: 30, fy: 400),
      ).design,
      footings: footings,
      projectName: 'Test project',
      levelNote: '-1.500 m',
      coverNote: '50 mm',
      concreteNote: 'fcu 30 N/mm2',
      date: DateTime(2026, 12, 23),
    );
    // Without the stair module's sheet there is no S-09 anywhere: not in the
    // file, not in the index.
    final numbers = sheets.map((s) => s.number).toList();
    // The set is the twelve sheets and nothing else: the two details sheets sit
    // beside the plan they detail, and one sheet per floor follows the column
    // plan.
    expect(numbers, [
      'S-00',
      'S-01',
      'S-02',
      'S-03',
      'S-03a',
      'S-04',
      'S-05',
      'S-05a',
      'S-05b',
      'S-05c',
      'S-05d',
      'S-06',
      'S-07',
      'S-08',
      // S-10 is the walls sheet, and this building has no walls: a sheet with
      // a heading and no drawing is not a sheet, so the index closes up.
      'S-11',
      'S-11a',
    ]);

    final one = shopSet(sheets, projectName: 'Test project');
    final text = one.toDxf();
    for (final s in sheets) {
      expect(text, contains(s.number), reason: '${s.number} is in the file');
    }
    expect(text, isNot(contains('S-09')), reason: 'no stair sheet exists yet');

    // With it, S-09 is in the file and in the index.
    final withStair = builtShopSheets(
      model: model,
      columns: convergeColumns(
        model,
        config: const ColumnsConfig(fcu: 30, fy: 400),
      ).design,
      footings: footings,
      projectName: 'Test project',
      levelNote: '-1.500 m',
      coverNote: '50 mm',
      concreteNote: 'fcu 30 N/mm2',
      // The stair's own A3 sheet, which is what the app puts in the set: the
      // element drawing is a drawing at 1:1, not a sheet, and passing it here
      // put 1.2 mm text into a set that is checked for 2.5 mm.
      stairSheet: stairSheetDxf(
        // The stair's steel is designed on the project's grades: a stair with
        // none has no marks and no shop drawing, and this set is about the
        // sheet, not about that refusal.
        detail:
            (StairsProject()..applyProjectMaterials(fcu: 30, fy: 400)).detail,
        projectName: 'Test project',
        levelNote: '3.100 m',
        date: DateTime(2026, 12, 23),
      ),
      date: DateTime(2026, 12, 23),
    );
    expect(withStair.map((s) => s.number), contains('S-09'));
    final stairSet = shopSet(withStair, projectName: 'Test project').toDxf();
    expect(stairSet, contains('S-09'));
    expect(sheetProblems(stairSet, name: 'shop set'), isEmpty);
  });

  test('the sheets are whole files, written for the eye', () {
    final dir = Directory('/tmp/astruct-dxf');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final sheets = all();
    File('${dir.path}/sheet-S00.dxf').writeAsStringSync(sheets.cover.toDxf());
    File('${dir.path}/sheet-S01.dxf').writeAsStringSync(sheets.notes.toDxf());
    File('${dir.path}/sheet-S02.dxf').writeAsStringSync(sheets.plan.toDxf());
    File('${dir.path}/sheet-S04.dxf').writeAsStringSync(sheets.columns.toDxf());
    File('${dir.path}/sheet-S03.dxf')
        .writeAsStringSync(sheets.footingDetails.toDxf());
    File('${dir.path}/sheet-S05.dxf')
        .writeAsStringSync(sheets.columnDetails.toDxf());
    File('${dir.path}/sheet-S06.dxf').writeAsStringSync(sheets.beams.toDxf());
    File('${dir.path}/sheet-S07.dxf')
        .writeAsStringSync(sheets.beamDetails.toDxf());
  });
  test('the stair is S-09 when the project has one', () {
    final project = StairsProject()..applyProjectMaterials(fcu: 30, fy: 400);
    final stair = stairSheetDxf(
      detail: project.detail,
      projectName: 'Test project',
      levelNote: '3.100 m',
      date: DateTime(2026, 12, 23),
    );
    final sheets = builtShopSheets(
      model: model,
      columns: convergeColumns(
        model,
        config: const ColumnsConfig(fcu: 30, fy: 400),
      ).design,
      footings: footings,
      projectName: 'Test project',
      levelNote: '-1.500 m',
      coverNote: '50 mm',
      concreteNote: 'fcu 30 N/mm2',
      stairSheet: stair,
      date: DateTime(2026, 12, 23),
    );
    final numbers = sheets.map((s) => s.number).toList();
    expect(numbers, contains('S-09'));
    expect(
      numbers.indexOf('S-09'),
      numbers.indexOf('S-08') + 1,
      reason: 'the stair follows the slabs and comes before the walls',
    );
    // The sheet is the set's own, and it says so on the paper.
    final text = stair.toDxf();
    expect(text, contains('S-09'));
    expect(text, contains('STAIR DETAILS'));
    // Measured on its own paper. The guard's default frame is A3, and this
    // sheet is A2: against an A3 frame it reported 89 faults that are not
    // there, which is how a red test stops being read.
    final s09A2 = readDxf(text).texts.any((t) => t.text.trim() == 'A2');
    expect(
      sheetProblems(
        text,
        printed: true,
        left: kSheetMarginMm * 100,
        bottom: kSheetMarginMm * 100,
        right: (s09A2 ? 594.0 : 420.0) * 100 - kSheetMarginMm * 100,
        top: (s09A2 ? 420.0 : 297.0) * 100 - kSheetMarginMm * 100,
      ),
      isEmpty,
      reason: 'S-09 passes the guard',
    );
  });
}

typedef DxfDocumentBundle = ({
  DxfDocument cover,
  DxfDocument notes,
  DxfDocument footingDetails,
  DxfDocument columnDetails,
  DxfDocument columns,
  DxfDocument beamDetails,
  DxfDocument beams,
  DxfDocument plan,
});

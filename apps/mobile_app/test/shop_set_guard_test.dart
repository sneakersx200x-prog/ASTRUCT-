// The whole set, measured sheet by sheet: the same checks the acceptance gate
// names - the smallest text on the printed sheet, anything outside the frame,
// anything overlapping, and the palette - on every sheet the app builds.
//
// It builds the set the way the app does: the covers from the cover module, the
// stair's own A3 sheet, and the project's own name.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/column_engine.dart';
import 'package:astruct/column_convergence.dart';
import 'package:astruct/cover_inputs.dart';
import 'package:astruct/dxf/shop_sheet.dart';
import 'package:astruct/dxf/shop_sheets.dart';
import 'package:astruct/dxf/stair_sheet.dart';
import 'package:astruct/footing_engine.dart';
import 'package:astruct/stair_engine.dart';

import 'schedule_materials_fixture.dart';

import 'package:astruct/stairs_project.dart';

import 'dxf_guard.dart';
import 'fixtures/his_project.dart';

void main() {
  // The grades and the loads the schedule designs from: the engines refuse a
  // building whose grade is not entered rather than designing it on their own
  // 30/400, so a test that walks the rows hands the project what the app hands
  // it. Without this every row is a refusal and the schedule is empty.
  setUp(projectWithMaterials);

  final model = hisProject().model;
  final covers = const CoverInputs(durabilityCoverMm: 35);
  final stair = StairsProject(
    base: const StairInput(fy: 400, fcu: 30, coverMm: 20),
  )..covers = covers;
  // A footing is sized on the soil report's capacity, so a project without one has no footings.
  final footings = footingsForModel(model, config: sampleFootingsConfig);
  final sheets = builtShopSheets(
    model: model,
    columns: convergeColumns(
      model,
      config: const ColumnsConfig(fcu: 30, fy: 400),
    ).design,
    footings: footings,
    projectName: 'Set guard',
    levelNote: '-1.500 m',
    coverNote: '50 mm',
    concreteNote: 'fcu 30 N/mm2',
    covers: covers,
    stairSheet: stairSheetDxf(
      detail: stair.detail,
      projectName: 'Set guard',
      levelNote: '3.000 m',
      cover: stair.cover,
      date: DateTime(2026, 12, 23),
    ),
    date: DateTime(2026, 12, 23),
  );

  test('the set is the twelve sheets', () {
    final numbers = sheets.map((s) => s.number).toList();
    for (final n in [
      'S-00', 'S-01', 'S-02', 'S-03', 'S-04', 'S-05', 'S-06', 'S-07',
      'S-08', 'S-09',
      // The continuation sheets: four footing sizes at two a sheet, and one
      // column sheet per floor. S-10 is not here: this project has no walls,
      // and a sheet with a heading and no drawing is not a sheet.
      'S-03a', 'S-05a', 'S-05b', 'S-05c', 'S-05d', 'S-11',
    ]) {
      expect(numbers, contains(n), reason: '$n is in the set');
    }
  });

  test('every sheet passes the gate on its own paper', () {
    for (final s in sheets) {
      final dxf = s.sheet.toDxf();
      // The paper is printed in the title block, and the frame follows it: an
      // A2 sheet checked against an A3 frame reports problems that are not
      // there.
      // The paper is a cell of the title block, not a phrase: the sheet prints
      // the label on its own, beside the SIZE label, so the file is read for
      // that text rather than for a sentence that used to hold it.
      final isA2 = readDxf(dxf).texts.any((t) => t.text.trim() == 'A2');
      final right = (isA2 ? 594.0 : 420.0) * 100 - kSheetMarginMm * 100;
      final top = (isA2 ? 420.0 : 297.0) * 100 - kSheetMarginMm * 100;
      final problems = sheetProblems(
        dxf,
        name: s.number,
        printed: true,
        left: kSheetMarginMm * 100,
        bottom: kSheetMarginMm * 100,
        right: right,
        top: top,
      );
      expect(
        problems,
        isEmpty,
        reason: '${s.number} ${s.title}:\n${problems.join('\n')}',
      );
      expect(
        colorProblems(dxf, name: s.number),
        isEmpty,
        reason: '${s.number} is off the palette',
      );

      final texts = readDxf(dxf).texts;
      final minText = texts
          .map((t) => t.height)
          .reduce((a, b) => a < b ? a : b);
      expect(
        minText,
        greaterThanOrEqualTo(250),
        reason: '${s.number} prints text at ${minText.round()} units',
      );
      // The paper is named on the sheet.
      expect(
        readDxf(dxf).texts.any((t) => t.text.trim() == 'A3' || t.text.trim() == 'A2'),
        isTrue,
        reason: '${s.number} does not name its paper',
      );
      // And the project's own name, never a probe's.
      expect(
        dxf.toLowerCase(),
        isNot(contains('probe')),
        reason: '${s.number}',
      );
      expect(
        dxf.toLowerCase(),
        contains('set guard'),
        reason: '${s.number} does not print the project it was built for',
      );
    }
  });

  test('no sheet prints an Arabic-Indic digit or a broken placeholder', () {
    // An Arabic-Indic digit on a plate is not a style question: the sheet's own
    // text path converts digits to Latin, and while that conversion was broken
    // it wrote the two characters "$i" instead of a digit - the cover read
    // "· $i أدوار ·". A guard that only forbids the digits passes on a plate
    // where every digit has been destroyed, so this one forbids both.
    final arabicDigit = RegExp(r'[\u0660-\u0669\u06F0-\u06F9]');
    for (final s in sheets) {
      final texts = readDxf(s.sheet.toDxf()).texts.map((t) => t.text);
      for (final t in texts) {
        expect(
          arabicDigit.hasMatch(t),
          isFalse,
          reason: '${s.number} prints an Arabic-Indic digit: $t',
        );
        expect(
          t.contains(r'$i'),
          isFalse,
          reason: '${s.number} prints a broken digit placeholder: $t',
        );
      }
    }
  });

  test('no sheet talks about the software to the man building it', () {
    // An execution sheet is read by a contractor and a site engineer. "The app's
    // default", "the engine", "the software" are words for a report, not for a
    // drawing: the sheet prints the value that was used, and the reason a value
    // has no clause behind it lives in the findings, not on the plate.
    const banned = [
      'app',
      'engine',
      'software',
      'default',
      'التطبيق',
      'المحرك',
      'البرنامج',
      'افتراضي',
    ];
    for (final s in sheets) {
      final text = readDxf(s.sheet.toDxf()).texts.map((t) => t.text).join(' ');
      for (final word in banned) {
        final hit = word == 'app'
            ? RegExp(r'\bapp\b', caseSensitive: false).hasMatch(text)
            : text.toLowerCase().contains(word.toLowerCase());
        expect(
          hit,
          isFalse,
          reason: '${s.number} prints "$word" on the sheet',
        );
      }
    }
  });

  test('the column plan states every section its columns carry', () {
    // A column that changes section above floor 3 has two sizes, and a plan
    // that prints the ground size alone sends the man on the floor to pour it
    // all the way up. Every size a column's groups carry is printed on the
    // plan, in the order the groups run up the building.
    final columns = convergeColumns(
      model,
      config: const ColumnsConfig(fcu: 30, fy: 400),
    ).design;
    final dxf = sheets.firstWhere((s) => s.number == 'S-04').sheet.toDxf();
    final printed = readDxf(dxf).texts.map((t) => t.text.trim()).toSet();
    for (final c in model.columns) {
      final sizes = <String>[];
      for (final g in columns.groups) {
        if (g.code.split('-').first != c.id) continue;
        final size = '${g.bMm.round()}x${g.hMm.round()}';
        if (!sizes.contains(size)) sizes.add(size);
      }
      expect(sizes, isNotEmpty, reason: '${c.id} has no group');
      expect(
        printed,
        contains(sizes.join('/')),
        reason: '${c.id} carries ${sizes.join("/")} and the plan does not '
            'print it',
      );
    }
    // And the plan says what the order means: two sizes without the groups
    // that own them is a callout nobody can act on.
    final notes = readDxf(dxf).texts.map((t) => t.text).join(' ');
    expect(notes, contains('G1'), reason: 'the plan does not name the groups');
    expect(notes, contains('G2'), reason: 'the plan does not name the groups');
  });

  test('the set prints on one paper, and the default is A2', () {
    // The paper belongs to the project, not to the sheet: a set is folded and
    // filed at one size, and a sheet that picks its own arrives at A3 among A2
    // sheets. The size is a project setting with A2 as its default, and every
    // sheet of the set follows it - checked in shop_dimension_chain_test, which
    // builds the same set on A3 and on the default.
    for (final s in sheets) {
      final texts = readDxf(s.sheet.toDxf()).texts
          .map((t) => t.text.trim())
          .toList();
      expect(texts, contains('A2'), reason: '${s.number} is not on the set paper');
      expect(texts, isNot(contains('A3')), reason: '${s.number} is on A3 alone');
    }
  });

  test('a project with no walls has no wall sheet, and the index closes up', () {
    final numbers = sheets.map((s) => s.number).toList();
    expect(numbers, isNot(contains('S-10')));
    // The cover lists what was built, so the wall sheet is not on it either.
    final cover = readDxf(sheets.first.sheet.toDxf()).texts
        .map((t) => t.text.trim())
        .toList();
    expect(cover, isNot(contains('S-10')));
  });

  test('every column is scheduled exactly once per band and bar type', () {
    // The take-off is read column by column: a man cuts the steel for C7 and
    // has to find C7 in the schedule. A row covers several columns when they
    // share one bar call, and the row prints the columns it covers, so the
    // coverage is readable and checkable: for each band and each bar type the
    // rows of that band and type cover every column of the building exactly
    // once - no column missing (its steel is nowhere) and none twice (its steel
    // is ordered twice).
    final rows = sheetBarRows['S-04'] ?? const <BarRow>[];
    expect(rows, isNotEmpty, reason: 'S-04 prints no schedule to check');
    // The columns the building has, from the model the sheet was drawn from.
    final columns = {for (final c in model.columns) c.id};
    expect(columns.length, 12, reason: 'the fixture is a 12 column building');
    // band|bar type -> the column ids the rows of that band and type cover.
    final covered = <String, List<String>>{};
    for (final r in rows) {
      final parts = r.mark.split(' ');
      final type = parts.length > 1 ? parts[1] : '';
      final codes = r.members.isEmpty ? [parts.first] : r.members;
      for (final code in codes) {
        final dash = code.lastIndexOf('-');
        final band = dash < 0 ? '' : code.substring(dash + 1);
        covered
            .putIfAbsent('$band|$type', () => <String>[])
            .add(code.split('-').first);
      }
    }
    expect(
      covered.keys.toSet(),
      {'G1|MAIN', 'G1|LINKS', 'G2|MAIN', 'G2|LINKS'},
      reason: 'S-04 schedules $covered',
    );
    for (final e in covered.entries) {
      final ids = e.value;
      expect(
        ids.toSet().length,
        ids.length,
        reason: '${e.key} prints a column twice: $ids',
      );
      expect(
        ids.toSet(),
        columns,
        reason: '${e.key} covers ${ids.toSet().length} of ${columns.length} '
            'columns: ${ids.toSet()}',
      );
    }
  });

  test('every sheet total is the sum of the numbers printed above it', () {
    // The take-off is read off the last line of the schedule. A total that is
    // the sum of the unrounded weights does not add up on the paper, and the
    // man who orders steel from it is short or over by the difference and has
    // no way to see it. So the test reads the column as printed: the kg cell of
    // every row, added up, must equal the total exactly - not close to it.
    for (final s in sheets) {
      // S-11 is the compiled schedule of the whole set: its total is the set's,
      // and it is checked where it is built.
      if (s.number.startsWith('S-11')) continue;
      final rows = sheetBarRows[s.number] ?? const <BarRow>[];
      if (rows.isEmpty) continue;
      final texts = readDxf(s.sheet.toDxf()).texts
          .map((t) => t.text.trim())
          .toList();
      final totalLine = texts.firstWhere(
        (t) => t.startsWith('TOTAL ON THIS SHEET') || t.startsWith('TOTAL '),
        orElse: () => '',
      );
      expect(totalLine, isNotEmpty, reason: '${s.number} prints no total');
      final printedTotal = double.parse(
        RegExp(r'([0-9]+\.[0-9])').firstMatch(totalLine)!.group(1)!,
      );
      // The rows as the schedule prints them: one decimal, in order.
      final printedRows = [
        for (final r in rows)
          double.parse(r.weightKg.toStringAsFixed(1)),
      ];
      final sum = printedRows.fold<double>(0, (a, b) => a + b);
      expect(
        printedTotal,
        closeTo(sum, 0.0001),
        reason: '${s.number}: the total prints $printedTotal but the rows '
            'printed above it add to ${sum.toStringAsFixed(1)}',
      );
      // And the row values on the paper are the ones summed: the sheet prints
      // each row's own weight, so the printed column is the column added up.
      for (final r in rows) {
        expect(
          texts,
          contains(r.weightKg.toStringAsFixed(1)),
          reason: '${s.number}: the row ${r.mark} prints its weight',
        );
      }
    }
  });

  test('the stair level table prints a value where it has one, and a dash where it has not', () {
    // A landing is not a flight: it has a level and nothing else. Printing the
    // arriving flight's riser height on the landing's row says the landing has
    // one, and a reader takes it. The rule is the distinction, not the shape:
    // every cell that has a value prints it, every cell that has none prints a
    // dash, and every row has a cell under every head.
    final stair = sheets.firstWhere((s) => s.number == 'S-09');
    final texts = readDxf(stair.sheet.toDxf()).texts
        .map((t) => t.text.trim())
        .toList();
    final heads = ['STATION', 'TOP (m)', 'No.', 'RISE (mm)', 'GOING (mm)',
      '2R+T (mm)'];
    for (final head in heads) {
      expect(texts, contains(head), reason: 'S-09 does not print the head $head');
    }
    // The bottom landing: a level, and dashes where a flight's numbers go.
    final bottom = texts.indexOf('BOTTOM LANDING');
    expect(bottom, greaterThanOrEqualTo(0), reason: 'no bottom landing row');
    final bottomCells = texts.skip(bottom + 1).take(heads.length - 1).toList();
    expect(bottomCells.length, heads.length - 1,
        reason: 'the bottom landing row is short: $bottomCells');
    expect(bottomCells.first, '0.000', reason: 'the level cell: $bottomCells');
    for (final cell in bottomCells.skip(1)) {
      expect(cell, '-', reason: 'a landing prints a flight number: $bottomCells');
    }
    // The flight that arrives at the top landing: every cell has a value.
    final top = texts.indexWhere((t) => t.startsWith('TOP LANDING'));
    expect(top, greaterThanOrEqualTo(0), reason: 'no top landing row');
    final topCells = texts.skip(top + 1).take(heads.length - 1).toList();
    expect(topCells, isNot(contains('-')),
        reason: 'the arriving flight prints a dash: $topCells');
    expect(topCells[1], isNotEmpty, reason: 'the riser count cell: $topCells');
  });

  test('a link\'s cut length is the sum of its own bend dimensions', () {
    // The bender works to A, B and C: he sets his stops at the legs and bends
    // the hook. If the three numbers on the schedule do not add up to the cut
    // length printed beside them, one of the four is wrong - and it is the
    // bender who finds out, with a bar already cut.
    var checked = 0;
    for (final s in sheets) {
      for (final r in sheetBarRows[s.number] ?? const <BarRow>[]) {
        // A closed link has legs and a hook by definition: a link row that
        // prints a dash there was built without its shape, and the storey
        // sheets drew their links as a straight bar for exactly that reason.
        if (r.shape == BarShape.stirrup) {
          expect(
            r.legsMm.length >= 2 && r.hookMm > 0,
            isTrue,
            reason: '${s.number} ${r.mark}: a link with no bend dimensions',
          );
        }
        if (r.legsMm.length < 2 || r.hookMm <= 0) continue;
        final sum = 2 * (r.legsMm[0] + r.legsMm[1]) + 2 * r.hookMm;
        expect(
          sum,
          closeTo(r.lengthMm, 0.51),
          reason: '${s.number} ${r.mark}: 2(A+B) + 2C = '
              '${sum.toStringAsFixed(1)} but the cut is '
              '${r.lengthMm.toStringAsFixed(1)}',
        );
        checked++;
      }
    }
    expect(checked, greaterThan(0), reason: 'no row carries its bend dimensions');
  });

  test('the bending schedule prints a dash where a bar has no bend', () {
    // A straight bar has one dimension and it is the cut length; printing it
    // again as A says the bar has a leg to bend. The A/B/C columns are printed
    // for every row, and the row without a bend says so with a dash.
    final schedule = sheets.firstWhere((s) => s.number.startsWith('S-11'));
    final texts = readDxf(schedule.sheet.toDxf()).texts
        .map((t) => t.text.trim())
        .toList();
    for (final head in ['A', 'B', 'C']) {
      expect(texts, contains(head), reason: 'S-11 does not print the head $head');
    }
    expect(texts, contains('-'), reason: 'no row prints a dash in A/B/C');
  });

  test('every sheet holds paper, palette and text floor on A3 (overlap pass pending)', () {
    // The set prints on A2 by default, and A3 is the paper an office printer
    // takes: a set that is only checked on A2 is checked on the paper nobody
    // hands to the site. The same gate runs on the smaller sheet - the frame
    // follows the paper, so the bounds are read off what the sheet prints.
    // The stair's sheet is built by the caller, before the set is, so the
    // set's paper has to be set before it: a stair sheet built while the
    // default is still A2 arrives on A2 inside an A3 set and prints its title
    // block past the frame. appShopSet sets the paper first for this reason.
    ShopSheet.defaultPaper = SheetPaper.a3;
    final a3 = builtShopSheets(
      model: model,
      columns: convergeColumns(
        model,
        config: const ColumnsConfig(fcu: 30, fy: 400),
      ).design,
      footings: footingsForModel(model, config: sampleFootingsConfig),
      projectName: 'Set guard',
      levelNote: '-1.500 m',
      coverNote: '50 mm',
      concreteNote: 'fcu 30 N/mm2',
      covers: covers,
      stairSheet: stairSheetDxf(
        detail: stair.detail,
        projectName: 'Set guard',
        levelNote: '3.000 m',
        cover: stair.cover,
        date: DateTime(2026, 12, 23),
      ),
      paper: SheetPaper.a3,
      date: DateTime(2026, 12, 23),
    );
    expect(a3, isNotEmpty);
    for (final s in a3) {
      final dxf = s.sheet.toDxf();
      // What this test holds on A3: the paper, the palette and the smallest
      // word. What it does NOT hold, and the name says so: the overlap pass.
      // The plans and details are laid out for an A2 cell and scaled onto A3,
      // and their own labels collide on the smaller sheet; the fix is to lay
      // them out for the cell they get, which is separate work.
      expect(colorProblems(dxf, name: s.number), isEmpty,
          reason: '${s.number} is off the palette on A3');
      final texts = readDxf(dxf).texts;
      expect(
        texts.any((t) => t.text.trim() == 'A3'),
        isTrue,
        reason: '${s.number} does not print A3 on an A3 set',
      );
      final minText = texts.map((t) => t.height).reduce((a, b) => a < b ? a : b);
      expect(
        minText,
        greaterThanOrEqualTo(250),
        reason: '${s.number} prints text at ${minText.round()} units on A3',
      );
    }
    // Back to the set's default, so a later test is not judged on A3.
    ShopSheet.defaultPaper = SheetPaper.a2;
  });

  test('no plan claims 1:50 on A3, where it cannot fit', () {
    // A3 is a details-and-tables sheet: a 15.1 m building at 1:50 needs 302 mm
    // of drawing and the paper has 264 mm left of its column at best. A plan
    // that prints 1:50 on A3 is a plan that was shrunk to fit while its title
    // kept the scale - the drawing no longer measures, and the number on it is
    // a lie the man at the site has no way to see.
    ShopSheet.defaultPaper = SheetPaper.a3;
    final a3 = builtShopSheets(
      model: model,
      columns: convergeColumns(
        model,
        config: const ColumnsConfig(fcu: 30, fy: 400),
      ).design,
      footings: footingsForModel(model, config: sampleFootingsConfig),
      projectName: 'Set guard',
      levelNote: '-1.500 m',
      coverNote: '50 mm',
      concreteNote: 'fcu 30 N/mm2',
      covers: covers,
      stairSheet: stairSheetDxf(
        detail: stair.detail,
        projectName: 'Set guard',
        levelNote: '3.000 m',
        cover: stair.cover,
        date: DateTime(2026, 12, 23),
      ),
      paper: SheetPaper.a3,
      date: DateTime(2026, 12, 23),
    );
    for (final s in a3) {
      final texts = readDxf(s.sheet.toDxf()).texts
          .map((t) => t.text.trim())
          .toList();
      for (final t in texts) {
        // A plan's own title, not any line that happens to contain the word: a
        // footing detail's "PLAN AND SECTION SCALE 1:50" is a 2.5 m footing and
        // fits A3 at 1:50 with room to spare.
        final upper = t.toUpperCase();
        final isPlanTitle = RegExp(r'(FOUNDATION|COLUMN|BEAM|SLAB|FRAME)\s+PLAN')
                .hasMatch(upper) &&
            !upper.contains('SECTION');
        if (!isPlanTitle) continue;
        if (!t.contains('1:')) continue;
        expect(
          t.contains('1:50'),
          isFalse,
          reason: '${s.number} prints "$t" on A3: a 15.1 m plan at 1:50 needs '
              '302 mm and A3 leaves 264 mm',
        );
      }
    }
    ShopSheet.defaultPaper = SheetPaper.a2;
  });
}

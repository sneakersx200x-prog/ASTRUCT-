import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/sheet_register.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/report/plate_page.dart';
import 'package:astruct/report/report_fonts.dart';

import 'package:astruct/dxf/column_plan_dxf.dart';
import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/model/building_model.dart';

import 'dxf_guard.dart';

// The column plan is where the column schedule is used from: a column with no
// row is poured from memory, and a row with no column is steel for a place
// nobody can find. The tag is the binding, and the test reads the written
// drawing for both directions.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The faces first: a plate composed before they load is laid out on an
  // estimated letter width, and the same plate composed after them is not.
  setUpAll(() async {
    await ReportFonts.load();
  });

  BuildingModel model() => BuildingModel(
        xSpans: const [5, 5, 5],
        ySpans: const [6, 6],
        floors: 5,
      );

  const config = ColumnsConfig(
    fcu: 30,
    fy: 400,
    nFloors: 5,
    topEndCase: ColumnEndCase.one,
    bottomEndCase: ColumnEndCase.one,
  );

  final m = model();
  final design = modelColumnDesign(m, config);

  test('the engine designs a group for every column', () {
    expect(m.columns, hasLength(12));
    expect(design.groups, isNotEmpty);
    final plan = ColumnPlanDxf(model: m, groups: design.groups);
    for (final c in m.columns) {
      expect(plan.groupFor(c), isNotNull,
          reason: '${c.id} has no group, so it has no section to be drawn at');
    }
  });

  test('every column on the plan has a row, and every row has a column', () {
    final plan = ColumnPlanDxf(model: m, groups: design.groups);
    final tags = plan.tags;
    final rows = [for (final g in design.groups) g.code];

    // The plan tags each column with its group at the foot; the schedule has a
    // row per storey group, so every tag has a row and every row's column is on
    // the plan. A tag that names no row, or a column with no tag, is the defect.
    for (final t in tags) {
      expect(rows, contains(t), reason: '$t is on the plan and not in the table');
    }
    final taggedColumns = {
      for (final t in tags) RegExp(r'\d+').firstMatch(t)!.group(0),
    };
    final rowColumns = {
      for (final r in rows) RegExp(r'\d+').firstMatch(r)!.group(0),
    };
    expect(taggedColumns, rowColumns,
        reason: 'a column with no row is poured from memory; a row with no '
            'column is steel for a place nobody can find');
    expect(tags, hasLength(m.columns.length),
        reason: 'one tag per column on the plan');

    final read = readDxf(plan.build().toDxf());
    final drawn = [
      for (final t in read.texts)
        if (tags.contains(t.text.trim())) t.text.trim(),
    ];
    expect(drawn.toSet(), tags.toSet(),
        reason: 'a column whose tag is not on the sheet has no number');
    expect(drawn.length, tags.length);
  });

  test('each column is drawn at its own group section', () {
    final plan = ColumnPlanDxf(model: m, groups: design.groups);
    final doc = plan.build(sheet: false);
    final polys = doc.entities.whereType<DxfPolyline>().toList();
    for (final c in m.columns) {
      final g = plan.groupFor(c)!;
      final cx = c.xM * 1000;
      final cy = c.yM * 1000;
      final rect = polys.where((q) {
        final xs = q.points.map((e) => e.x);
        final ys = q.points.map((e) => e.y);
        final rx = (xs.reduce((a, b) => a < b ? a : b) +
                xs.reduce((a, b) => a > b ? a : b)) /
            2;
        final ry = (ys.reduce((a, b) => a < b ? a : b) +
                ys.reduce((a, b) => a > b ? a : b)) /
            2;
        return (rx - cx).abs() < 1 && (ry - cy).abs() < 1;
      }).toList();
      expect(rect, hasLength(1), reason: '${c.id} is not drawn once');
      final xs = rect.first.points.map((e) => e.x).toList();
      final ys = rect.first.points.map((e) => e.y).toList();
      final w = xs.reduce((a, b) => a > b ? a : b) -
          xs.reduce((a, b) => a < b ? a : b);
      final h = ys.reduce((a, b) => a > b ? a : b) -
          ys.reduce((a, b) => a < b ? a : b);
      expect(w, closeTo(g.bMm, 0.5),
          reason: '${c.id} is drawn at another width than its group');
      expect(h, closeTo(g.hMm, 0.5),
          reason: '${c.id} is drawn at another depth than its group');
    }
  });

  test('the plan says the columns are square to the axes', () {
    final read = readDxf(ColumnPlanDxf(model: m, groups: design.groups).build().toDxf());
    expect(
      read.texts.any((t) => t.text.contains('square to the axes')),
      isTrue,
      reason: 'the model holds no rotation, and the sheet has to say so',
    );
  });

  test('the plan prints its own page', () async {
    final view = ColumnPlanDxf(model: m, groups: design.groups, language: SheetLanguage.arabic)
        .build(sheet: false);
    // The paper is the register's, not this test's: a second place that names
    // the sheet is a place that drifts from the one the cover reads.
    final paper = SheetRegister.sheetPaperOf('S-05')!;
    final probe = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: SheetFrame.arabicOf('COLUMN PLAN') ?? 'COLUMN PLAN',
        number: 'S-05',
        scale: 'as noted',
        language: SheetLanguage.arabic,
      ),
    );
    final chosen = probe.scaleFor(view);
    expect(chosen, isNotNull);
    final composer = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: SheetFrame.arabicOf('COLUMN PLAN') ?? 'COLUMN PLAN',
        number: 'S-05',
        scale: chosen!.label,
        project: 'Building A',
        date: DateTime(2026, 12, 27),
        level: 'GROUND',
        notes: const ['كل الأبعاد بالمليمترات إلا إذا ذُكر غير ذلك.'],
        unitsPerMm: chosen.denominator,
        language: SheetLanguage.arabic,
      ),
      publishWithGaps: true,
    )..place(view,
        label: SheetFrame.arabicOf('COLUMN PLAN') ?? 'COLUMN PLAN',
        scale: chosen);
    for (final g in design.groups.take(3)) {
      composer.schedule(columnElementSchedule(g));
    }
    final doc = composer.build();
    expect(composer.problems, isEmpty, reason: composer.problems.join('; '));
    final bytes = await PlatePage.pdf(doc);
    expect(String.fromCharCodes(bytes).startsWith('%PDF'), isTrue);
    final out = Directory('/tmp/astruct-plate')..createSync(recursive: true);
    File('${out.path}/S-05.pdf').writeAsBytesSync(bytes);
    // ignore: avoid_print
    print('S-05 plate: ${paper.widthMm}x${paper.heightMm} at ${chosen.label}, '
        'fill ${(composer.fillLong * 100).toStringAsFixed(0)}% x '
        '${(composer.fillShort * 100).toStringAsFixed(0)}%');
  });
}

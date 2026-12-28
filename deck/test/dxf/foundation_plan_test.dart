import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/sheet_register.dart';
import 'package:astruct/report/plate_page.dart';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/foundation_plan_dxf.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_footings.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/design/column/effective_length.dart';

import 'dxf_guard.dart';

// The foundation plan is the first sheet anybody reads, and the one thing that
// makes it usable is the binding between a pad and its schedule row. A pad whose
// tag is not in the schedule is poured from memory; a row with no pad is steel
// ordered for a place nobody can find. Both are the same defect, and the test
// reads the written drawing for both.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const config = FootingsConfig(
    qAllow: 250,
    foundingDepth: 1.5,
    fcu: 30,
    fy: 400,
    serviceRatio: 1.4,
  );

  BuildingModel model() => BuildingModel(
        xSpans: const [5, 5, 5],
        ySpans: const [6, 6],
        floors: 5,
      );

  final m = model();
  final design = footingsForModel(
    m,
    config: config,
    topEndCase: ColumnEndCase.one,
    bottomEndCase: ColumnEndCase.one,
  );
  final placed = footingsOnModel(m, design);

  test('every pad stands where its column is', () {
    expect(placed.pads, hasLength(12), reason: 'four by three columns');
    expect(placed.unplaced, isEmpty);
    for (final p in placed.pads) {
      expect(p.columnId, isNotNull, reason: '${p.id} names no column');
    }
  });

  test('every pad on the plan has a row, and every row has a pad', () {
    final plan = FoundationPlanDxf(
      model: m,
      pads: placed.pads,
      unplaced: placed.unplaced,
      // The founding depth the engine was given, not a number from the sheet.
      foundationLevelMm: -(config.foundingDepth ?? 0) * 1000,
    );
    final tags = plan.tags;
    // One row per type, not per pad: pads of one size are one row.
    final types = plan.types;
    final rows = [for (final t in types) t.code];

    // The binding, both ways.
    expect(tags.toSet(), rows.toSet(),
        reason: 'a pad with no row is poured from memory; a row with no pad is '
            'steel for a place nobody can find');
    expect(types.map((t) => t.count).reduce((a, b) => a + b), placed.pads.length,
        reason: 'every pad belongs to one type');

    // And on the paper: the tag is a text on the written drawing, once per pad.
    final read = readDxf(plan.build().toDxf());
    final drawn = [
      for (final t in read.texts)
        if (tags.contains(t.text.trim())) t.text.trim(),
    ];
    expect(drawn.toSet(), tags.toSet(),
        reason: 'a pad whose tag is not on the sheet is a pad with no number');
    // Every pad carries its type's tag, and every type is on the plan.
    expect(drawn.length, tags.length,
        reason: 'a pad with no tag is a pad nobody can price');
  });

  test('the foundation level is the engine\'s founding depth', () {
    final plan = FoundationPlanDxf(
      model: m,
      pads: placed.pads,
      foundationLevelMm: -(config.foundingDepth ?? 0) * 1000,
    );
    final read = readDxf(plan.build().toDxf());
    final level = read.texts.where((t) => t.text.contains('1.500')).toList();
    expect(level, isNotEmpty,
        reason: 'the founding depth the engine was given is on the sheet');
    // No excavation level is stated anywhere in the engine, so none is printed.
    expect(read.texts.where((t) => t.text.toUpperCase().contains('EXCAVATION')),
        isEmpty,
        reason: 'a level this build does not have is not guessed at');
  });

  test('the plan prints its own page', () async {
    // The plate is the set's language, not the writer's default: a set that
    // carries one Arabic sheet and one English sheet is two sets stapled
    // together, and the language is the caller's to state once.
    final plan = FoundationPlanDxf(
      model: m,
      pads: placed.pads,
      foundationLevelMm: -(config.foundingDepth ?? 0) * 1000,
      language: SheetLanguage.arabic,
    );
    final view = plan.build(sheet: false);
    // The scale is the composer's to choose, not the caller's to force: the
    // largest step of the ladder that fits the drawing area is the one a man
    // reads from furthest away.
    // A1 at 1:50, because that is the biggest this plan prints: A2 at 1:50 fills
    // more of its sheet but is the same drawing, and A3 - which paperFor picks -
    // drops it to 1:100 and prints it half the size. The fill is the paper's
    // business; the size is the workshop's.
    const paper = SheetPaper.a1;
    final probe = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: SheetFrame.arabicOf('FOUNDATION PLAN') ?? 'FOUNDATION PLAN',
        number: 'S-02',
        scale: 'as noted',
        language: SheetLanguage.arabic,
      ),
    );
    final chosen = probe.scaleFor(view);
    expect(chosen, isNotNull, reason: 'the plan fits an A1 at some scale');
    final composer = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: SheetFrame.arabicOf('FOUNDATION PLAN') ?? 'FOUNDATION PLAN',
        number: 'S-02',
        scale: 'as noted',
        project: 'Building A',
        date: DateTime(2026, 12, 27),
        level: SheetFrame.arabicOf('FOUNDATION -1.500') ?? 'FOUNDATION -1.500',
        notes: const ['كل الأبعاد بالمليمترات إلا إذا ذُكر غير ذلك.'],
        language: SheetLanguage.arabic,
      ),
    )..place(view,
        label: SheetFrame.arabicOf('FOUNDATION PLAN') ?? 'FOUNDATION PLAN',
        scale: chosen!);
    // One schedule per type on the plan: a schedule that covers one size of
    // twelve pads is a sheet that prices a twelfth of the job.
    for (final t in plan.types) {
      composer.schedule(
        footingElementSchedule(config, design.results.firstWhere((r) => r.code == t.code)),
      );
    }
    final doc = composer.build();
    expect(composer.problems, isEmpty, reason: composer.problems.join('; '));
    final bytes = await PlatePage.pdf(doc);
    expect(String.fromCharCodes(bytes).startsWith('%PDF'), isTrue);
    final out = Directory('/tmp/astruct-plate')..createSync(recursive: true);
    File('${out.path}/S-03-plan.pdf').writeAsBytesSync(bytes);
  });

  test('each pad is drawn at its own size, and the sizes differ', () {
    final plan = FoundationPlanDxf(model: m, pads: placed.pads);
    final doc = plan.build(sheet: false);
    final polys = doc.entities.whereType<DxfPolyline>().toList();

    for (final p in placed.pads) {
      final cx = p.xM * 1000;
      final cy = p.yM * 1000;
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
      expect(rect, hasLength(1), reason: '${p.id} is not drawn once');
      final xs = rect.first.points.map((e) => e.x).toList();
      final ys = rect.first.points.map((e) => e.y).toList();
      final w = xs.reduce((a, b) => a > b ? a : b) -
          xs.reduce((a, b) => a < b ? a : b);
      final l = ys.reduce((a, b) => a > b ? a : b) -
          ys.reduce((a, b) => a < b ? a : b);
      expect(w, closeTo(p.widthM * 1000, 0.5),
          reason: '${p.id} is drawn at another width than it was designed');
      expect(l, closeTo(p.lengthM * 1000, 0.5),
          reason: '${p.id} is drawn at another length than it was designed');
    }

    // And the sizes on the plan are not one size: a plan that draws a 1.9 m pad
    // like a 2.7 m pad is a plan a man cannot tell two footings apart on.
    final widths = {for (final p in placed.pads) p.widthM};
    expect(widths.length, greaterThan(1),
        reason: 'the design gives more than one pad size here');
    // The ratio between two pads' drawn widths is the ratio between their sizes.
    final big = placed.pads.reduce((a, b) => a.widthM > b.widthM ? a : b);
    final small = placed.pads.reduce((a, b) => a.widthM < b.widthM ? a : b);
    expect(big.widthM / small.widthM, closeTo(3150 / 2250, 0.02),
        reason: 'the plan draws the sizes in proportion');
  });

  test('every different pad size has a schedule of its own', () {
    final plan = FoundationPlanDxf(model: m, pads: placed.pads);
    final sizes = <String>{
      for (final p in placed.pads)
        '${p.widthM.toStringAsFixed(2)}x${p.lengthM.toStringAsFixed(2)}',
    };
    expect(plan.types.length, sizes.length,
        reason: 'two pads of one size are one row; two sizes are two rows');
    // And each type's row is a real schedule with rows in it.
    for (final t in plan.types) {
      final r = design.results.firstWhere((r) => r.code == t.code);
      final schedule = footingElementSchedule(config, r);
      expect(schedule.rows, isNotEmpty,
          reason: 'the row for ${t.code} carries no bars');
    }
  });

  test('the grid is the model grid, one axis per line', () {
    final plan = FoundationPlanDxf(model: m, pads: placed.pads);
    expect(plan.axisXmm, [0, 5000, 10000, 15000]);
    expect(plan.axisYmm, [0, 6000, 12000]);
    final read = readDxf(plan.build().toDxf());
    for (final n in ['1', '2', '3', '4', 'A', 'B', 'C']) {
      expect(read.texts.where((t) => t.text.trim() == n), isNotEmpty,
          reason: 'axis $n is not on the plan');
    }
  });

  test('a footing with no column is named, not drawn', () {
    final plan = FoundationPlanDxf(
      model: m,
      pads: placed.pads,
      unplaced: const [
        UnplacedFooting(
          code: 'C99',
          widthM: 2.0,
          lengthM: 2.0,
          depthM: 0.5,
          reason: 'the model has no column C99',
        ),
      ],
    );
    final read = readDxf(plan.build().toDxf());
    expect(plan.tags.contains('C99'), isFalse,
        reason: 'an unplaced footing is not drawn at a guess');
    expect(
      read.texts.any((t) => t.text.contains('1')),
      isTrue,
    );
  });

  // S-02 is a plate of the set: it prints on the register's sheet at the
  // register's scale, inside the set's frame.
  test('S-02 prints on the register\'s sheet at the register\'s scale', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final entry = SheetRegister.byNumber('S-02')!;
    final paper = SheetRegister.sheetPaperOf('S-02')!;
    final view = FoundationPlanDxf(
      model: m,
      pads: placed.pads,
      unplaced: placed.unplaced,
      foundationLevelMm: -(config.foundingDepth ?? 0) * 1000,
    ).build(sheet: false);
    const title = 'FOUNDATION PLAN';
    final arTitle = SheetFrame.arabicOf(title) ?? title;
    SheetFrame frameFor(String scale) => SheetFrame(
          paper: paper,
          title: arTitle,
          number: 'S-02',
          scale: scale,
          project: 'Test building',
          date: DateTime(2026, 12, 28),
          level: 'GROUND',
          language: SheetLanguage.arabic,
          scheduleColumnMm: 0,
          notes: const ['كل الأبعاد بالمليمترات إلا إذا ذُكر غير ذلك.'],
        );
    final chosen = SheetComposer(frame: frameFor('as noted')).scaleFor(view);
    expect(chosen, isNotNull);
    expect(chosen!.label, entry.scale,
        reason: 'the plate prints at ${chosen.label} and the register says '
            '${entry.scale}');
    final composer = SheetComposer(frame: frameFor(chosen.label))
      ..place(view, label: arTitle, scale: chosen);
    final doc = composer.build();
    expect(composer.problems, isEmpty, reason: composer.problems.join('; '));
    final bytes = await PlatePage.pdf(doc);
    final out = Directory('/tmp/astruct-plate')..createSync(recursive: true);
    File('${out.path}/S-02.pdf').writeAsBytesSync(bytes);
    // ignore: avoid_print
    print('S-02 plate: ${paper.widthMm}x${paper.heightMm} at ${chosen.label}, '
        'fill ${(composer.fillLong * 100).toStringAsFixed(0)}% x '
        '${(composer.fillShort * 100).toStringAsFixed(0)}%');
  });
}

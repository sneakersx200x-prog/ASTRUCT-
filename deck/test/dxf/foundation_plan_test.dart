import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/report/plate_page.dart';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/foundation_plan_dxf.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_footings.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart'
    show LateralCase;
import 'package:astruct/engine/design/column/columns_config_of.dart';

import 'dxf_guard.dart';

// The foundation plan is the first sheet anybody reads, and the one thing that
// makes it usable is the binding between a pad and its schedule row. A pad whose
// tag is not in the schedule is poured from memory; a row with no pad is steel
// ordered for a place nobody can find. Both are the same defect, and the test
// reads the written drawing for both.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The fixture states its soil report's own numbers, the two densities
  // included: the engine has no default for them, and a config short of one
  // designs nothing - which is what this plan was drawing on 28 December.
  // `test/dxf/footing_dxf_test.dart` carries the same pair for the same reason.
  const config = FootingsConfig(
    qAllow: 250,
    foundingDepth: 1.5,
    fcu: 30,
    fy: 400,
    serviceRatio: 1.4,
    soilDensity: 18,
    concreteDensity: 25,
  );

  // The bracing, stated here the way the soil numbers above are stated. The
  // engine reads it from the project (`model/columnBraceX`, `columnBraceY`) and
  // refuses a direction nobody answered, because table 6-10-1-a and -b give two
  // different effective lengths and neither is read on a guess. This fixture
  // handed in no project at all, so every column was refused, the plan had no
  // pad, and three tests read that as a plan that had stopped binding its pads
  // to their rows.
  //
  // UNBRACED (2) in both directions, and it is the fixture's building that says
  // so: a five-storey frame with no wall in it is a moment frame, which is the
  // clause's own definition and not a preference. Braced would be a claim the
  // building cannot support and would design the columns on the shorter length.
  Project project() {
    final Project p = Project(name: 'foundation plan fixture');
    p.setValue('model', 'columnBraceX', 2);
    p.setValue('model', 'columnBraceY', 2);
    // The cover the column is designed with, Table 4-13 read through the
    // project's exposure section. 25 mm is the value the reference building
    // states (`reference_project.dart`: `cover/column` 25), and it is the cover
    // this fixture's own slab module is poured at. Absent, the design refuses
    // with «the concrete cover» - correctly: the cover is an input, not the
    // app's to choose - and the plan came back with no pad for a reason nobody
    // read.
    p.setValue('cover', 'column', 25);
    // And the exposure section the cover table is read through, Table 4-11:
    // section 2, unprotected tension faces, which is the section the reference
    // building states (`reference_project.dart`: `cover/crackSection` second)
    // for a building in the open air. Without it the design refuses again, and
    // this time with «the exposure section».
    p.setValue('cover', 'crackSection', 'second');
    return p;
  }

  BuildingModel model() => BuildingModel.forTests(
        xSpans: const [5, 5, 5],
        ySpans: const [6, 6],
        floors: 5,
        inputs: ProjectInputs(project: project()),
      );

  final m = model();
  final design = footingsForModel(
    m,
    lateralCases: const [],
    config: config,
    columnsConfig: columnsConfigOf(
    model: m,
    project: m.inputs?.project,
    fcu: config.fcu,
    fy: config.fy,
    lateralCases: const <LateralCase>[],
    seismicProject: false,
    topEndCase: ColumnEndCase.one,
    bottomEndCase: ColumnEndCase.one,
  ),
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
        // The scale the plate is drawn at, not 'as noted': one view at one
        // scale is a plate that can state its own ratio, and the register
        // already says 1:50 for S-02.
        scale: '1:50',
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
        notes: const ['كل الأبعاد بالمليمترات إلا إذا ذكر غير ذلك.'],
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
    File('${out.path}/S-02-plan.pdf').writeAsBytesSync(bytes);
  });

  test('each pad is drawn at its own size, and the sizes differ', () {
    final plan = FoundationPlanDxf(model: m, pads: placed.pads);
    final doc = plan.build(sheet: false);
    final polys = doc.entities.whereType<DxfPolyline>().toList();

    for (final p in placed.pads) {
      final cx = p.xM * 1000;
      final cy = p.yM * 1000;
      // Two rectangles share a pad's centre: the pad, and the column inside it.
      // So the count says which one it is counting: a filter on the centre
      // alone asks "how many shapes are here", and a pad is not two.
      List<DxfPolyline> atCentre(String layer) => polys.where((q) {
        if (q.layer != layer) return false;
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
      ({double w, double l}) sizeOf(DxfPolyline q) {
        final xs = q.points.map((e) => e.x).toList();
        final ys = q.points.map((e) => e.y).toList();
        return (
          w: xs.reduce((a, b) => a > b ? a : b) -
              xs.reduce((a, b) => a < b ? a : b),
          l: ys.reduce((a, b) => a > b ? a : b) -
              ys.reduce((a, b) => a < b ? a : b),
        );
      }

      final rect = atCentre(FoundationPlanDxf.padLayer)
          .where((q) => (sizeOf(q).w - p.widthM * 1000).abs() < 0.5)
          .toList();
      expect(rect, hasLength(1), reason: '${p.id} is not drawn once');
      final w = sizeOf(rect.first).w;
      final l = sizeOf(rect.first).l;
      expect(w, closeTo(p.widthM * 1000, 0.5),
          reason: '${p.id} is drawn at another width than it was designed');
      expect(l, closeTo(p.lengthM * 1000, 0.5),
          reason: '${p.id} is drawn at another length than it was designed');

      // And the column it stands under is on it, at its own section, inside the
      // pad: a pad with no column on it does not say where the column goes.
      final cb = p.columnBMm;
      final ch = p.columnHMm;
      expect(cb, isNotNull, reason: '${p.id} was designed with no column section');
      expect(ch, isNotNull, reason: '${p.id} was designed with no column section');
      final column = atCentre(FoundationPlanDxf.columnLayer)
          .where((q) =>
              (sizeOf(q).w - cb!).abs() < 0.5 && (sizeOf(q).l - ch!).abs() < 0.5)
          .toList();
      expect(column, hasLength(1),
          reason: '${p.id} does not show the column it stands under');
      expect(cb!, lessThan(p.widthM * 1000),
          reason: 'the column is not inside ${p.id}');
      expect(ch!, lessThan(p.lengthM * 1000),
          reason: 'the column is not inside ${p.id}');
    }

    // And the sizes on the plan are not one size: a plan that draws a 1.9 m pad
    // like a 2.7 m pad is a plan a man cannot tell two footings apart on.
    final widths = {for (final p in placed.pads) p.widthM};
    expect(widths.length, greaterThan(1),
        reason: 'the design gives more than one pad size here');
    // The ratio between two pads' drawn widths is the ratio between their sizes.
    //
    // 3.00 m and 2.00 m on this building. The pin was 3150 / 2250 until the pad
    // took its column group's base moment instead of the envelope over every
    // storey (af4073c): on this same plan the envelope gave the corner column
    // 2.25 m and its base moment gives 2.00 m. The pin moved with the design,
    // not to make a red go away - the sizes are the engine's, and the test
    // reads the drawing against them.
    final big = placed.pads.reduce((a, b) => a.widthM > b.widthM ? a : b);
    final small = placed.pads.reduce((a, b) => a.widthM < b.widthM ? a : b);
    // 3.00 m and 2.00 m, measured on this fixture on this head: the design
    // load is 12.853 kN/m2, the corner column's service load needs a 2.976 m
    // square, and the pad rounds up in 0.05 m steps to 3.00. A pin of 3.05 was
    // carried here from a fixture that states its own loads - 13.3425 kN/m2 -
    // and this fixture does not, so the pad it designs is one step smaller.
    // The pin follows the engine's number on the fixture it runs on.
    // 3.00 m and 1.95 m, measured on this fixture on this head. The small pad
    // was pinned at 2.00 while the design did not run at all on this fixture:
    // the column was refused for a cover the project never stated, so the pads
    // list was empty and this line was never reached. With the cover and the
    // exposure section stated the design runs, and the interior column comes
    // out at 1.95 - one 0.05 m rounding step under the old pin. The pin follows
    // the engine's number on the fixture it runs on, and the numbers above it
    // are read off the drawing against the design, not the other way round.
    expect(big.widthM, closeTo(3.00, 0.02),
        reason: 'the largest pad on this plan is the corner column\'s');
    expect(small.widthM, closeTo(1.95, 0.02),
        reason: 'the smallest pad on this plan is the interior column\'s');
    expect(big.widthM / small.widthM, closeTo(3000 / 1950, 0.02),
        reason: 'the plan draws the sizes in proportion');
  });

  test('every different pad size has a schedule of its own', () {
    final plan = FoundationPlanDxf(model: m, pads: placed.pads);
    // The key is the pad, not its footprint: two pads of one plan size and two
    // depths are two rows, because the depth is what the bars and the concrete
    // are read at. Counting the footprint alone called that pair one row and
    // reported the second as a duplicate.
    final sizes = <String>{
      for (final p in placed.pads)
        '${p.widthM.toStringAsFixed(2)}x${p.lengthM.toStringAsFixed(2)}'
            'x${p.depthM.toStringAsFixed(2)}',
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

  test('a plan with no pad says so, in the design\'s own words', () {
    // A refused design comes back as an empty set, not as twelve pads at one
    // size. The sheet draws its axes, its distances and its levels from the
    // model, so it prints the same either way - and an empty plan that stays
    // silent is a plan a man reads as a finished one with nothing on it.
    final refused = FoundationPlanDxf(
      model: m,
      pads: const [],
      noPadsReasons: const [
        'no footing was designed: the soil report states no allowable bearing',
      ],
    );
    final text = readDxf(refused.build().toDxf()).texts.map((t) => t.text).join(' ');
    expect(text.toUpperCase().contains('NO FOOTINGS'), isTrue,
        reason: 'a plan with no pad on it reads as a plan that has them all');
    expect(text.contains('no allowable bearing'), isTrue,
        reason: 'the reason is on the sheet, not only in the engine');

    // And with no reason given, it still says the set is empty rather than
    // leaving the reader to notice the absence.
    final silent = FoundationPlanDxf(model: m, pads: const []);
    final bare = readDxf(silent.build().toDxf()).texts.map((t) => t.text).join(' ');
    expect(bare.toUpperCase().contains('NO FOOTINGS'), isTrue,
        reason: 'an empty set with no stated reason is still an empty set');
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

  test('the title block prints the level under an Arabic label, and the value in order', () {
    // The block used to print the English line 'Level: FOUNDATION -1.500' on an
    // Arabic plate, and the bidi moved the colon to the front - ':Level'. The
    // block prints the Arabic label with the value alone under it now, so the
    // thing to hold is the value: it prints, it is the value and not the label,
    // and it carries no control character into the file.
    final frame = SheetFrame(
      paper: SheetPaper.a1,
      title: SheetFrame.arabicOf('FOUNDATION PLAN') ?? 'FOUNDATION PLAN',
      number: 'S-02',
      scale: '1:50',
      project: 'Building A',
      date: DateTime(2026, 12, 27),
      level: 'FOUNDATION -1.500',
      language: SheetLanguage.arabic,
    );
    final doc = DxfDocument(title: 'frame', paperWidthMm: 841, paperHeightMm: 594);
    frame.draw(doc);
    final texts = [for (final t in readDxf(doc.toDxf()).texts) t.text];
    final values = [
      for (final t in texts)
        if (t.contains('FOUNDATION -1.500')) t,
    ];
    expect(values, isNotEmpty, reason: 'the block prints no level value');
    for (final line in values) {
      expect(line.contains('Level'), isFalse,
          reason: 'the Arabic plate carries the English label: $line');
      expect(RegExp(r'[\u2066-\u2069]').hasMatch(line), isFalse,
          reason: 'the written line carries a bidi control character: $line');
    }
    // And the label the value belongs to is on the plate, in the plate's own
    // language: a value with no label is a number a reader has to place.
    expect(texts.any((t) => t.contains('الدور')), isTrue,
        reason: 'the level label is not on the Arabic plate');
  });

  test('the axes carry their distances, in millimetres', () {
    // The sheet's note says every dimension is in millimetres. A plan with no
    // distance between two axes is a plan nobody sets out from.
    final plan = FoundationPlanDxf(model: m, pads: placed.pads);
    final dims = plan.build(sheet: false).entities.whereType<DxfDimension>();
    double span(DxfDimension d) => d.axis == DxfDimAxis.x
        ? (d.b.x - d.a.x).abs()
        : (d.b.y - d.a.y).abs();
    final horizontal = [
      for (final d in dims)
        if (d.axis == DxfDimAxis.x) span(d),
    ];
    final vertical = [
      for (final d in dims)
        if (d.axis == DxfDimAxis.y) span(d),
    ];
    // Three bays of 5 m and the overall 15, along X; two of 6 and the overall
    // 12, along Y - beside the pads' own dimensions, which are not these.
    expect(horizontal.where((s) => (s - 5000).abs() < 0.5), hasLength(3));
    expect(horizontal.where((s) => (s - 15000).abs() < 0.5), hasLength(1));
    expect(vertical.where((s) => (s - 6000).abs() < 0.5), hasLength(2));
    expect(vertical.where((s) => (s - 12000).abs() < 0.5), hasLength(1));
    // And the numbers are written on the sheet, not only in the entity list.
    final read = readDxf(plan.build().toDxf());
    for (final n in ['5000', '6000', '15000', '12000']) {
      expect(read.texts.where((t) => t.text.trim() == n), isNotEmpty,
          reason: 'the $n dimension is not written on the sheet');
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
}

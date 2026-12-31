import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

import 'package:astruct/dxf/combined_footing_dxf.dart';
import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/pile_cap_dxf.dart';
import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/stair_dxf.dart';
import 'package:astruct/dxf/wall_dxf.dart';
import 'package:astruct/engine/design/foundation/combined_footing_engine.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';

import '../engine/stair_project_test_support.dart';

// The plates of the set, written to files. It is not enough that the composer
// draws one: each plate has to be a DXF another program opens, with its own
// drawing, its own schedule and a title block that states the scale the view is
// actually drawn at.
void main() {
  final out = Directory('/tmp/astruct-dxf/plate');
  if (!out.existsSync()) out.createSync(recursive: true);

  /// One plate: the drawing, its schedule, and the scale the composer draws it
  /// at stamped on the block before the plate is drawn.
  DxfDocument plate({
    required String number,
    required String title,
    required String level,
    required DxfDocument view,
    required String label,
    required ElementSchedule schedule,
    required List<String> notes,
    DxfDocument? panel,
    // The Arabic twin is built by the same writer with the language handed in:
    // a plate in Arabic is made of Arabic documents, not of English ones with
    // Arabic captions around them.
    DxfDocument? viewAr,
    DxfDocument? panelAr,
    bool refused = false,
    // A plate that states its own gaps is published, not withheld: the owner's
    // rule, a plate missing from the set is worse than one that says what it
    // does not have.
    bool publishWithGaps = false,
    // The paper and the scale the set prints at. Left null, each drawing picks
    // the paper that prints it largest and the scale that paper allows; a set
    // printed on one size hands both in.
    SheetPaper? paperOn,
    SheetScale? scaleAt,
  }) {
    // The paper the drawing wants: the one that prints it largest. A set is
    // printed on one size in practice; this is the per-drawing answer, and the
    // cost of one size for all four is in the report.
    final paper = paperOn ?? SheetComposer.paperFor(view, notes: notes);
    final probe = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: title,
        number: number,
        scale: 'as noted',
        project: 'Building A',
        date: DateTime(2026, 12, 27),
        level: level,
        notes: notes,
      ),
    );
    final scale = scaleAt ?? probe.scaleFor(view);
    expect(scale, isNotNull, reason: '$number: the view fits no standard scale');

    // The sheet is drawn in the sheet's own units, so the drawing inside it is
    // 1:1 and its dimensions measure what they print.
    final composer = SheetComposer(
      frame: SheetFrame(
        paper: paper,
        title: title,
        number: number,
        scale: scale!.label,
        project: 'Building A',
        date: DateTime(2026, 12, 27),
        level: level,
        notes: notes,
        unitsPerMm: scale.denominator,
      ),
      publishWithGaps: publishWithGaps,
    )..place(view, label: label, scale: scale);
    composer.schedule(schedule);
    if (panel != null) composer.panel(panel);

    final doc = composer.build();

    // The paper the site gets, in Arabic, written beside the DXF so the layout
    // can be looked at. It is never the delivered DXF: AutoCAD breaks the
    // Arabic encoding, so the file of record stays English and this one is a
    // preview of the printed sheet.
    if (!refused) {
      final preview = Directory('/tmp/astruct-dxf/preview')
        ..createSync(recursive: true);
      final ar = SheetComposer(
        frame: SheetFrame(
          paper: paper,
          title: title,
          number: number,
          scale: scale.label,
          project: 'Building A',
          date: DateTime(2026, 12, 27),
          level: level,
          notes: [
            for (final n in notes) SheetFrame.arabicOf(n) ?? n,
          ],
          unitsPerMm: scale.denominator,
          language: SheetLanguage.arabic,
        ),
        publishWithGaps: publishWithGaps,
      )..place(viewAr ?? view, label: label, scale: scale);
      ar.schedule(schedule);
      if (panelAr != null) ar.panel(panelAr);
      if (panel != null && panelAr == null) ar.panel(panel);
      File('${preview.path}/$number-ar.dxf')
          .writeAsStringSync(ar.build().toDxf());
    }
    if (refused) {
      // The element's design has not given every row a number yet, so the plate
      // is written for the record and is not a plate of the set.
      expect(composer.problems.join('; '), contains('carry no number'),
          reason: '$number should be refused until its steel is settled');
      return doc;
    }
    expect(composer.problems, isEmpty,
        reason: '$number: ${composer.problems.join('; ')}');
    // The drawing has to be worth reading: it fills the cell it was given, and
    // the next standard scale up does not fit - which is what makes this the
    // largest scale there is for it.
    expect(composer.fillLong, greaterThan(0.70),
        reason: '$number: the drawing fills only '
            '${(composer.fillLong * 100).round()}% of the cell across');
    expect(composer.fillShort, greaterThan(0.40),
        reason: '$number: the drawing fills only '
            '${(composer.fillShort * 100).round()}% of the cell down');

    // And this is the largest scale the drawing has on this paper: the next one
    // up the ladder does not fit. A plate at 1:100 whose drawing would fit at
    // 1:50 is a plate somebody chose the scale of by hand.
    final finer = SheetScale.values
        .where((x) => x.denominator < scale.denominator)
        .fold<SheetScale?>(null, (a, b) => b);
    if (finer != null) {
      final e = view.extent;
      final a = composer.frame.drawingArea;
      // The cell in paper millimetres: the frame draws it in the sheet's own
      // units, so the label and the gap come off in those units and the rest is
      // divided back.
      final u = composer.frame.unitsPerMm;
      final cellW = (a.right - a.left) / u;
      final cellH =
          (a.top - a.bottom - composer.frame.u(composer.labelBlockMm)) / u;
      final fits = (e.maxX - e.minX) / finer.denominator <= cellW &&
          (e.maxY - e.minY) / finer.denominator <= cellH;
      expect(fits, isFalse,
          reason: '$number is drawn at ${scale.label} but would fit at '
              '${finer.label}: the largest scale that fits is the one to use');
    }
    File('${out.path}/$number.dxf').writeAsStringSync(doc.toDxf());
    // ignore: avoid_print
    print('PLATE $number on ${paper.name} at ${scale.label}: fills '
        '${(composer.fillLong * 100).round()}% across, '
        '${(composer.fillShort * 100).round()}% down, '
        '${doc.paperWidthMm.round()}x${doc.paperHeightMm.round()} mm');
    return doc;
  }

  test('S-09 the stair plate', () {
    const base = StairInput(landingSupport: LandingSupport.beam, fcu: 30, fy: 400, coverMm: 20);
    const space = StairSpaceInput(openingLengthMm: 4000, openingWidthMm: 2800);
    final project = stairProjectAtStoreyHeightMm(3200);
    final solved = StairSpaceSolver.solve(space, project: project);
    final detail = StairDetailer.detail(
      spaceInput: space,
      base: base,
      space: solved,
    );
    final flight = detail.flights.firstWhere((f) => f.isWorst);

    plate(
      number: 'S-10',
      title: 'STAIR DETAILS',
      level: 'FLOOR +0.000',
      view: StairDxf(
        input: base,
        design: flight.design,
        projectName: 'Building A',
        date: DateTime(2026, 12, 27),
      ).build(sheet: false),
      viewAr: StairDxf(
        input: base,
        design: flight.design,
        projectName: 'Building A',
        date: DateTime(2026, 12, 27),
        language: SheetLanguage.arabic,
      ).build(sheet: false),
      label: 'STAIR ST1',
      schedule: stairElementSchedule(detail, space: space, base: base),
      notes: const [
        'All dimensions in millimetres unless stated otherwise.',
        'Concrete grade f_cu = 30 N/mm2, steel f_y = 400 N/mm2.',
        'Bar marks refer to the schedule on the right of this sheet.',
      ],
    );
  });

  test('S-05 the pile cap plate', () {
    const capInput = PileCapInput(
      exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20);
    final cap = PileCapDesign.tryFrom(capInput);
    expect(cap, isNotNull, reason: 'the cap has grades and an aggregate');
    final capResult = designPileCap(capInput);
    expect(capResult, isNotNull);
    plate(
      number: 'S-03B',
      title: 'PILE CAP DETAILS',
      level: 'FOUNDATION -1.500',
      view: PileCapDxf(
        design: cap!,
        name: 'PC1',
        projectName: 'Building A',
        date: DateTime(2026, 12, 27),
      ).build(sheet: false),
      label: 'PILE CAP PC1',
      // The set prints on one paper, and the two views stand side by side at
      // one scale: a plate read next to the wall plate on a thinner sheet and
      // a coarser scale is a plate a man has to check his scale rule for.
      paperOn: SheetPaper.a1,
      scaleAt: SheetScale.s1to20,
      schedule: pileCapElementSchedule(capInput, capResult!),
      // The cap's top mesh is counted by area and not by bar: the row has no
      // number until the engine gives it bars. The plate is drawn and states
      // that in the row's own place, because a plate missing from the set is
      // worse than one that says what it does not have.
      publishWithGaps: true,
      viewAr: PileCapDxf(
        design: cap,
        name: 'PC1',
        projectName: 'Building A',
        date: DateTime(2026, 12, 27),
        language: SheetLanguage.arabic,
      ).build(sheet: false),
      notes: const [
        'All dimensions in millimetres unless stated otherwise.',
        'Concrete grade f_cu = 30 N/mm2, steel f_y = 400 N/mm2.',
        'Piles are not drawn on this sheet: the pile layout is S-04.',
      ],
    );
  });

  test('S-06 the combined footing plate', () {
    final cf = CombinedFootingDesign.tryFrom(
      const CombinedFootingInput(eSoilKnm2: 20000, dead1Kn: null, dead2Kn: null, qAllKnm2: 200, fcu: 30, fy: 400),
    );
    expect(cf, isNotNull);
    plate(
      number: 'S-03A',
      title: 'COMBINED FOOTING DETAILS',
      level: 'FOUNDATION -1.500',
      view: CombinedFootingDxf(
        design: cf!,
        projectName: 'Building A',
        date: DateTime(2026, 12, 27),
      ).build(sheet: false),
      viewAr: CombinedFootingDxf(
        design: cf,
        projectName: 'Building A',
        date: DateTime(2026, 12, 27),
        language: SheetLanguage.arabic,
      ).build(sheet: false),
      label: 'COMBINED FOOTING CF1',
      schedule: combinedFootingElementSchedule(cf),
      notes: const [
        'All dimensions in millimetres unless stated otherwise.',
        'Concrete grade f_cu = 30 N/mm2, steel f_y = 400 N/mm2.',
        'The two columns are set out from the grid on {0}.',
      ],
    );
  });

  test('S-12 the wall plate', () {
    const wallInput = WallInput(
      id: 'W1',
      t: 200,
      length: 5000,
      height: 3200,
      qU: 40,
      rhoPct: 0.5,
      puKn: 500,
      k: 1.0,
      m1Knm: 10,
      m2Knm: 30,
      lf: 1.0,
    );
    const wallConfig = WallConfig(
      fcu: 30,
      fy: 400,
      fcd: 20,
      dc: 16,
      dcs: 8,
      ka: 1,
      cbd: 1,
      cover: 25,
    );
    final wall = designWall(wallInput, wallConfig);
    plate(
      number: 'S-11',
      title: 'WALL DETAILS',
      level: 'TYPICAL FLOOR',
      // The drawing without its numbers: the numbers are their own block, set
      // in the side column under the schedule.
      view: WallDxf(
        wall: wall,
        coverMm: wallConfig.cover,
        fcu: 30,
        fy: 400,
        projectName: 'Building A',
        date: DateTime(2026, 12, 27),
      ).build(sheet: false, numbers: false),
      panel: WallDxf(
        wall: wall,
        coverMm: wallConfig.cover,
        fcu: 30,
        fy: 400,
        projectName: 'Building A',
        date: DateTime(2026, 12, 27),
      ).numbersBlock(),
      label: 'WALL W1',
      viewAr: WallDxf(
        wall: wall,
        coverMm: wallConfig.cover,
        fcu: 30,
        fy: 400,
        projectName: 'Building A',
        date: DateTime(2026, 12, 27),
        language: SheetLanguage.arabic,
      ).build(sheet: false, numbers: false),
      panelAr: WallDxf(
        wall: wall,
        coverMm: wallConfig.cover,
        fcu: 30,
        fy: 400,
        projectName: 'Building A',
        date: DateTime(2026, 12, 27),
        language: SheetLanguage.arabic,
      ).numbersBlock(),
      schedule: wallElementSchedule(wall, fcu: 30, fy: 400),
      // The wall engine chooses its bars now (wall_bars.dart), so the plate is
      // a plate of the set: vertical and horizontal, both faces, at the engine's
      // own diameter and spacing.
      refused: false,
      notes: const [
        'All dimensions in millimetres unless stated otherwise.',
        'Concrete grade f_cu = 30 N/mm2, steel f_y = 400 N/mm2.',
        'Bar marks refer to the schedule on the right of this sheet.',
      ],
    );
  });
}

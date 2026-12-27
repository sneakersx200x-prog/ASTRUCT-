import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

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
  }) {
    final probe = SheetComposer(
      frame: SheetFrame(
        paper: SheetPaper.a3,
        title: title,
        number: number,
        scale: 'as noted',
        project: 'Building A',
        date: DateTime(2026, 12, 27),
        level: level,
        notes: notes,
      ),
    );
    final scale = probe.scaleFor(view);
    expect(scale, isNotNull, reason: '$number: the view fits no standard scale');

    // The sheet is drawn in the sheet's own units, so the drawing inside it is
    // 1:1 and its dimensions measure what they print.
    final composer = SheetComposer(
      frame: SheetFrame(
        paper: SheetPaper.a3,
        title: title,
        number: number,
        scale: scale!.label,
        project: 'Building A',
        date: DateTime(2026, 12, 27),
        level: level,
        notes: notes,
        unitsPerMm: scale.denominator,
      ),
    )..place(view, label: label, scale: scale);
    composer.schedule(schedule);

    final doc = composer.build();
    expect(composer.problems, isEmpty,
        reason: '$number: ${composer.problems.join('; ')}');
    File('${out.path}/$number.dxf').writeAsStringSync(doc.toDxf());
    return doc;
  }

  test('S-09 the stair plate', () {
    const base = StairInput(fcu: 30, fy: 400, coverMm: 20);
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
      number: 'S-09-stair',
      title: 'STAIR DETAILS',
      level: 'FLOOR +0.000',
      view: StairDxf(
        input: base,
        design: flight.design,
        projectName: 'Building A',
        date: DateTime(2026, 12, 27),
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
    const capInput = PileCapInput(fcu: 30, fy: 400, maxAggregateMm: 20);
    final cap = PileCapDesign.tryFrom(capInput);
    expect(cap, isNotNull, reason: 'the cap has grades and an aggregate');
    final capResult = designPileCap(capInput);
    expect(capResult, isNotNull);
    plate(
      number: 'S-05-pilecap',
      title: 'PILE CAP DETAILS',
      level: 'FOUNDATION -1.500',
      view: PileCapDxf(
        design: cap!,
        name: 'PC1',
        projectName: 'Building A',
        date: DateTime(2026, 12, 27),
      ).build(sheet: false),
      label: 'PILE CAP PC1',
      schedule: pileCapElementSchedule(capInput, capResult!),
      notes: const [
        'All dimensions in millimetres unless stated otherwise.',
        'Concrete grade f_cu = 30 N/mm2, steel f_y = 400 N/mm2.',
        'Piles are not drawn on this sheet: the pile layout is S-04.',
      ],
    );
  });

  test('S-06 the combined footing plate', () {
    final cf = CombinedFootingDesign.tryFrom(
      const CombinedFootingInput(qAllKnm2: 200, fcu: 30, fy: 400),
    );
    expect(cf, isNotNull);
    plate(
      number: 'S-06-combined-footing',
      title: 'COMBINED FOOTING DETAILS',
      level: 'FOUNDATION -1.500',
      view: CombinedFootingDxf(
        design: cf!,
        projectName: 'Building A',
        date: DateTime(2026, 12, 27),
      ).build(sheet: false),
      label: 'COMBINED FOOTING CF1',
      schedule: combinedFootingElementSchedule(cf),
      notes: const [
        'All dimensions in millimetres unless stated otherwise.',
        'Concrete grade f_cu = 30 N/mm2, steel f_y = 400 N/mm2.',
        'The two columns are set out from the grid on S-04.',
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
      number: 'S-12-wall',
      title: 'WALL DETAILS',
      level: 'TYPICAL FLOOR',
      view: WallDxf(
        wall: wall,
        projectName: 'Building A',
        date: DateTime(2026, 12, 27),
      ).build(sheet: false),
      label: 'WALL W1',
      schedule: wallElementSchedule(wall),
      notes: const [
        'All dimensions in millimetres unless stated otherwise.',
        'Concrete grade f_cu = 30 N/mm2, steel f_y = 400 N/mm2.',
        'Bar marks refer to the schedule on the right of this sheet.',
      ],
    );
  });
}

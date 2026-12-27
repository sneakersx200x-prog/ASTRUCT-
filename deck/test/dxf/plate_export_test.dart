import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/sheet_compose.dart';
import 'package:astruct/dxf/sheet_frame.dart';
import 'package:astruct/dxf/stair_dxf.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';

import '../engine/stair_project_test_support.dart';

// The first plate of the set, written to a file. It is not enough that the
// composer draws it: the plate has to be a DXF another program opens, so the
// file is written here and read back outside this code.
void main() {
  test('the stair plate is written to a file a reader can open', () {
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

    final composer = SheetComposer(
      frame: SheetFrame(
        paper: SheetPaper.a3,
        title: 'STAIR DETAILS',
        number: 'S-09',
        scale: '1:50',
        project: 'Building A',
        date: DateTime(2026, 12, 27),
        level: 'FLOOR +0.000',
        notes: const [
          'All dimensions in millimetres unless stated otherwise.',
          'Concrete grade f_cu = 30 N/mm2, steel f_y = 400 N/mm2.',
          'Bar marks refer to the schedule on the right of this sheet.',
        ],
      ),
    )..place(
        StairDxf(
          input: base,
          design: flight.design,
          projectName: 'Building A',
          date: DateTime(2026, 12, 27),
        ).build(sheet: false),
        label: 'STAIR ST1',
        scale: SheetScale.s1to50,
      );
    composer.schedule(stairElementSchedule(detail, space: space, base: base));

    final doc = composer.build();
    expect(composer.problems, isEmpty, reason: composer.problems.join('\n'));

    final out = Directory('/tmp/astruct-dxf/plate');
    if (!out.existsSync()) out.createSync(recursive: true);
    final dxf = doc.toDxf();
    File('${out.path}/S-09-stair.dxf').writeAsStringSync(dxf);
    expect(dxf.contains('STAIR ST1'), isTrue);
    expect(dxf.trimRight().endsWith('EOF'), isTrue);
  });
}

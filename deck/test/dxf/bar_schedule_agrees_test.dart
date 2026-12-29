import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

import 'package:astruct/dxf/stair_dxf.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/design/stair/stair_bars.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/design/foundation/combined_footing_engine.dart';
import 'package:astruct/dxf/combined_footing_dxf.dart';
import 'package:astruct/dxf/pile_cap_dxf.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';

import '../engine/stair_project_test_support.dart';

// The schedule has to say what the sheet says. A row whose arithmetic is right
// and whose number is not the one drawn is a row a man counts steel from twice:
// once off the drawing, once off the table, and the two do not meet.
//
// This is the first element of that check: the stair's main bar, on the sheet
// and in the schedule, from one design.
void main() {
  const base = StairInput(landingSupport: LandingSupport.beam, fcu: 30, fy: 400, coverMm: 20);
  const space = StairSpaceInput(openingLengthMm: 4000, openingWidthMm: 2800);
  final project = stairProjectAtStoreyHeightMm(3200);
  final solved = StairSpaceSolver.solve(space, project: project);
  final detail = StairDetailer.detail(
    spaceInput: space,
    base: base,
    space: solved,
  );

  test('the sheet and the schedule carry one main bar', () {
    expect(detail.flights, isNotEmpty, reason: 'the space has to fit');
    final flight = detail.flights.first;

    // What the sheet prints: the call the stair's own bars module made.
    final sheet = StairDxf(
      input: base,
      design: flight.design,
      projectName: 'Test project',
      date: DateTime(2026, 12, 27),
    ).build().toDxf();
    final call = StairBars.main(base, flight.design);
    expect(sheet, contains(call.call),
        reason: 'the sheet prints the call: ${call.call}');

    // What the schedule prints: the same bar, in its own row.
    final schedule = stairElementSchedule(detail, space: space, base: base);
    final mainRow = schedule.rows.firstWhere(
      (r) => r.role.toLowerCase().contains('main'),
      orElse: () => throw StateError(
        'no main row in ${schedule.rows.map((r) => r.role).toList()}',
      ),
    );
    expect(mainRow.diameterMm, call.diaMm,
        reason: 'the schedule diameter is the sheet diameter');
    expect(mainRow.spacingMm, call.spacingMm,
        reason: 'the schedule spacing is the sheet spacing');
    // The mark is the table's own: the element sheet prints the call, not a
    // bar mark, and the mark is what the plate puts beside both. What has to
    // agree here is the bar - and it does, on the two numbers a man counts.
    expect(mainRow.mark, isNotEmpty);
    expect(
      schedule.rows.where((r) => r.mark == mainRow.mark).length,
      1,
      reason: 'a mark that appears twice in one table is a bar counted twice',
    );
  });

  test('the combined footing table and its sheet state one transverse call', () {
    // The sheet prints a transverse bar and a spacing; the table used to say the
    // engine chose neither, so the drawing carried a call the table denied. One
    // of the two had to move, and the sheet was right: the shared helper turns
    // the engine's area into a bar that never provides less than it.
    final design = CombinedFootingDesign.tryFrom(
      const CombinedFootingInput(eSoilKnm2: 20000, dead1Kn: null, dead2Kn: null, qAllKnm2: 200, fcu: 30, fy: 400),
    )!;
    final sheet = CombinedFootingDxf(
      design: design,
      projectName: 'Test project',
      date: DateTime(2026, 12, 27),
    ).build().toDxf();
    final schedule = combinedFootingElementSchedule(design);
    final row = schedule.rows.firstWhere((r) => r.mark == 'CF1-R');

    expect(row.diameterMm, design.i.bottomBarMm);
    expect(
      sheet,
      contains(
        'TRANSVERSE: Ø${design.i.bottomBarMm.toStringAsFixed(0)} @ '
        '${row.spacingMm.toStringAsFixed(0)} c/c',
      ),
      reason: 'the sheet prints the spacing the table states',
    );

    // And the longitudinal row is the same call the sheet prints, read off the
    // sheet rather than rebuilt from the engine: a test that rebuilds the
    // expected string from the engine cannot see the two disagree, because it
    // would be comparing the engine with itself.
    final b = schedule.rows.firstWhere((r) => r.mark == 'CF1-B');
    expect(b.diameterMm, design.i.bottomBarMm);
    expect(b.count, design.barsLongitudinal);
    final line = RegExp(r'LONGITUDINAL: (\d+) Ø(\d+) @ (\d+) c/c')
        .firstMatch(sheet);
    expect(line, isNotNull, reason: 'the sheet states the longitudinal call');
    expect(int.parse(line!.group(1)!), b.count);
    expect(double.parse(line.group(2)!), b.diameterMm);
    expect(
      double.parse(line.group(3)!),
      closeTo(b.spacingMm, 0.5),
      reason: 'the pitch on the sheet is the pitch in the table',
    );
  });

  test('the pile cap table and its sheet state one bar', () {
    // The sheet prints BARS: 75 20 @ 68 from the cap's design. The table is
    // built from designPileCap, which wraps that same design and adds the crack
    // checks - so the two must carry one bar, and this is where that is held.
    const input = PileCapInput(
      exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20);
    final design = PileCapDesign.tryFrom(input)!;
    final result = designPileCap(input)!;

    final sheet = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime(2026, 12, 27),
    ).build().toDxf();
    final schedule = pileCapElementSchedule(input, result);
    final bottom = schedule.rows.firstWhere((r) => r.mark == 'PC1-B');

    expect(
      sheet,
      contains('BARS: ${design.barsX} Ø${input.bottomBarMm.toStringAsFixed(0)} '
          '@ ${design.spacingX.toStringAsFixed(0)}'),
    );
    expect(bottom.diameterMm, input.bottomBarMm);
    expect(bottom.spacingMm, design.spacingX);
    expect(bottom.count, design.barsX);
  });
}

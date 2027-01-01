// The clear spacing of cl. 7-3-3-1 is checked against the project's aggregate,
// and nothing else.
//
// The clause asks the gap between single bars to be the greater of the bar's
// own diameter and 1.5 times the nominal maximum aggregate, printed p.7-6. The
// app had a 20 mm aggregate written into the layout's signature and into the
// schedule's, so a project that states no aggregate was checked against the
// aggregate screen's own starting value - "a spacing checked against a 20 mm
// aggregate nobody entered is a check about another building", which is the
// sentence `clear_spacing.dart` was written around.
//
// What this measures: 1.5 D when the project states D, the bar's diameter when
// it states none, and a schedule row whose sentence says which of the two it
// applied. It does not measure whether 25 mm belongs in the rule: that is the
// app's own practice floor, it is not the clause, and no sentence here may
// attribute it to 7-3-3-1.
import 'package:astruct/engine/input/tools/bar_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  BeamBarLayout layout({double? aggregate}) => beamBarLayout(
        requiredMm2: 600,
        widthMm: 250,
        coverMm: 25,
        stirrupMm: 8,
        sheetMm: <double>[12],
        nominalMaxAggMm: aggregate,
      );

  test('the project states 20 mm: the gap is 1.5 D, 30 mm', () {
    final BeamBarLayout l = layout(aggregate: 20);
    expect(l.nominalMaxAggMm, 20);
    expect(l.requiredClearMm, closeTo(30, 1e-9),
        reason: 'the aggregate limb of 7-3-3-1 item ب, 1.5 x 20');
    expect(l.requiredClearMm, greaterThan(l.diameterMm));
  });

  test('the project states nothing: the gap is the app\'s 25 mm floor, and no '
      'aggregate is invented', () {
    final BeamBarLayout l = layout();
    expect(l.nominalMaxAggMm, 0,
        reason: 'zero is "not held", so the row can say so');
    // This used to expect the bar's own diameter, 12 mm. That is the clause's
    // limb with the aggregate term dropped, and it is BELOW the 25 mm the app
    // uses as its practice floor - so silence on the aggregate bought a
    // smaller gap than any stated aggregate, which is the wrong direction for
    // a missing input. A 12 mm gap between 12 mm bars is not a gap anyone
    // pours, and on a 250 x 750 line it packed the bars into one row the site
    // could not build, so the section search accepted a shallower beam.
    expect(l.requiredClearMm, closeTo(25, 1e-9),
        reason: 'max(phi, 25): the floor stands when the aggregate is not '
            'stated, and nothing here claims 7-3-3-1 says 25');
  });

  test('a 32 mm bar never takes a gap under its own diameter', () {
    final BeamBarLayout l = beamBarLayout(
      requiredMm2: 2400,
      widthMm: 400,
      coverMm: 40,
      stirrupMm: 10,
      sheetMm: <double>[32],
    );
    expect(l.requiredClearMm, closeTo(32, 1e-9));
    expect(l.nominalMaxAggMm, 0);
  });
}

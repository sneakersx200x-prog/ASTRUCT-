// The cap's two service rows need a service load, and the screen had no field
// for it: the rows printed "not computed" on a fully entered cap because the
// only load on the page was the ultimate one, and dividing it by a factor is a
// guess dressed as a number.
//
// By hand, 5000 kN on nine piles with no moment: 555.6 kN a pile against the
// 1500 kN allowable, so the capacity row is within its limit; and the least
// loaded pile is still in compression, so the uplift row is not applicable
// rather than a zero it invented.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/input/project/element_fields.dart';
import 'package:astruct/engine/input/text/language.dart';

PileCapInput _cap({double? psKn}) => PileCapInput(
  exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,
  fcu: 30,
  fy: 420,
  maxAggregateMm: 20,
  lengthMm: 5200,
  widthMm: 5200,
  thicknessMm: 1500,
  coverMm: 75,
  bottomBarMm: 20,
  columnXMm: 600,
  columnYMm: 600,
  columnCentreXMm: 1500,
  columnCentreYMm: 1500,
  puKn: 6000,
  psKn: psKn,
);

CapCheck _row(PileCapResult r, String name) =>
    r.checks.firstWhere((CapCheck c) => c.name == name);

void main() {
  tearDown(clearLanguageOverride);

  test('with no service load both service rows say what they are missing', () {
    final PileCapResult r = designPileCap(_cap())!;
    expect(_row(r, 'PILE CAPACITY').verdict, CapVerdict.notComputed);
    expect(_row(r, 'PILE IN UPLIFT').verdict, CapVerdict.notComputed);
    // The row names the field it is missing. The words come from the field, not
    // from this line: the label was 'Service axial load on the cap' until
    // d88cefd0 reworded it to 'Service load on the cap', and this assertion -
    // which pinned the old wording - has been red since 30 Dec for a reason
    // that is not a defect. A test that owns a copy of another file's string is
    // the same fault as a second writer, one level up.
    expect(_row(r, 'PILE CAPACITY').note, contains(kCapServiceLoadKN.label));
  });

  test('a service load makes the capacity row compute', () {
    final PileCapResult r = designPileCap(_cap(psKn: 5000))!;
    final CapCheck cap = _row(r, 'PILE CAPACITY');
    expect(cap.verdict, CapVerdict.withinLimit);
    expect(cap.demand, closeTo(5000 / 9, 1e-9));
    expect(cap.capacity, 1500);
    // The least loaded pile is in compression, so uplift is not a question on
    // this cap - and the row says so instead of printing a zero.
    expect(_row(r, 'PILE IN UPLIFT').verdict, CapVerdict.notApplicable);
  });

  test('a service load over the allowable fails, it does not pass quietly', () {
    final PileCapResult r = designPileCap(_cap(psKn: 20000))!;
    final CapCheck cap = _row(r, 'PILE CAPACITY');
    expect(cap.verdict, CapVerdict.overLimit);
    expect(cap.demand, closeTo(20000 / 9, 1e-9));
  });
}

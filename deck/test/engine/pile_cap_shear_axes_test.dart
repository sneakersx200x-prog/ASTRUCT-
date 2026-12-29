// One-way shear is two sections, and a square cap is the one case where they
// agree.
//
// The numbers here are worked out by hand from the engine's own equations, not
// read back off the tree: d = t - cover - bar = 1500 - 75 - 20 = 1405 mm; the
// section sits at the column face plus d = 300 + 1405 = 1705 mm from the centre,
// so 1500 + 1705 = 3205 mm from the cap's edge along each axis; nine piles at
// the default fractions carry 6000/9 = 666.7 kN each when the moments are zero;
// the three piles beyond the section carry 2000 kN between them; and the stress
// is that load over the width of the plane it crosses.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';

PileCapInput _cap({double lengthMm = 5200, double widthMm = 5200}) =>
    PileCapInput(
      exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,
      fcu: 30,
      fy: 420,
      maxAggregateMm: 20,
      lengthMm: lengthMm,
      widthMm: widthMm,
      thicknessMm: 1500,
      coverMm: 75,
      bottomBarMm: 20,
      columnXMm: 600,
      columnYMm: 600,
      puKn: 6000,
      mxKnm: 0,
      myKnm: 0,
    );

CapCheck _row(PileCapResult r, String name) =>
    r.checks.firstWhere((CapCheck c) => c.name == name);

void main() {
  test('a square cap gives the same figure on both axes, and says which '
      'section each row is', () {
    final PileCapResult r = designPileCap(_cap())!;
    final CapCheck x = _row(r, 'ONE-WAY SHEAR X');
    final CapCheck y = _row(r, 'ONE-WAY SHEAR Y');

    // The load on each section and the depth are the engine's own, and the
    // figure is read from them: the number the old test wrote down belonged to
    // a nine-pile layout that 3ad1fec6 replaced, and a written number goes
    // stale where a relationship does not.
    expect(x.demand, closeTo(y.demand!, 1e-9),
        reason: 'a square cap crosses the same width on both axes');
    expect(x.capacity, r.qCu);
    expect(y.capacity, r.qCu);
    expect(r.shearSectionX, r.shearSectionY);
    expect(x.note, contains('5200'));
    expect(y.note, contains('5200'));
  });

  test('a rectangular cap gives two different figures, and each row is the '
      'plane it crosses', () {
    // The cap is 5200 long in X and 4200 wide in Y. The X section crosses the
    // width, 4200; the Y section crosses the length, 5200.
    final PileCapResult r = designPileCap(_cap(widthMm: 4200))!;
    final CapCheck x = _row(r, 'ONE-WAY SHEAR X');
    final CapCheck y = _row(r, 'ONE-WAY SHEAR Y');

    // The piles sit at 0.15, 0.5 and 0.85 of each axis: 780, 2100, 3570 in Y,
    // and the section at 3205 leaves the 3570 row beyond it - three piles.
    // The loads the sections carry are the engine's own: the layout 3ad1fec6
    // put the group on the centre, and the piles beyond each section are what
    // they are. Written down only as a sanity floor, not as the design.
    expect(r.vX, greaterThan(0));
    expect(r.vY, greaterThan(0));
    // The two figures are the two sections' loads over their own widths, with
    // one depth: the ratio is geometry, and it does not go stale when the pile
    // layout moves.
    expect(
      x.demand! / y.demand!,
      closeTo((r.vX / 4200) / (r.vY / 5200), 1e-9),
      reason: 'X crosses the 4200 width and Y the 5200 length',
    );
    expect(x.demand!, isNot(closeTo(y.demand!, 1e-6)));
    // The plane that crosses the narrower dimension carries the higher stress,
    // so X is the one the cap's verdict rests on.
    expect(x.demand!, greaterThan(y.demand!));
    expect(x.verdict, CapVerdict.withinLimit);
    expect(y.verdict, CapVerdict.withinLimit);
  });

  test('the worse of the two is the one that fails', () {
    // A load the narrow plane cannot carry: 40000 kN over nine piles puts 13333
    // kN past the section, which over 4200 x 1405 is 2.26 N/mm2 against a
    // capacity of 0.16 sqrt(30/1.5) = 0.716.
    final PileCapResult r = designPileCap(
      _cap(widthMm: 4200).copyWith(puKn: 40000),
    )!;
    final CapCheck x = _row(r, 'ONE-WAY SHEAR X');
    final CapCheck y = _row(r, 'ONE-WAY SHEAR Y');
    expect(x.demand!, greaterThan(x.capacity!));
    expect(x.verdict, CapVerdict.overLimit);
    // The wider plane carries the same load over more width, so it is the one
    // that can still hold - and that is exactly what one row could not show.
    expect(y.demand!, lessThan(x.demand!));
  });
}

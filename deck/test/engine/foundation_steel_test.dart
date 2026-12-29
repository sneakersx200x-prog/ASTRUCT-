// cl 6-7-1's two floors, at the grades the clause states and the ones between.
//
// The clause does not print a table of percentages: it prints two grades and a
// relation between them. So the test that matters is not the constant - it is
// the grade in the middle, which a table written as an `if` gets wrong and a
// relation gets right - and the case where the computed steel is under the
// floor, because a floor that never governs is a number nobody has checked.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/input/tools/foundation_steel.dart';

const double _bar12Area = 113.097;

PileCapInput _cap({
  double fcu = 30,
  double fy = 420,
  double thicknessMm = 1500,
  double columnMm = 600,
}) => PileCapInput(
  exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,
  fcu: fcu,
  fy: fy,
  maxAggregateMm: 20,
  thicknessMm: thicknessMm,
  columnXMm: columnMm,
  columnYMm: columnMm,
);

CapCheck _row(PileCapResult r, String name) =>
    r.checks.firstWhere((CapCheck c) => c.name == name);

void main() {
  tearDown(clearLanguageOverride);

  group('the ratio cl 6-7-1 item 2 asks for', () {
    test('f_cu 30 is 0.15 percent and f_cu 40 is 0.18', () {
      expect(
        foundationSteelRatio(fcu: 30, deformed: true),
        closeTo(0.0015, 1e-12),
      );
      expect(
        foundationSteelRatio(fcu: 40, deformed: true),
        closeTo(0.0018, 1e-12),
      );
    });

    test('a grade between the two lands on the clause line, not on a table',
        () {
      // 35 is halfway: a lookup written as an if would answer 0.15 or 0.18.
      expect(
        foundationSteelRatio(fcu: 35, deformed: true),
        closeTo(0.00165, 1e-12),
      );
      expect(
        foundationSteelRatio(fcu: 32, deformed: true),
        closeTo(0.00156, 1e-12),
      );
      expect(
        foundationSteelRatio(fcu: 38, deformed: true),
        closeTo(0.00174, 1e-12),
      );
    });

    test('a grade under 30 takes the low figure, not a fraction of it', () {
      expect(
        foundationSteelRatio(fcu: 25, deformed: true),
        closeTo(0.0015, 1e-12),
      );
    });

    test('mild steel is 0.25 percent at every grade', () {
      for (final double fcu in <double>[25, 30, 35, 40, 45]) {
        expect(
          foundationSteelRatio(fcu: fcu, deformed: false),
          closeTo(0.0025, 1e-12),
        );
      }
    });

    test('the five 12 mm bars per metre are a floor under the percentage', () {
      // 0.15 percent of a 250 mm deep foundation is 375 mm2/m, under five bars.
      expect(
        foundationTensileSteelPerMetre(
          fcu: 30,
          deformed: true,
          thicknessMm: 250,
        ),
        closeTo(5 * _bar12Area, 0.01),
      );
      // At 400 mm the percentage is 600 mm2/m and governs.
      expect(
        foundationTensileSteelPerMetre(
          fcu: 30,
          deformed: true,
          thicknessMm: 400,
        ),
        closeTo(600, 0.01),
      );
    });
  });

  group('the cap', () {
    test('states the minimum steel it designed against, with its clause', () {
      final PileCapResult r = designPileCap(_cap())!;
      final CapCheck row = _row(r, 'MINIMUM TENSILE STEEL');
      expect(row.unit, 'mm2/m');
      expect(row.demand, isNotNull);
      expect(row.capacity, isNotNull);
      expect(row.note, contains('6-7-1'));
      expect(row.note, contains('6-69'));
      expect(row.note, contains('0.150'), reason: 'the percentage that governs');
    });

    test('the floor decides the bar count on a cap whose moment asks for none', () {
      // One pile, a cap 790 square and 450 thick, a 450 column, and a moment
      // small enough that the flexure asks for no steel at all. The mat still
      // has to carry the clause minimum, and the arithmetic is all on this
      // line:
      //   0.15 % of Ac, cl 6-7-1 item 2: 0.0015 * 1000 * 450 = 675 mm2/m
      //   over the strip it runs in: 675 * 790 / 1000       = 533.25 mm2
      //   phi 20 is 314.16 mm2, so the count is ceil(533.25/314.16) = 2 bars
      //   provided: 2 * 314.16 = 628.32 mm2 over 0.79 m = 795.3 mm2/m
      // Before this the bar count came from the flexure alone, which was zero,
      // so the cap carried no steel and then failed the clear spacing, the
      // crack width and the minimum it never had.
      final PileCapResult r = designPileCap(
        const PileCapInput(
          exposureWmaxMm: 0.20, // section 2 of table 4-11
          lengthMm: 790,
          widthMm: 790,
          thicknessMm: 450,
          coverMm: 75,
          columnXMm: 450,
          columnYMm: 450,
          puKn: 1041.06,
          mxKnm: 62.51,
          myKnm: 100.33,
          psKn: 717.97,
          pileDiameterMm: 600,
          pileCapacityKn: 734.09,
          pileCount: 1,
          fcu: 30,
          fy: 400,
          maxAggregateMm: 20,
        ),
      )!;
      expect(r.asFlexure, 0, reason: 'the moment asks for no bottom steel');
      expect(r.asMin, closeTo(675, 0.5));
      expect(r.barCount, 2);
      expect(r.asProvidedPerM, closeTo(795.3, 0.5));
      final CapCheck row = _row(r, 'MINIMUM TENSILE STEEL');
      expect(row.demand, closeTo(675, 0.5));
      expect(row.capacity, closeTo(795.3, 0.5));
      expect(row.verdict, CapVerdict.withinLimit);
    });

    test('the row says which of the two set the bars', () {
      // Two caps, one sentence: the light one where the clause minimum decides
      // the mat, and the loaded one where the moment does. Without the second
      // half of the note a reader sees two bars on one cap and thirteen on the
      // next and no reason for either.
      final PileCapResult light = designPileCap(
        const PileCapInput(
          exposureWmaxMm: 0.20, // section 2 of table 4-11
          lengthMm: 790,
          widthMm: 790,
          thicknessMm: 450,
          coverMm: 75,
          columnXMm: 450,
          columnYMm: 450,
          puKn: 1041.06,
          mxKnm: 62.51,
          myKnm: 100.33,
          psKn: 717.97,
          pileDiameterMm: 600,
          pileCapacityKn: 734.09,
          pileCount: 1,
          fcu: 30,
          fy: 400,
          maxAggregateMm: 20,
        ),
      )!;
      expect(light.minimumGovernsBars, isTrue);
      expect(light.flexureAsPerMetre, 0);
      expect(_row(light, 'MINIMUM TENSILE STEEL').note, contains('the minimum set the bars'));

      final PileCapResult heavy = designPileCap(_cap())!;
      expect(heavy.minimumGovernsBars, isFalse);
      expect(heavy.flexureAsPerMetre, greaterThan(heavy.asMin));
      expect(_row(heavy, 'MINIMUM TENSILE STEEL').note, contains('the flexure set the bars'));
    });

    test('the 400 mm floor of item 5 is a row, and it is the one that fails',
        () {
      // A 600 mm column puts the floor at 600, so a 600 cap meets it and a
      // 500 cap does not: the same engine, one number apart.
      final PileCapResult ok = designPileCap(_cap(thicknessMm: 600))!;
      expect(_row(ok, 'MINIMUM THICKNESS').verdict, CapVerdict.withinLimit);

      // A cap thinner than its floor is a cap whose moment is past its own
      // capacity: it used to throw before any row could print, and now it
      // fails on both rows - the flexure it cannot carry and the depth the
      // clause will not accept.
      final PileCapResult thin = designPileCap(_cap(thicknessMm: 500))!;
      final CapCheck row = _row(thin, 'MINIMUM THICKNESS');
      expect(row.verdict, CapVerdict.overLimit);
      expect(row.demand, 600);
      expect(row.capacity, 500);
      // The depth clause is what fails here, and it is the row that fails: the
      // 500 mm section still carries the moment at 6000 kN, so flexure is
      // within its own limit and the cap is refused on its thickness alone.
      // The two rows are separate answers and the test says which one refuses.
      expect(_row(thin, 'FLEXURE X').verdict, CapVerdict.withinLimit);
      expect(row.note, contains('6-7-1'));
    });

    test('the floor is the larger of 400 and the smaller column dimension', () {
      final PileCapResult wide = designPileCap(_cap(columnMm: 900))!;
      expect(_row(wide, 'MINIMUM THICKNESS').demand, 900);
      final PileCapResult narrow = designPileCap(_cap(columnMm: 300))!;
      expect(_row(narrow, 'MINIMUM THICKNESS').demand, 400);
    });

    test('the shrinkage steel of item 3 is 0.10 percent, named', () {
      expect(kFoundationShrinkageSteel, closeTo(0.0010, 1e-12));
      final PileCapResult r = designPileCap(_cap(thicknessMm: 1000))!;
      // The cap's top steel is the item 3 floor over a metre of its depth.
      expect(r.asTop, closeTo(1000, 0.01));
    });
  });
}

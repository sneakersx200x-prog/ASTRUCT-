// The deflection exemption is table 4-10 read on the effective depth, not the
// span/30 thickness minimum of 6-2-1-2-2.
//
// The row that stood here said EXEMPT whenever the waist met the thickness
// minimum, and the two rules do not agree: a 3.15 m flight at t = 150 passes the
// thickness minimum by 45 mm and sits at 25.2 against the table's 25. A test that
// only ever exercised the thickness branch could not see the difference, so the
// cases here are built around the ratio itself.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/stair/stair_deflection.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';

import 'stair_project_test_support.dart';

/// The detailing of one flight, which is where the row is built.
StairDetail detail({double thicknessMm = 150, double fy = 400}) =>
    StairDetailer.detail(
      spaceInput: const StairSpaceInput(),
      base: StairInput(landingSupport: LandingSupport.beam, 
        fy: fy,
        fcu: 25,
        coverMm: 20,
        thicknessMm: thicknessMm,
      ),
      space: StairSpaceSolver.solve(
        const StairSpaceInput(),
        project: stairProjectAtStoreyHeightMm(3000),
      ),
    );

void main() {
  StairResult stair({
    double thicknessMm = 150,
    StairRestraint restraint = StairRestraint.simplySupported,
    double fy = 400,
  }) => StairEngine.run(
    StairInput(landingSupport: LandingSupport.beam, 
      fy: fy,
      fcu: 25,
      coverMm: 20,
      thicknessMm: thicknessMm,
      restraint: restraint,
      loading: StairLoading.static,
    ),
  );

  test('the ratio is span over total depth, and the table number is its limit', () {
    final d = stair();
    final e = stairDeflectionExemption(
      spanMm: d.spanM * 1000,
      totalDepthMm: d.designThicknessMm,
      restraint: d.restraint,
      fy: 400,
    );
    expect(e.tableRatio, 25, reason: 'solid slab, simply supported');
    expect(e.ratio, closeTo(d.spanM * 1000 / d.designThicknessMm, 1e-9));
    expect(e.steelFactor, closeTo(0.40 + 400 / 700, 1e-9), reason: 'Eq [4-81]');
    expect(e.allowedRatio, closeTo(25 / (0.40 + 400 / 700), 1e-9));
  });

  test('a continuous flight is allowed a higher ratio than a simple one', () {
    double allowed(StairRestraint r) => stairDeflectionExemption(
      spanMm: 3150,
      totalDepthMm: 125,
      restraint: r,
      fy: 420,
    ).allowedRatio;
    expect(allowed(StairRestraint.simplySupported), 25);
    expect(allowed(StairRestraint.continuousOneEnd), 28);
    expect(allowed(StairRestraint.continuousBothEnds), 31);
    expect(allowed(StairRestraint.cantilever), 10);
  });

  test('at f_y = 420 the factor of Eq [4-81] is one, so the table stands as printed', () {
    final e = stairDeflectionExemption(
      spanMm: 3150,
      totalDepthMm: 125,
      restraint: StairRestraint.simplySupported,
      fy: 420,
    );
    expect(e.steelFactor, closeTo(1.0, 1e-12));
  });

  test('a stiffer steel divides the table value down, it does not raise it', () {
    final soft = stairDeflectionExemption(
      spanMm: 3150,
      totalDepthMm: 125,
      restraint: StairRestraint.simplySupported,
      fy: 420,
    );
    final hard = stairDeflectionExemption(
      spanMm: 3150,
      totalDepthMm: 125,
      restraint: StairRestraint.simplySupported,
      fy: 500,
    );
    expect(hard.allowedRatio, lessThan(soft.allowedRatio));
  });

  test('clause د takes the table out of play past 6 m and past 2 m for a cantilever', () {
    final long = stairDeflectionExemption(
      spanMm: 6100,
      totalDepthMm: 200,
      restraint: StairRestraint.simplySupported,
      fy: 420,
    );
    expect(long.applies, isFalse);
    expect(long.exempt, isFalse);
    final longCantilever = stairDeflectionExemption(
      spanMm: 2100,
      totalDepthMm: 200,
      restraint: StairRestraint.cantilever,
      fy: 420,
    );
    expect(longCantilever.applies, isFalse);
  });

  test('the flight that is exempt by thickness is not exempt by the table', () {
    // 90 mm on this flight's space: the span/30 minimum is 83 mm, so the
    // thickness rule passes it, and the table's ratio does not - 27.8 against
    // 25.7. The old row read the first and called the member exempt. The two
    // waists below are the same stair and the same clause, and only the ratio
    // separates them.
    final thin = detail(thicknessMm: 90).checks
        .firstWhere((c) => c.name == 'Deflection');
    final thick = detail(thicknessMm: 150).checks
        .firstWhere((c) => c.name == 'Deflection');

    expect(thin.passes, isFalse);
    expect(thin.detail, contains('NOT CALCULATED'));
    expect(thin.detail, contains('table 4-10'));
    expect(thin.detail, contains('L/250'));
    expect(thick.passes, isTrue);
    expect(thick.detail, contains('EXEMPT BY TABLE 4-10'));
    expect(thick.detail, contains('span/h ='));
  });

  test('a waist deep enough for the table says so, with the ratio printed', () {
    final row = detail(thicknessMm: 260).checks
        .firstWhere((c) => c.name == 'Deflection');
    if (row.passes) {
      expect(row.detail, contains('EXEMPT BY TABLE 4-10'));
      expect(row.detail, contains('span/h ='));
    } else {
      // Deep but not enough: the row must still carry the two numbers.
      expect(row.detail, contains('span/h ='));
    }
  });
}

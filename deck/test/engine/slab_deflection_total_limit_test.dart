// The L/250 of Eq 4-74 is a limit on the total, and the total includes the part
// added after the finishes.
//
// `totalOk` compared `deltaTotalMm` - the instantaneous dead-plus-live
// deflection alone - with that limit, and `line` printed the two together with
// no word about what the first one was. A 15.2 mm instantaneous deflection
// against a 20.0 mm total limit read as a pass, and the number the limit is
// actually on was never computed.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/slab_deflection.dart';

SlabPanelDeflectionInput _input() => const SlabPanelDeflectionInput(
  shortSpanMm: 5000,
  thicknessMm: 180,
  effectiveDepthMm: 150,
  fcu: 30,
  fy: 420,
  asProvidedMm2: 900,
  momentServiceKnm: 40,
  loadShare: 1,
  wDeadKnm2: 7,
  wLiveKnm2: 3,
  zeta: 2.0,
  muDash: 0,
  elasticFactor: 5 / 384,
  elasticFactorBasis: 'simply supported at both ends, 5/384',
);

void main() {
  test('without the after-finishes part the total is unknown, and not a pass', () {
    final d = slabPanelDeflection(_input())!;
    expect(d.deltaIncrementalMm, isNull);
    expect(
      d.totalOk,
      isFalse,
      reason: 'an unknown total does not pass the limit on the total',
    );
    expect(d.ok, isFalse);
    expect(d.line, contains('INSTANTANEOUS'));
    expect(d.line, contains('not known'));
  });

  test('with it, the sum is what the limit is compared with', () {
    final d = slabPanelDeflection(
      const SlabPanelDeflectionInput(
        shortSpanMm: 5000,
        thicknessMm: 180,
        effectiveDepthMm: 150,
        fcu: 30,
        fy: 420,
        asProvidedMm2: 900,
        momentServiceKnm: 40,
        loadShare: 1,
        wDeadKnm2: 7,
        wLiveKnm2: 3,
        zeta: 2.0,
        muDash: 0,
        elasticFactor: 5 / 384,
        elasticFactorBasis: 'simply supported at both ends, 5/384',
        sustainedLiveFraction: 0.3,
        zeta1: 2.0,
        zeta2: 1.0,
      ),
    )!;
    expect(d.deltaIncrementalMm, isNotNull);
    expect(d.longTermComputed, isTrue);
    expect(
      d.totalOk,
      (d.deltaTotalMm + d.deltaIncrementalMm!) <= d.limitTotalMm,
      reason: 'the limit is on the sum, not on the instantaneous part',
    );
    expect(d.line, contains('total'));
    expect(d.line, contains('after the finishes'));
  });
}

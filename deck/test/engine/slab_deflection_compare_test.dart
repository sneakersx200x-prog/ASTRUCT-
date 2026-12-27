// Slab deflection printed field by field. The fixture is not calibrated to a
// real panel - it is the same input handed to both engines, so it proves the
// two agree, not that the numbers are physical.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/slab_deflection.dart';

void main() {
  test('print deflections', () {
    for (final double t in <double>[120, 140, 160]) {
      for (final double m in <double>[20.0, 40.0, 60.0]) {
        final SlabPanelDeflection? d = slabPanelDeflection(
          SlabPanelDeflectionInput(
            shortSpanMm: 5000,
            thicknessMm: t,
            effectiveDepthMm: t - 26,
            fcu: 30,
            fy: 400,
            asProvidedMm2: 900,
            momentServiceKnm: m,
            wDeadKnm2: 7.0,
            wLiveKnm2: 5.0,
            zeta: 2.0,
            muDash: 0.0,
            elasticFactor: 1.0,
            elasticFactorBasis: 'test',
          ),
        );
        if (d == null) {
          // ignore: avoid_print
          print('DF $t $m null');
          continue;
        }
        // ignore: avoid_print
        print('DF $t $m total=${d.deltaTotalMm.toStringAsFixed(3)}/${d.limitTotalMm.toStringAsFixed(3)} '
            'live=${d.deltaLiveInstantMm.toStringAsFixed(3)}/${d.limitLiveInstantMm.toStringAsFixed(3)} '
            'I=${d.inertiaMm4.toStringAsFixed(0)} Icr=${d.crackedInertiaMm4.toStringAsFixed(0)} '
            'Mcr=${d.crackingMomentKnm.toStringAsFixed(2)} inc=${d.deltaIncrementalMm?.toStringAsFixed(3)} '
            'ok=${d.ok} notes=${d.notes.length}');
      }
    }
  });
}

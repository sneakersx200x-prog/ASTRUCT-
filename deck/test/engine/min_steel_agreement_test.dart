import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_engine.dart';
import 'package:astruct/engine/design/beam/panelled_math.dart';

/// The minimum steel of 4-2-1-2-4-ج is implemented twice: once for a beam and
/// once for a panelled beam, from the same clause. Two copies of one rule drift,
/// so this pins them to each other over a grid of grades and steel areas. It
/// checks agreement, not the clause — the clause itself is read on p.4-10.
void main() {
  test('the beam and the panelled beam read the same minimum', () {
    final disagreements = <String>[];
    for (final fcu in [20.0, 25.0, 30.0, 35.0, 40.0, 45.0]) {
      for (final fy in [240.0, 360.0, 420.0, 500.0]) {
        for (final asFlex in [0.0, 200.0, 600.0, 1200.0, 3000.0]) {
          final beam = beamAsMinMm2(
            widthMm: 250,
            effectiveDepthMm: 500,
            depthMm: 550,
            fcu: fcu,
            fy: fy,
            asFlexMm2: asFlex,
          );
          final panelled = panelledAsMinMm2(
            widthMm: 250,
            effectiveDepthMm: 500,
            depthMm: 550,
            fcu: fcu,
            fy: fy,
            asFlexMm2: asFlex,
          );
          if ((beam.mm2 - panelled.mm2).abs() > 0.5) {
            disagreements.add(
              'fcu $fcu fy $fy As $asFlex: beam ${beam.mm2.toStringAsFixed(1)} '
              'against panelled ${panelled.mm2.toStringAsFixed(1)}',
            );
          }
        }
      }
    }
    expect(disagreements, isEmpty, reason: disagreements.join('\n'));
  });
}

// The same beam, the same inputs, printed as numbers, so the two engines can be
// compared line by line instead of by opinion.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';

void main() {
  test('print one beam', () {
    final line = ContinuousBeam(const <BeamSpan>[
      BeamSpan(lengthM: 5, wKnm: 38.6),
      BeamSpan(lengthM: 5, wKnm: 38.6),
      BeamSpan(lengthM: 5, wKnm: 38.6),
    ]).solve();
    final d = designBeamLine(line, const BeamDesignInputs(fcu: 30, fy: 400));
    final parts = <String>[
      'depth=${d.depthMm}',
      'asPos=${d.asPosMm2.toStringAsFixed(1)}',
      'asNeg=${d.asNegMm2.toStringAsFixed(1)}',
      'asMin=${d.asMinMm2.toStringAsFixed(1)}',
      'mu=${d.muKNm.toStringAsFixed(1)}',
      'muLim=${d.muLimKNm.toStringAsFixed(1)}',
      'q=${d.qMPa.toStringAsFixed(3)}',
      'qUmax=${d.qUmaxMPa.toStringAsFixed(3)}',
      'stirrup=${d.stirrupSpacingMm}',
      'maxStirrup=${d.stirrupMaxSpacingMm}',
      'govKey=${d.governingKey}',
    ];
    // ignore: avoid_print
    print('CMP ${parts.join(" ")}');
    // ignore: avoid_print
    print('CMP gov=${d.governing}');
    // ignore: avoid_print
    print('CMP fire=${d.fireLine}');
  });

  test('print the same beam with no fcu', () {
    final line = ContinuousBeam(const <BeamSpan>[
      BeamSpan(lengthM: 5, wKnm: 38.6),
      BeamSpan(lengthM: 5, wKnm: 38.6),
      BeamSpan(lengthM: 5, wKnm: 38.6),
    ]).solve();
    final d = designBeamLine(line, const BeamDesignInputs(fcu: 0, fy: 400));
    // ignore: avoid_print
    print('CMP0 qUmax=${d.qUmaxMPa} govKey=${d.governingKey}');
    // ignore: avoid_print
    print('CMP0 gov=${d.governing}');
  });
}

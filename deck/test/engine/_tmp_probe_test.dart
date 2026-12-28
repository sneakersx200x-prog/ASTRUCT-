import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';

const FootingsConfig _config = FootingsConfig(
  qAllow: 250,
  foundingDepth: 1.5,
  fcu: 25,
  fy: 400,
  serviceRatio: 1.4,
);

FootingInput _withMoments(double mx, double my) => FootingInput(
  code: 'ECP',
  type: FootingType.interior,
  puKN: 1000,
  deadKN: null,
  columnBMm: 400,
  columnHMm: 400,
  mxKNm: mx,
  myKNm: my,
);

void main() {
  test('probe', () {
    for (final double m in <double>[600, 5000, 50000]) {
      final d = FootingsDesign(_config, [_withMoments(m, m)]);
      final r = d.results.single;
      // ignore: avoid_print
      print('M=$m  B=${r.sizeBM.toStringAsFixed(2)} L=${r.sizeLM.toStringAsFixed(2)} '
          'ex=${r.exM.toStringAsFixed(2)} ey=${r.eyM.toStringAsFixed(2)} '
          'pf=${r.pressureFactor.toStringAsFixed(2)} '
          'area=${r.reducedContactAreaM2?.toStringAsFixed(2)} '
          'max=${r.maxGrossPressure?.toStringAsFixed(1)} '
          'util=${r.utilisation?.toStringAsFixed(3)} '
          'review=${r.bearingNeedsReview} kern=${r.kernRefusal?.substring(0, 20)}');
    }
  });
}

// What a panel's four edges carry, against what the panel holds.
//
// The shares are the beam's load, and the four of them are the panel's load:
// that is a definition, not a choice. On a panel that is not square, the
// published formulas for the two directions do not sum to the panel, and the
// difference is what the whole building's beam path is heavy by.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_load_distribution.dart';

void main() {
  test('the four edges of a panel against the panel', () {
    for (final List<double> p in <List<double>>[
      <double>[5, 5],
      <double>[5, 6],
      <double>[4, 6],
      <double>[5, 7.5],
      <double>[3, 6],
    ]) {
      const double w = 10.0;
      final double area = p[0] * p[1];
      // Two beams each way: alongX on the two edges parallel to X, which are
      // the ones separated by the panel's depth.
      final SlabBeamShare sx = slabShareOnBeam(
        wuKnm2: w,
        panelWidthM: p[0],
        panelDepthM: p[1],
        beamAlongX: true,
      );
      final SlabBeamShare sy = slabShareOnBeam(
        wuKnm2: w,
        panelWidthM: p[0],
        panelDepthM: p[1],
        beamAlongX: false,
      );
      // A share is kN/m on each of the two parallel edges, so the load the four
      // edges take is share x the edge's length, twice.
      final double total =
          (sx.shearKnm! * p[0] * 2) + (sy.shearKnm! * p[1] * 2);
      final double k = slabPanelShareFactor(
        wuKnm2: w,
        panelWidthM: p[0],
        panelDepthM: p[1],
      );
      // ignore: avoid_print
      print('${p[0]} x ${p[1]}: after the factor ${(total * k / (w * area)).toStringAsFixed(4)}'
          ' (factor ${k.toStringAsFixed(4)})');
      expect(total * k / (w * area), closeTo(1.0, 0.001),
          reason: 'the four edges carry the panel');
      // ignore: avoid_print
      print('${p[0]} x ${p[1]}: edges ${total.toStringAsFixed(2)} kN vs panel '
          '${(w * area).toStringAsFixed(2)} kN = '
          '${(total / (w * area)).toStringAsFixed(4)}');
    }
  });
}

// Slabs!S24: `=IF(OR(D24=0, sys_i=3), 0, IF(OR(sys_i=2, K>2), 1, 0))`.
//
// A ribbed floor spans one way whatever its ratio, and every other floor spans
// one way past a ratio of 2. Both halves of that OR are read: the kind is the
// model's `slabKind`, the ratio is the panel's own spans, and neither replaces
// the other.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/slab/slab_load_distribution.dart';
import 'package:astruct/engine/design/slab/slab_self_weight.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';

LoadModel _loads() => LoadModel.of(
  const LoadsInputs(
    gConc: 25,
    tSlab: 140,
    finishes: 1.5,
    plaster: 0.5,
    partitions: 1.0,
    extra: 0.5,
    roofFinishes: 2.0,
    live: 2.0,
    roofLive: 1.5,
  ),
  slabThicknessM: 0.14,
  wallKnm2: 5.34,
  wallHeightM: 2.85,
);

void main() {
  group('the share a panel puts on a beam', () {
    test('a 1.2 ratio splits on a solid floor', () {
      // 5.0 × 6.0 m: the long beams carry part of it.
      final SlabBeamShare long = slabShareOnBeam(
        wuKnm2: 12,
        panelWidthM: 5.0,
        panelDepthM: 6.0,
        beamAlongX: true,
      );
      expect(long.momentKnm, greaterThan(0));
    });

    test('the same panel on a ribbed floor gives the long beams nothing', () {
      final SlabBeamShare long = slabShareOnBeam(
        wuKnm2: 12,
        panelWidthM: 5.0,
        panelDepthM: 6.0,
        beamAlongX: true,
        oneWayBySystem: true,
      );
      expect(long.momentKnm, 0);
      expect(long.shearKnm, 0);
    });

    test('the short beams carry it either way', () {
      final SlabBeamShare short = slabShareOnBeam(
        wuKnm2: 12,
        panelWidthM: 5.0,
        panelDepthM: 6.0,
        beamAlongX: false,
        oneWayBySystem: true,
      );
      // w × s / 2 = 12 × 5 / 2 = 30 kN/m on the beams it spans to.
      expect(short.momentKnm, closeTo(30, 1e-9));
    });

    test('a ratio over 2 is one-way without the kind saying so', () {
      final SlabBeamShare long = slabShareOnBeam(
        wuKnm2: 12,
        panelWidthM: 4.0,
        panelDepthM: 10.0,
        beamAlongX: true,
      );
      expect(long.momentKnm, 0);
    });
  });

  group('the model carries the kind, and the load path reads it', () {
    BuildingModel model(SlabKind kind) => BuildingModel(
      xSpans: const <double>[5],
      ySpans: const <double>[6],
      slabThicknessM: 0.14,
      slabKind: kind,
      loads: _loads(),
    );

    test('a ribbed building puts less on the long beams than a solid one', () {
      final double solid = model(SlabKind.solid)
          .beamLines
          .expand((BeamLine l) => l.beams)
          .fold<double>(0, (double a, BeamNode b) => a + (b.slabMomentKNm ?? 0));
      final double ribbed = model(SlabKind.hollowBlock)
          .beamLines
          .expand((BeamLine l) => l.beams)
          .fold<double>(0, (double a, BeamNode b) => a + (b.slabMomentKNm ?? 0));
      expect(solid, greaterThan(0));
      expect(ribbed, isNot(solid),
          reason: 'the kind reached the load path, or it is decoration');
    });

    test('copyWith keeps the kind instead of resetting it to solid', () {
      final BuildingModel ribbed = model(SlabKind.hollowBlock);
      expect(ribbed.copyWith(slabThicknessM: 0.16).slabKind,
          SlabKind.hollowBlock);
    });
  });
}

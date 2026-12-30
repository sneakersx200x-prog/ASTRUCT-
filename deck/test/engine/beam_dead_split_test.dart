// The dead part of a beam line's load: one floor, one answer.
//
// The live share was read as `1.6 L / slabLoadKNm`, where the numerator is an
// area load in kN/m2 and the denominator the span's share in kN/m. The quotient
// is not a fraction, and it made the same floor give a different dead load on
// every line: 0.0815 of the line load on X1's 5 m span against 0.035 on Y2's
// 6 m one. The dead a column is designed on is read off this split.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

BuildingModel _model() {
  final Project p = Project(name: 'dead split');
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 400);
  const double t = 0.14;
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    storeyHeightM: 3.2,
    storeyHeights: const <double>[3.2, 3.2, 3.2, 3.2, 3.2],
    columnSideM: 0.5,
    beamWidthM: 0.25,
    slabThicknessM: t,
    loads: LoadModel.of(
      const LoadsInputs(
        gConc: 25,
        tSlab: 140,
        finishes: 1.995,
        plaster: 0.4,
        partitions: 1.0,
        extra: 0.0,
        roofFinishes: 2.0,
        live: 2.0,
        roofLive: 2.0,
      ),
      slabThicknessM: t,
      wallKnm2: 11.024 / 2.96,
      wallHeightM: 2.96,
    ),
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

void main() {
  test('the live share of a line is the area load\'s own, on every line', () {
    final BuildingModel model = _model();
    // 1.6 x 2.0 / (1.4 x 6.895 + 1.6 x 2.0) = 0.249: the live part of the
    // design area load, and the only number the split may be made of.
    final double expected =
        model.loads.liveFactor * model.loads.liveKnm2! / model.designLoadKnm2!;
    expect(expected, closeTo(0.249, 0.002));

    final Map<String, double> fractions = <String, double>{};
    for (final line in model.beamLines) {
      final BeamLineDesign? d = designBeamLineWithLoads(model, line);
      if (d == null) continue;
      final double livePart = d.frameLoadKNm - deadPartKNm(model, d);
      fractions[line.name] = livePart / d.shearLoadKNm;
    }
    expect(fractions.length, greaterThanOrEqualTo(6));
    for (final MapEntry<String, double> e in fractions.entries) {
      // One floor, one live share. A span's moment is not part of the split:
      // before this fix X1 read 0.082 and Y2 read 0.035 on the same loads.
      expect(e.value, closeTo(expected, 1e-9), reason: 'line ${e.key}');
    }
  });
}

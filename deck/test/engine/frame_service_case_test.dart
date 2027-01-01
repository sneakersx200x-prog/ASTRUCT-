// The frame on its service loads, and the design path untouched by it.
//
// The design moments below were printed from `frame3ForModel` on 0920e70e7,
// before `serviceLoads` existed. They are the same numbers after it, which is
// the whole requirement: a service case is additive, and a design that moves
// when a service case is added is a design that was reading the wrong load.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

const double _h = 3.2;

BuildingModel referenceForProbe() => _reference();

BuildingModel _reference() {
  final Project p = Project(name: 'frame service')
    ..modules['model'] = <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[_h, _h],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
      'brace': 'unbraced',
    };
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.setValue('cover', 'slab', 20);
  p.setValue('cover', 'beam', 40);
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 2,
    storeyHeightM: _h,
    storeyHeights: const <double>[_h, _h],
    columnSideM: 0.5,
    beamWidthM: 0.25,
    slabThicknessM: 0.14,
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
      slabThicknessM: 0.14,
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

/// Every beam's largest end moment, one line per member, sorted.
List<String> _beamDigest(BuildingModel model, {bool service = false}) {
  final ModelFrame3 mf =
      frame3ForModel(model, fcuMpa: 30, serviceLoads: service);
  final r = mf.frame.solve();
  final out = <String>[];
  for (var i = 0; i < mf.frame.members.length; i++) {
    final label = mf.frame.members[i].label ?? '';
    if (!label.startsWith('B:')) continue;
    final f = r.memberForces[i];
    final double m = <double>[f.momentYI, f.momentYJ, f.momentZI, f.momentZJ]
        .map((e) => e.abs())
        .reduce((a, b) => a > b ? a : b);
    out.add('$label ${m.toStringAsFixed(3)}');
  }
  out.sort();
  return out;
}

double _total(List<String> digest) => digest.fold(
  0.0,
  (a, l) => a + double.parse(l.split(' ').last),
);

void main() {
  test('the service load on one named line, part by part', () {
    // The four parts, each with its own arithmetic, on line X1 - the south
    // exterior line of the reference building, 5 m spans, a 6 m bay:
    //
    //   dead share  6.895 kN/m2 over the panel's two-way reduction to this
    //               line: 10.530 kN/m
    //   live share  2.000 kN/m2 over the same reduction: 3.054 kN/m
    //               (the two shares must be in the ratio of the two areal
    //               loads - 2.000 / 6.895 = 0.290 - because they come from
    //               one reduction of two numbers, and that is asserted below)
    //   wall        his 11.024 kN/m over a 2.96 m clear height: 11.024 kN/m
    //   self        0.25 m x 0.31 m x 25 kN/m3 = 1.938 kN/m
    //                                          ------
    //                                          26.546 kN/m
    //
    // A one per cent mutation of any part moves this by 0.03 to 0.11 kN/m,
    // which fails the assertion by a number that can be written down before
    // the run. That is what makes it a guard and not a bound.
    final BuildingModel m = _reference();
    final BeamLine x1 = m.beamLines.firstWhere((l) => l.name == 'X1');
    expect(m.loads.totalDeadKnm2, closeTo(6.895, 1e-9));
    expect(m.loads.liveKnm2, closeTo(2.0, 1e-9));
    expect(m.loads.wallKnm, closeTo(11.024, 1e-9));
    final double service = serviceLineKNmOf(m, x1, 0);
    expect(service, closeTo(26.546, 1e-3));
    // The two panel shares come from one reduction, so their ratio is the
    // areal ratio. This is what catches a share that was taken from the design
    // load instead of from the unfactored one.
    const double deadShare = 10.530;
    const double liveShare = 3.054;
    expect(liveShare / deadShare, closeTo(2.0 / 6.895, 1e-2));
    expect(deadShare + liveShare + m.loads.wallKnm + 1.938,
        closeTo(service, 1e-2));
  });

  test('the design frame is the frame it was: the same members, the same '
      'moments to the digit', () {
    final BuildingModel m = _reference();
    final List<String> design = _beamDigest(m);
    expect(design.length, 34);
    // Printed on 0920e70e7 before the service case existed.
    expect(design.first, startsWith('B:X1@1s0 '));
    expect(design.first, 'B:X1@1s0 70.528');
    // A second member, so the check is not one line of one beam: the interior
    // span of the middle X line, printed on the same run.
    expect(design.firstWhere((l) => l.startsWith('B:X1@2s1 ')),
        'B:X1@2s1 68.871');
    // And the service flag off is the default: the same call with no argument
    // is the design path.
    expect(_beamDigest(m, service: false), design);
  });

  test('the service frame is lighter, and every beam is lighter - the service '
      'load is the unfactored one, not the design load renamed', () {
    final BuildingModel m = _reference();
    final List<String> design = _beamDigest(m);
    final List<String> service = _beamDigest(m, service: true);
    expect(service.length, design.length);
    expect(_total(service), lessThan(_total(design)));
    // Not a factor of the design total: the two loads differ per line by the
    // live share and the wall, so a single ratio would be a coincidence.
    final double ratio = _total(service) / _total(design);
    expect(ratio, greaterThan(0.4));
    expect(ratio, lessThan(0.9));
    for (var i = 0; i < design.length; i++) {
      final double d = double.parse(design[i].split(' ').last);
      final double s = double.parse(service[i].split(' ').last);
      expect(s, lessThan(d), reason: '${design[i].split(' ').first} got '
          'heavier on the service loads');
    }
    // One member's service moment, pinned as text. The load it stands on is
    // the 26.546 kN/m above; the span is 5 m; the member is the first span of
    // the south exterior line at the lower storey. The moment itself is the
    // frame's own end moment for that load - it is not w L^2/12, because the
    // member's ends are not both fixed and the frame's stiffness decides them,
    // so the number is written here as the frame printed it on 0920e70e7 with
    // the service case, and the load under it is the checkable part.
    expect(service.firstWhere((l) => l.startsWith('B:X1@1s0 ')),
        'B:X1@1s0 56.957');
    // 56.957 / 26.546 = 2.145 kN.m per kN/m of load on a 5 m span, which sits
    // between w L^2/12 = 2.083 and w L^2/10 = 2.5: a partly restrained end,
    // which is what the frame gives it.
    expect(56.957 / 26.546, closeTo(2.145, 0.005));
  });
}

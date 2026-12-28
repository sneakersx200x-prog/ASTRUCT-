// Does the load a project states reach the design?
//
// The question that started this: every building on 12.853 kN/m2 whatever its
// loads said. Three measurements, and the third is the verdict - two projects
// with different loads must give two different numbers.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

LoadsInputs _inputs({double live = 2.0}) => LoadsInputs(
      gConc: 25,
      tSlab: 140,
      finishes: 1.5,
      plaster: 0.5,
      partitions: 1.0,
      extra: 0.5,
      roofFinishes: 2.0,
      live: live,
      roofLive: 1.5,
    );

/// The model the app builds from a project: the eight numbers the loads screen
/// writes, under the 'loads' module, and the slab thickness under 'model'.
LoadModel? _loadsOfProject(Project p) {
  final double? tSlabM = p.maybeNumber('model', 'slabThicknessM');
  final double? gConc = p.maybeNumber('loads', 'gConc');
  final double? finishes = p.maybeNumber('loads', 'finishes');
  final double? plaster = p.maybeNumber('loads', 'plaster');
  final double? partitions = p.maybeNumber('loads', 'partitions');
  final double? extra = p.maybeNumber('loads', 'extra');
  final double? roofFinishes = p.maybeNumber('loads', 'roofFinishes');
  final double? live = p.maybeNumber('loads', 'live');
  final double? roofLive = p.maybeNumber('loads', 'roofLive');
  if (tSlabM == null ||
      gConc == null ||
      finishes == null ||
      plaster == null ||
      partitions == null ||
      extra == null ||
      roofFinishes == null ||
      live == null ||
      roofLive == null) {
    // A load he has not entered is a gap, and the model then carries no loads
    // at all: null, and every engine refuses by name.
    return null;
  }
  return LoadModel.of(
    LoadsInputs(
      gConc: gConc,
      tSlab: tSlabM * 1000,
      finishes: finishes,
      plaster: plaster,
      partitions: partitions,
      extra: extra,
      roofFinishes: roofFinishes,
      live: live,
      roofLive: roofLive,
    ),
    slabThicknessM: tSlabM,
    wallKnm2: 0,
    wallHeightM: 0,
  );
}

Project _project({required double live, bool withLoads = true}) {
  final Project p = Project(name: 'loads $live');
  p.setValue('model', 'slabThicknessM', 0.14);
  if (!withLoads) return p;
  p.setValue('loads', 'gConc', 25);
  p.setValue('loads', 'finishes', 1.5);
  p.setValue('loads', 'plaster', 0.5);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.5);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', live);
  p.setValue('loads', 'roofLive', 1.5);
  return p;
}

void main() {
  test('two projects, two different live loads, two different design loads', () {
    final LoadModel light = _loadsOfProject(_project(live: 2.0))!;
    final LoadModel heavy = _loadsOfProject(_project(live: 5.0))!;
    // ignore: avoid_print
    print('design load: live 2.0 -> ${light.factoredKnm2!.toStringAsFixed(3)} '
        'kN/m2; live 5.0 -> ${heavy.factoredKnm2!.toStringAsFixed(3)}');
    expect(light.factoredKnm2, isNotNull);
    expect(heavy.factoredKnm2, isNotNull);
    expect(heavy.factoredKnm2! - light.factoredKnm2!, closeTo(1.6 * 3.0, 1e-9),
        reason: '3 kN/m2 of live load at 1.6 is the whole difference');
  });

  test('a project with no loads entered carries none, not the reference', () {
    final LoadModel? none = _loadsOfProject(_project(live: 2.0, withLoads: false));
    expect(none, isNull,
        reason: 'a project that entered no load was given the reference '
            'building\'s numbers');
  });

  test('the reference is a different number from the project\'s own', () {
    final LoadModel reference = LoadModel.reference();
    final LoadModel own = _loadsOfProject(_project(live: 2.0))!;
    // ignore: avoid_print
    print('reference ${reference.factoredKnm2!.toStringAsFixed(3)} against '
        'the project ${own.factoredKnm2!.toStringAsFixed(3)}');
    expect((reference.factoredKnm2! - own.factoredKnm2!).abs(), greaterThan(0.01),
        reason: 'the reference and the project agree to the last digit, so a '
            'model built on the reference is indistinguishable from one built '
            'on the project');
  });
}

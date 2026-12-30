// The design load of the building is the governing gravity combination, and
// every element reads the same number.
//
// `model.designLoadKnm2` was `loads.factoredKnm2`: 1.40 D + 1.60 L, which is
// (3-1) and nothing else. (3-2) 1.50 (D + L) governs whenever the live load is
// at most 75 % of the dead, and on an ordinary building it is. The stair already
// took the governing combination, so one building was designed on two equations
// - the floor on (3-1) and the stair on (3-2).
//
// The test asks the same function the stair asks, on the building's own dead and
// live, and reads the model's design load back against it. On the head before
// this change the two disagree: the model answers (3-1)'s number and the stair's
// function answers (3-2)'s.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/gravity_combination.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';

class _MemoryFiles implements ProjectFiles {
  final Map<String, String> held = <String, String>{};
  @override
  String get path => '(memory)';
  @override
  Future<void> delete(String name) async => held.remove(name);
  @override
  Future<bool> exists(String name) async => held.containsKey(name);
  @override
  Future<List<String>> names() async => held.keys.toList();
  @override
  Future<String> read(String name) async => held[name]!;
  @override
  Future<void> write(String name, String contents) async =>
      held[name] = contents;
}

const MixInputs _mix = MixInputs(
  fcuMpa: 30,
  slump: SlumpClass.s50to100,
  maxAggregateMm: 20,
  stdDeviationMpa: 5,
  sandPercent: 40,
  minCementKgM3: 300,
  sgCement: 3.15,
  sgSand: 2.65,
  sgGravel: 2.7,
  sandBulkKgM3: 1600,
  gravelBulkKgM3: 1500,
  airPercent: 2,
  k: 1.64,
  maxWaterCement: 0.5,
  admixturePercent: 0,
);

const MaterialInputs _materials = MaterialInputs(
  openingsPercent: 12,
  externalBrick: BrickType.red25x12x6,
  internalBrick: BrickType.red25x12x6,
  brickWastePercent: 5,
  externalThicknessMm: 250,
  internalThicknessMm: 120,
  wallHeightM: 3.0,
  internalWallLengthPerM2: 0.45,
  plasterThicknessMm: 15,
  floorMortarThicknessMm: 50,
  sandFillThicknessMm: 100,
  masonryMortar: MortarMix.oneToFour,
  plasterMortar: MortarMix.oneToThree,
  mix: _mix,
);

Project _project() {
  final Project p = Project(name: 'design load combination');
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 3);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.setValue('model', 'columnEndCase', 1);
  p.setValue('model', 'columnBraceX', 1);
  p.setValue('model', 'columnBraceY', 1);
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 1.995);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.0);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 2.0);
  p.setValue('soil', 'bearing', 250);
  p.setValue('soil', 'foundingDepth', 1.5);
  p.setValue('footings', 'cover', 50);
  p.setValue('footings', 'fcu', 30);
  p.setValue('footings', 'fy', 400);
  p.setValue('footings', 'serviceRatio', 1.44496908375492);
  p.setValue('cover', 'slab', 20);
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  _materials.saveTo(p);
  return p;
}

AppState _open(Project p) {
  final AppState s = AppState(
    isAr: true,
    themeMode: ThemeMode.light,
    webFonts: false,
    store: ProjectStore(files: _MemoryFiles()),
  );
  s.openProject(p);
  return s;
}

void main() {
  test('the design load is the governing combination, not (3-1) by name', () {
    final AppState s = _open(_project());
    addTearDown(s.dispose);
    final double dead = s.model!.loads.totalDeadKnm2!;
    final double live = s.model!.loads.liveKnm2!;
    final GravityCombination g =
        governingGravityCombination(deadKnm2: dead, liveKnm2: live);
    // The building's live is 2.0 and its dead is over 10: (3-2) applies.
    expect(
      g.id,
      '3-2',
      reason: 'dead $dead, live $live: the governing gravity combination is '
          '${g.id}, and on this pair (3-2) governs',
    );
    final double byThreeOne = 1.4 * dead + 1.6 * live;
    expect(
      g.knm2,
      greaterThan(byThreeOne),
      reason: 'on this pair (3-2) is the larger equation, so a design load '
          'equal to (3-1) is a design load on the smaller one',
    );
    // The model, the slab, the beam and the stair all read this one number.
    expect(
      s.model!.designLoadKnm2,
      closeTo(g.knm2, 1e-9),
      reason: 'the model designs on ${s.model!.designLoadKnm2} kN/m2 and the '
          'governing combination is ${g.knm2} kN/m2: the floor and the stair '
          'are on two equations',
    );
  });
}

// The design moment of a column is the moment the analysis gives at its own
// end, not a share of the joint's.
//
// `spaceColumnMoments` (frame3_for_model.dart:429) already distributes a joint's
// moment over the members that meet there, so `ColumnLocation.mxKNm` is this
// column's own end moment. The sizing loop, the settle loop and the steel loop
// each halved it again for every group but the top (`share = i + 1 == ng ? 1.0 :
// 0.5`), which applies the joint distribution a second time and designs every
// group below the top on half of its own moment - the unsafe direction.
//
// The harness is the app's own: a Project, `AppState.openProject`, and
// `ProjectReading.read`, the same path `checks_for_model_test` takes. Nothing is
// built by hand here, because a design assembled by hand measures the harness.
// Six storeys at three a group is two groups, so there is a group with a group
// above it - the only arrangement in which the halving runs at all. Three
// storeys is one group, which is why the reference building never showed it.
import 'package:flutter/material.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/project_reading.dart';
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
  final Project p = Project(name: 'column moment share');
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  // Six storeys at the default three a group is two groups. Three storeys is
  // one group, the top one, and the halving never runs.
  p.setValue('model', 'floors', 6);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1, 3.1, 3.1, 3.1]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.setValue('model', 'columnEndCase', 1);
  // Both directions stated: an unstated bracing is a refusal, and a refused
  // column has no groups to read.
  p.setValue('model', 'columnBraceX', 1);
  p.setValue('model', 'columnBraceY', 1);
  p.setValue('model', 'braceConditions', true);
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
  p.setValue('cover', 'crackSection', 'first');
  // The section is stated above and the four covers were not: the engine reads
  // the column's cover from cover/column, and a fixture that states one without
  // the other is the state the app refuses - so the fixture goes through the
  // same one write the app does.
  ensureProjectCover(p);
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
  test('no group is designed on less than its own end moment', () {
    final AppState s = _open(_project());
    addTearDown(s.dispose);
    final ProjectReading r = ProjectReading.read(
      project: s.project!,
      model: s.model!,
    );
    final ColumnsDesign design = r.columns!;
    final List<ColumnGroupResult> groups = design.groups;
    expect(
      groups.length,
      greaterThanOrEqualTo(2),
      reason: 'the harness built ${groups.length} groups from six storeys at '
          'three a group: no group has a group above it, and this test would '
          'measure nothing',
    );
    final int withMoment =
        groups.where((ColumnGroupResult g) => g.mxKNm > 0).length;
    expect(
      withMoment,
      greaterThan(0),
      reason: 'every group carries no moment: this test would measure nothing',
    );
    for (final ColumnGroupResult g in groups) {
      // A group whose moment is signed the other way is not this test's: the
      // design moment takes the stated one through max(), and a negative stated
      // moment falls back to the eccentricity floor on both branches.
      if (g.mxKNm <= 0) continue;
      expect(
        g.mdXKNm,
        greaterThanOrEqualTo(g.mxKNm - 1e-9),
        reason: '${g.code} group ${g.group}: the design moment '
            '${g.mdXKNm.toStringAsFixed(1)} kNm is under the column\'s own end '
            'moment ${g.mxKNm.toStringAsFixed(1)} kNm',
      );
    }
  });
}

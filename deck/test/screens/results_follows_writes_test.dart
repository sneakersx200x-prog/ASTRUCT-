import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/design/quantities/concrete_rows.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/results/results_data.dart';
import 'package:astruct/state/app_state.dart';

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

Project probeProject() => _project();

Project _project() {
  final Project p = Project(name: 'page');
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 3);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.setValue('model', 'columnEndCase', 1);
  p.setValue('footings', 'qAllow', 250);
  p.setValue('footings', 'foundingDepth', 1.5);
  p.setValue('footings', 'cover', 50);
  p.setValue('footings', 'fcu', 30);
  p.setValue('footings', 'fy', 400);
  p.setValue('footings', 'serviceRatio', 1.44);
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  // The eight loads the model refuses without: a design made on a load nobody
  // entered is a design for another building.
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 1.995);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.0);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 2.0);
  _materials.saveTo(p);
  return p;
}

void main() {
  test('a direct write to the project bumps its own stamp', () {
    final Project p = _project();
    final int before = p.writeCount;
    expect(before, greaterThan(0), reason: 'every setValue counts');
    // A screen that writes the project itself - not through AppState - is the
    // case that left the results page showing a design of the old values.
    p.setValue('loads', 'live', 3.0);
    expect(p.writeCount, before + 1);
    p.clear('loads', 'live');
    expect(p.writeCount, before + 2);
  });

  test('the design follows a value written behind the page back', () {
    final AppState state = AppState(webFonts: false);
    state.openProject(_project());

    final ResultsData first = ResultsData.read(state);
    final String billBefore = _bill(first);
    expect(first.rows, isNotEmpty,
        reason: 'the fixture must design something: ${first.billReason}');

    // The loads screen's own path: write, then say so. The page's cache is
    // keyed on the project's stamp, so the design it holds cannot outlive the
    // values it was made from.
    state.project!.setValue('loads', 'live', 6.0);
    state.noteValueWritten();
    final ResultsData second = ResultsData.read(state);

    expect(state.valueRevision.value, greaterThan(0));
    expect(second.projectName, first.projectName);
    // The live load doubled, so the pads are not the pads of the first read.
    expect(_bill(second), isNot(billBefore),
        reason: 'the bill did not follow the load that was written behind it');
  });
}

/// The bill as one string: every row's member, section and volume. A design
/// made on the old load counts differently, and this is what the page shows.
String _bill(ResultsData d) => <String>[
  for (final ConcreteRow r in d.rows)
    '${r.id} ${r.section} ${r.volumeM3?.toStringAsFixed(3) ?? 'not computed'}',
].join(' | ');

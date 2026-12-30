import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/materials/material_inputs.dart';
import 'package:astruct/engine/input/materials/material_tables.dart';
import 'package:astruct/engine/input/materials/mix_inputs.dart';
import 'package:astruct/engine/design/quantities/concrete_rows.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/results/results_data.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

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
  p.put(StorageKey.modelXSpans, <double>[5, 5, 5]);
  p.put(StorageKey.modelYSpans, <double>[6, 6]);
  p.put(StorageKey.modelFloors, 3);
  p.put(StorageKey.modelStoreyHeights, <double>[3.1, 3.1, 3.1]);
  p.put(StorageKey.modelColumnSideM, 0.5);
  p.put(StorageKey.modelBeamWidthM, 0.25);
  p.put(StorageKey.modelSlabThicknessM, 0.14);
  p.put(StorageKey.modelColumnEndCase, 1);
  p.put(StorageKey.soilBearing, 250);
  p.put(StorageKey.soilFoundingDepth, 1.5);
  p.put(StorageKey.footingsCover, 50);
  p.put(StorageKey.footingsFcu, 30);
  p.put(StorageKey.footingsFy, 400);
  p.put(StorageKey.footingsServiceRatio, 1.44);
  p.put(StorageKey.slabFcu, 30);
  p.put(StorageKey.slabFy, 400);
  // The eight loads the model refuses without: a design made on a load nobody
  // entered is a design for another building.
  p.put(StorageKey.loadsGConc, 25.0);
  p.put(StorageKey.loadsFinishes, 1.995);
  p.put(StorageKey.loadsPlaster, 0.4);
  p.put(StorageKey.loadsPartitions, 1.0);
  p.put(StorageKey.loadsExtra, 0.0);
  p.put(StorageKey.loadsRoofFinishes, 2.0);
  p.put(StorageKey.loadsLive, 2.0);
  p.put(StorageKey.loadsRoofLive, 2.0);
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
    p.put(StorageKey.loadsLive, 3.0);
    expect(p.writeCount, before + 1);
    p.take(StorageKey.loadsLive);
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
    state.project!.put(StorageKey.loadsLive, 6.0);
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
    '${r.id} ${r.section} ${r.volumeM3?.toStringAsFixed(3)}',
].join(' | ');

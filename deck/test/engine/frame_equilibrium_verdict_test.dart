import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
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
  Future<void> write(String name, String contents) async => held[name] = contents;
}

const SeismicInput _seismic = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.1, deadKN: 2200, liveKN: 500, elasticDriftM: 0.004),
    SeismicStorey(heightM: 3.1, deadKN: 2100, liveKN: 500, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.1, deadKN: 1600, liveKN: 300, elasticDriftM: 0.009),
  ],
  planLengthM: 15,
  planWidthM: 12,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

Project _project() {
  final Project p = Project(name: 'frame-eq');
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 3);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.setValue('model', 'columnEndCase', 1);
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
  p.setValue('cover', 'slab', 20);
  p.setValue('cover', 'column', 25);
  p.setValue('cover', 'beam', 25);
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.modules[kSeismicModule] = <String, dynamic>{
    kSeismicInputKey: encodeSeismicInput(_seismic),
    // Three frames resist in X, three in Y: the grid draws three X lines and
    // four Y lines, so X is covered and Y is one short.
    kFramesInDirectionXKey: 3,
    kFramesInDirectionYKey: 3,
  };
  return p;
}

void main() {
  setUpAll(() => useLanguageForSession('en'));

  test('the frame is one row, and a balanced run passes it', () {
    final AppState s =
        AppState(webFonts: false, store: ProjectStore(files: _MemoryFiles()));
    addTearDown(s.dispose);
    s.openProject(_project());
    final ProjectReading r =
        ProjectReading.read(project: s.project!, model: s.model!);
    final List<ElementCheck> rows = checksForModel(r)
        .where((ElementCheck c) => c.check.id == 'lateral_equilibrium')
        .toList();

    expect(rows, hasLength(1),
        reason: 'the frame is one element with one row on a run that delivered '
            'cases: ${rows.map((ElementCheck c) => c.check.id).join(", ")}');
    final Check c = rows.single.check;
    expect(c.id, 'lateral_equilibrium');
    expect(c.verdict, CheckVerdict.pass,
        reason: 'the run delivers the storey forces and the base shear from the '
            'same arithmetic, so a run that is not broken closes');
    expect(r.lateralCases.baseShearKN, isNotNull,
        reason: 'the fixture has to deliver a base shear or the row is not '
            'computed and this proves nothing');
    expect(c.value, closeTo(r.lateralCases.baseShearKN!, 1e-9),
        reason: 'the row carries the sum of the storey forces');
    expect(c.limit, closeTo(r.lateralCases.baseShearKN!, 1e-9),
        reason: 'and holds it to the base shear the run delivers');
    expect(c.unit, 'kN');
  });

  test('the frames the project states are checked against the grid, per direction', () {
    final AppState s =
        AppState(webFonts: false, store: ProjectStore(files: _MemoryFiles()));
    addTearDown(s.dispose);
    s.openProject(_project());
    final ProjectReading r =
        ProjectReading.read(project: s.project!, model: s.model!);
    final List<ElementCheck> rows = checksForModel(r)
        .where((ElementCheck c) => c.check.id.startsWith('frames_resisting_'))
        .toList();

    expect(rows, hasLength(2),
        reason: 'one row per direction: '
            '${rows.map((ElementCheck c) => c.check.id).join(", ")}');
    final Check x = rows.firstWhere((ElementCheck c) => c.check.id == 'frames_resisting_x').check;
    final Check y = rows.firstWhere((ElementCheck c) => c.check.id == 'frames_resisting_y').check;

    expect(x.value, 3);
    expect(x.limit, 3, reason: 'the grid draws three lines in X on this building');
    expect(x.verdict, CheckVerdict.pass, reason: '3 of 3 is covered');
    expect(y.value, 3);
    expect(y.limit, 4, reason: 'and four lines in Y');
    expect(y.verdict, CheckVerdict.fail,
        reason: '3 of 4 is a frame short, and the row has to say which '
            'direction is short');
  });

  test('a sum short of the base shear is a failure, not a pass', () {
    // The row's judgement, apart from the run: the two numbers come from the
    // same arithmetic, so no project input can make them disagree - the only
    // way this row fails is a run that stops adding up. That makes the
    // comparison's direction the thing to hold: a storey-force sum below the
    // base shear is a building whose forces do not add up, and a floor
    // comparison written the other way would call it a pass.
    expect(verdictAgainst(value: 160, limit: 164.58, atMost: false),
        CheckVerdict.fail);
    expect(verdictAgainst(value: 164.58, limit: 164.58, atMost: false),
        CheckVerdict.pass,
        reason: 'equal is inside the rule, as the clause reads');
  });
}

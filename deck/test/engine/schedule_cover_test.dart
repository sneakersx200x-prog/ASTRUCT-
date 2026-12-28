// The bar schedule's layer count, on the cover the beam was designed with.
//
// The schedule computed layers on a 25 mm cover written into the call, while the
// beam beside it was designed on the cover the engineer typed. At a 40 mm cover
// (exposure class 3) that is 30 mm of clear width the schedule was giving itself
// for free, and a group that needs two layers read as one - "it fits" over bars
// that do not.
//
// The cover now comes from the design (`r.coverMm`), and a group with no room
// for a single bar is named in the row instead of returning an empty note.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

void main() {
  test('the same five top bars need one layer at a 25 mm cover and two at 40', () {
    // 250 web, 8 mm links: clear width is 250 - 2c - 16.
    //   c = 25 -> 184 mm, 5 T16 at a 25 mm gap fit one layer;
    //   c = 40 -> 154 mm, four fit, so five need two.
    expect(
      layersInWeb(
        widthMm: 250,
        coverMm: 25,
        stirrupMm: 8,
        groups: const [(5, 16.0)],
      ),
      1,
    );
    expect(
      layersInWeb(
        widthMm: 250,
        coverMm: 40,
        stirrupMm: 8,
        groups: const [(5, 16.0)],
      ),
      2,
    );
  });

  test('both groups in the top zone are counted together', () {
    // 4 T12 continuous plus 2 T16 extra is six bars in the zone, not two groups
    // of four and two: at a 40 mm cover four fit a layer, so six take two.
    expect(
      layersInWeb(
        widthMm: 250,
        coverMm: 40,
        stirrupMm: 8,
        groups: const [(4, 12.0), (2, 16.0)],
      ),
      2,
    );
  });

  test('a cover that leaves no clear width asks for no layer, and is not a pass', () {
    expect(
      layersInWeb(
        widthMm: 60,
        coverMm: 25,
        stirrupMm: 8,
        groups: const [(2, 16.0)],
      ),
      0,
    );
  });

  test('an empty zone has no layers rather than a division by zero', () {
    expect(
      layersInWeb(
        widthMm: 250,
        coverMm: 25,
        stirrupMm: 8,
        groups: const [(0, 16.0)],
      ),
      0,
    );
  });

  test('a project with no exposure class says the cover has no table behind it',
      () {
    Project p = Project(name: 'no class');
    p.setValue('slab', 'fcu', 30);
    p.setValue('slab', 'fy', 400);
    final BuildingModel m = BuildingModel(
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
      xSpans: const <double>[4],
      ySpans: const <double>[5],
      floors: 2,
      slabThicknessM: 0.15,
      columnSideM: 0.4,
      beamWidthM: 0.25,
    );
    final rows = scheduleForModel(m).rows;
    expect(rows, isNotEmpty);
    expect(rows.first.status, contains('the exposure class is not set'));
  });

  test('a project that chose its exposure class says nothing about it', () {
    Project p = Project(name: 'class chosen');
    p.setValue('slab', 'fcu', 30);
    p.setValue('slab', 'fy', 400);
    p.setValue('cover', 'exposure', 'carbonation');
    final BuildingModel m = BuildingModel(
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
      xSpans: const <double>[4],
      ySpans: const <double>[5],
      floors: 2,
      slabThicknessM: 0.15,
      columnSideM: 0.4,
      beamWidthM: 0.25,
    );
    final rows = scheduleForModel(m).rows;
    expect(rows, isNotEmpty);
    expect(rows.first.status, isNot(contains('the exposure class is not set')));
  });

  BuildingModel modelFor(Project p) => BuildingModel(
        inputs: ProjectInputs(
          project: p,
          beamWidthMm: 250,
          columnLeastDimensionMm: 500,
        ),
        xSpans: const <double>[4],
        ySpans: const <double>[5],
        floors: 2,
        slabThicknessM: 0.15,
        columnSideM: 0.4,
        beamWidthM: 0.25,
      );

  test('no exposure class and no drawn cover: the row is not computed, and says why',
      () {
    final Project p = Project(name: 'nothing');
    p.setValue('slab', 'fcu', 30);
    p.setValue('slab', 'fy', 400);
    final List<ScheduleRow> rows = scheduleForModel(modelFor(p)).rows;
    expect(rows, isNotEmpty);
    for (final ScheduleRow r in rows) {
      expect(r.verdict, ScheduleVerdict.notComputed,
          reason: 'a layer count on a cover nobody entered is not a count');
      expect(r.verdictReason, contains('the exposure class is not set'));
      expect(r.topLayers, 0);
    }
  });

  test('the cover comes from the durability table when the class is set', () {
    final Project p = Project(name: 'class only');
    p.setValue('slab', 'fcu', 30);
    p.setValue('slab', 'fy', 400);
    p.setValue('cover', 'exposure', 'carbonation');
    p.setValue('cover', 'durabilityCondition', 'carbonation_wet_dry_cycles');
    final List<ScheduleRow> rows = scheduleForModel(modelFor(p)).rows;
    expect(rows, isNotEmpty);
    for (final ScheduleRow r in rows) {
      expect(r.verdict, ScheduleVerdict.computed,
          reason: 'table 2-21 answers for this class and condition');
      expect(r.verdictReason, isEmpty);
    }
  });

  test('a drawn cover is used as it is, and the class is still named as missing',
      () {
    final Project p = Project(name: 'drawn');
    p.setValue('slab', 'fcu', 30);
    p.setValue('slab', 'fy', 400);
    p.setValue('cover', 'beam', 40);
    final List<ScheduleRow> rows = scheduleForModel(modelFor(p)).rows;
    expect(rows, isNotEmpty);
    expect(rows.first.verdict, ScheduleVerdict.computed);
    expect(rows.first.status, contains('40 mm cover'));
  });
}

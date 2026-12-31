import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/design/quantities/storey_weights.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/project_reading.dart';

void main() {
  test('the reference building weighs more than its slabs', () {
    final Project p = referenceProject();
    final BuildingModel m = modelFor3D(p)!;
    final ProjectReading r = ProjectReading.read(project: p, model: m);
    final StoreyWeights w = storeyWeightsOf(project: p, model: m, reading: r);
    expect(w.missingEn, isNull);
    expect(w.storeys.length, 5);
    // The number, not a range around it: this weight feeds the base shear, and
    // a window wide enough to hide a missing member is a window that says
    // nothing. 226.874 m3 of superstructure concrete at 25 kN/m3 is 5671.9 kN,
    // the finishes and the plaster are 611.25 kN on four storeys and 432.15 on
    // the roof, and the total is 8548.2. The slab and its finishes alone are
    // 6026, so the members that were missing from a slab-only weight are
    // 2522.2 kN - 29.5% of the storey weight.
    expect(w.totalDeadKN, closeTo(8548.2, 0.6));
    expect(w.totalDeadKN - 6026.0, closeTo(2522.2, 0.6));
    expect(w.storeys.first.deadKN, closeTo(1745.5, 0.6));
    expect(w.storeys.last.deadKN, closeTo(1566.4, 0.6));
    // The ground storey is the heaviest, the roof the lightest.
    expect(w.storeys.first.deadKN, greaterThan(w.storeys.last.deadKN));
    // Live load is the loads page on the floor area, 2.0 kN/m2 over 180 m2.
    expect(w.storeys.first.liveKN, closeTo(360, 1));
    expect(w.totalLiveKN, closeTo(1800, 5));
    // The walls are not in this building, and the number says so.
    expect(w.storeys.first.notCountedEn.join(' '), contains('the walls'));
  });

  test('a project without a concrete density is refused, not weighed at zero',
      () {
    final Project p = referenceProject();
    p.clear('loads', 'gConc');
    final BuildingModel m = modelFor3D(p)!;
    final ProjectReading r = ProjectReading.read(project: p, model: m);
    final StoreyWeights w = storeyWeightsOf(project: p, model: m, reading: r);
    expect(w.storeys, isEmpty);
    expect(w.missingEn, contains('the concrete density'));
  });

  test('a page opens on the model\'s rows, unless the engineer typed his own',
      () {
    final Project p = referenceProject();
    final BuildingModel m = modelFor3D(p)!;
    final StoreyWeights w =
        storeyWeightsOf(project: p, model: m, reading: ProjectReading.read(project: p, model: m));

    final List<StoreySeed> seeds =
        storeySeedsFrom(w, storeyHeights: m.storeyHeights, alreadyTyped: false);
    expect(seeds.length, 5);
    expect(seeds.first.deadKN.toStringAsFixed(1), '1745.5');
    expect(seeds.last.deadKN.toStringAsFixed(1), '1566.4');
    expect(seeds.first.heightM, m.storeyHeights!.first,
        reason: 'the height comes from the model the weight came from');

    // A number already in the page is the engineer's: the model does not
    // overwrite it, and the page is left exactly as he left it.
    expect(
      storeySeedsFrom(w, storeyHeights: m.storeyHeights, alreadyTyped: true),
      isEmpty,
    );

    // A building the model cannot weigh opens on nothing rather than on zeroes.
    expect(
      storeySeedsFrom(
        const StoreyWeights(storeys: <StoreyWeight>[], missingEn: 'no density'),
        alreadyTyped: false,
      ),
      isEmpty,
    );
  });
}

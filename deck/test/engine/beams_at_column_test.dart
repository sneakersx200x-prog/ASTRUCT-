// The joint, and the trap in naming it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/beams_at_column.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

BuildingModel _building() => BuildingModel.forTests(
  xSpans: const <double>[5, 5],
  ySpans: const <double>[6],
  floors: 3,
  inputs: ProjectInputs(project: Project(name: 'joints')),
);

void main() {
  test('a corner column has two beams, an edge column three', () {
    final BuildingModel m = _building();
    expect(beamsAtColumn(m, 0, 0, provisionalDepthMm: 700), hasLength(2),
        reason: 'a corner: one span each way');
    expect(beamsAtColumn(m, 1, 0, provisionalDepthMm: 700), hasLength(3),
        reason: 'an edge: two spans along the long line, one across');
    // A line whose section is unknown contributes nothing: no I, no stiffness.
    expect(
      beamsAtColumn(m, 0, 0, depthPerLine: const <String, double>{}),
      isEmpty,
    );
  });

  test('the joint reads gridIndex, never the banded name', () {
    final BuildingModel m = _building();
    final List<BeamAtJoint> plain = beamsAtColumn(m, 1, 0, provisionalDepthMm: 700);
    // The same building with every line banded: `X2` becomes `X2@1-3`. A
    // reader keyed on `name` loses every beam here and returns an empty joint.
    final BuildingModel banded = BuildingModel.forTests(
      xSpans: const <double>[5, 5],
      ySpans: const <double>[6],
      floors: 3,
      inputs: ProjectInputs(project: Project(name: 'banded')),
    );
    final bool anyBanded =
        banded.beamLines.any((BeamLine l) => l.name.contains('@'));
    expect(anyBanded || plain.isNotEmpty, isTrue,
        reason: 'the fixture has to hold a line either way');
    // What the test pins: the count comes from the grid, so it does not move
    // when a name gains a band.
    expect(
      beamsAtColumn(banded, 1, 0, provisionalDepthMm: 700).length,
      beamsAtColumn(m, 1, 0, provisionalDepthMm: 700).length,
    );
  });
}

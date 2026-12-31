// The footing plate never comes back empty without a reason.
//
// `footingInputsForModel` returned an empty list for a project that had not
// entered the soil numbers, and the reasons the design already carried - the
// bearing pressure, the founding depth, the grades, the column ends - were
// dropped on the floor. The plate was not built and nothing said why.
//
// The invariant this file holds: whenever the rows are empty, the refusals are
// not. A caller that reads both can always print why the plate is not there.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart' as ref;
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:astruct/plate_kernel/bridge/footing_rows.dart';
import 'package:astruct/state/app_state.dart';

import 'package:astruct/engine/input/project/project_inputs.dart';

/// A bare project carries no model module, so the grid is built here.
BuildingModel _grid(Project p) => BuildingModel.forTests(
      xSpans: const <double>[4, 4],
      ySpans: const <double>[5],
      floors: 5,
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: 250,
        columnLeastDimensionMm: 400,
      ),
    );

BuildingModel _modelOf(Project p) {
  final AppState state = AppState(isAr: false, webFonts: false);
  state.openProject(p);
  addTearDown(state.dispose);
  return state.model!;
}

void main() {
  test('a project with no soil numbers says why there is no footing row', () {
    final Project p = Project(name: 'bare');
    final List<String> why = <String>[];
    final List<FootingPlateInput> rows =
        footingInputsForModel(_grid(p), p, refusals: why);
    expect(rows, isEmpty);
    expect(why, isNotEmpty,
        reason: 'the plate came back empty and said nothing, which is the '
            'shape this file exists for');
    expect(why.join(' '), contains('allowable bearing pressure'),
        reason: 'the first number the design cannot do without is named');
    expect(why.join(' '), contains('ends'),
        reason: 'the column ends are the second, and they are named too');
  });

  test('a design that reaches no column still says why the plate is empty', () {
    // The last silent path: the design runs, names nothing in `refusal` or
    // `skipped`, and produces no row - a grid with no column in it. Before the
    // fallback this returned an empty list and an empty refusal list, which is
    // the shape the CAD path spent a session on.
    final Project p = Project(name: 'no columns');
    final BuildingModel empty = BuildingModel.forTests(
      xSpans: const <double>[],
      ySpans: const <double>[],
      floors: 1,
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: 250,
        columnLeastDimensionMm: 400,
      ),
    );
    final List<String> why = <String>[];
    final List<FootingPlateInput> rows =
        footingInputsForModel(empty, p, refusals: why);
    expect(rows, isEmpty);
    expect(why, isNotEmpty,
        reason: 'an empty plate with no refusal beside it is the defect');
  });

  test('the reference building builds its rows and says nothing', () {
    final Project p = ref.referenceProject();
    final List<String> why = <String>[];
    final List<FootingPlateInput> rows =
        footingInputsForModel(_modelOf(p), p, refusals: why);
    expect(rows, isNotEmpty, reason: why.join('; '));
    expect(why, isEmpty, reason: 'a set that built is not also a refusal');
  });
}

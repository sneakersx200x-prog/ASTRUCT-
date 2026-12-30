// The wind, as a lateral case beside the earthquake and never added to it.
//
// ECP 203 3-2-1-1 item 4 keeps the two apart and the envelope takes the larger.
// The cases are how a frame learns about either, so a wind that stops at the
// page is a load nothing is designed for - which is the state this file ends.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/wind/wind_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/wind_project.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';
import 'package:astruct/engine/results/lateral_cases.dart';

const WindInputs _wind = WindInputs(
  route: WindRoute.ordinary,
  site: WindSite.cairo,
  terrain: WindTerrain.flat,
  exposure: WindExposure.a,
  heightM: 12,
  lengthM: 20,
  widthM: 15,
  direction: WindDirection.onLongFace,
  buildingKind: WindBuildingKind.rectangular,
  openings: WindOpenings.allFour,
  csEntered: 1.0,
  material: WindStructureMaterial.concrete,
  internalHeightM: 6,
  storeyLevelsM: <double>[0, 3, 6, 9, 12],
);

/// 30 m along x and 12 m along y: the long face is the x face, so wind on it
/// pushes along y.
BuildingModel _model({double xTotal = 30, double yTotal = 12}) {
  final Project project = Project(name: 'm');
  return BuildingModel.forTests(
    xSpans: <double>[xTotal / 3, xTotal / 3, xTotal / 3],
    ySpans: <double>[yTotal / 2, yTotal / 2],
    floors: 4,
    inputs: ProjectInputs(project: project),
  );
}

Project _project({WindInputs? wind}) => Project(name: 'w')
  ..modules[kWindModule] = <String, dynamic>{
    kWindInputKey: encodeWindPage(WindPage(inputs: wind ?? _wind)),
  };

void main() {
  test('the wind is a case of its own, on the axis its face pushes along', () {
    final LateralCases cases = lateralCasesOf(_project(), model: _model());
    final List<LateralCase> wind =
        cases.cases.where((LateralCase c) => c.name == 'wind').toList();
    expect(wind, hasLength(1));
    // The long face is the x face, so the wind on it pushes along y.
    expect(wind.single.axis, 'y');
    expect(wind.single.storeyForcesKN, hasLength(4));
    expect(wind.single.isSeismic, isFalse);
  });

  test('the wind case is the page\'s own total, storey by storey', () {
    final WindPath path = windFor(_wind).path!;
    final LateralCase c = lateralCasesOf(_project(), model: _model())
        .cases
        .firstWhere((LateralCase c) => c.name == 'wind');
    expect(c.storeyForcesKN, path.storeyForcesKN);
  });

  test('no model is no axis, and a guessed axis is not a case', () {
    expect(windAxisOf(null, WindDirection.onLongFace), isNull);
    final LateralCases none = lateralCasesOf(_project());
    expect(none.cases.where((LateralCase c) => c.name == 'wind'), isEmpty);
  });

  test('a square plan has no long face, so the question has no answer', () {
    expect(windAxisOf(_model(xTotal: 12, yTotal: 12), WindDirection.onLongFace),
        isNull);
  });

  test('wind on the short face pushes along the long axis', () {
    expect(windAxisOf(_model(), WindDirection.onShortFace), 'x');
  });

  test('a wind page with no numbers adds no case', () {
    const WindPage half = WindPage(inputs: WindInputs());
    final Project p = Project(name: 'w')
      ..modules[kWindModule] = <String, dynamic>{
        kWindInputKey: encodeWindPage(half),
      };
    expect(
      lateralCasesOf(p, model: _model()).cases.where((LateralCase c) => c.name == 'wind'),
      isEmpty,
    );
  });
}

// The fixture designs, and this is what proves it.
//
// Every footing test used to build its own project, and each was missing a
// different cell - the cover, the bracing, the end case. The engine refused
// every column, the footing set came back empty, and the test read the empty
// set as an answer. Three rounds went into finding that out.
//
// A fixture is only a fixture if it designs: a result with a real number, no
// skip, no missing input and no refusal. A list of results whose numbers are
// zero is the same defect wearing a different shape, so one value is pinned
// here as a number that is not zero.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart' show LateralCase;
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

import '../fixtures/test_project.dart';

void main() {
  test('the fixture project designs footings, with numbers', () {
    final Project p = testProject();
    final FootingsConfig config = testFootingsConfig(p);
    final BuildingModel model = BuildingModel.forTests(
      xSpans: p.numbers('model', 'xSpans', const <double>[]),
      ySpans: p.numbers('model', 'ySpans', const <double>[]),
      floors: p.maybeNumber('model', 'floors')?.toInt(),
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    final FootingsDesign d = footingsForModel(
      model,
      lateralCases: const <LateralCase>[],
      config: config,
      columnsConfig: columnsConfigOf(
        model: model,
        project: p,
        fcu: config.fcu,
        fy: config.fy,
        lateralCases: const <LateralCase>[],
        seismicProject: false,
        topEndCase: testColumnEndCase,
        bottomEndCase: testColumnEndCase,
      ),
    );

    expect(d.missing, isEmpty, reason: 'the fixture leaves a config input out');
    expect(d.columnRefusal, isNull, reason: 'the fixture is refused: ${d.columnRefusal}');
    expect(d.skipped, isEmpty,
        reason: 'the fixture skips a column: ${d.skipped.map((FootingSkipped s) => s.reasons.map((FootingReason r) => r.en).join("; ")).join(" | ")}');
    // Four columns one way and three the other: twelve pads.
    expect(d.results, hasLength(12));

    // A number that is not zero: a list of results carrying zeros is the empty
    // list wearing a different shape.
    final FootingResult first = d.results.first;
    expect(first.equilibrium?.axialKN, isNotNull);
    expect(first.equilibrium!.axialKN!, greaterThan(0));
    expect(first.maxPressure, greaterThan(0));
    expect(first.sizeBM, greaterThan(0));

    // The check that judges the pad, not just a number on it: a list of pads
    // that are all too small is the same defect as a list of pads that are all
    // zero, and only the utilisation says which. With `qAllow` set to 1.0 this
    // has to go red.
    final double? gross = first.maxGrossPressure;
    expect(gross, isNotNull);
    expect(gross!, lessThanOrEqualTo(config.qAllow!),
        reason: 'the service bearing pressure the check compares with qAllow');
    final double? util = first.utilisation;
    expect(util, isNotNull);
    expect(util!, lessThanOrEqualTo(1.0),
        reason: 'a fixture that produces a pad over its own bearing pressure is '
            'a fixture a test can pass on while the design is wrong');
  });
}

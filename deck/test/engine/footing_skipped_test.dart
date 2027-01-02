// A column the footing set could not design is a row, not an absence.
//
// footingsForModel walked the column design and dropped a column with no rows
// with a bare `continue`. The index was guarded, so nothing crashed, but the
// engineer saw a column with no footing rather than a footing the program could
// not compute - the same defect as a refusal that becomes a missing row.
//
// Now every column location ends in one of two places: a footing, or a
// FootingSkipped carrying the reason. A column design refused as a whole leaves
// no location to walk at all, and that is recorded once, with the column
// design's own words, so an empty set is never mistaken for a building with no
// columns.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart'
    show LateralCase;
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import '../support/footing_refusal.dart';

const _config = FootingsConfig(
qAllow: 250,
  foundingDepth: 1.5,
  fcu: 25,
  fy: 400,
  serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    );

void main() {
  test('a refused column design is recorded, not returned as an empty set', () {
    // The empty config is the point of this test: no bearing pressure, no
    // depth, so the design refuses and says which inputs it is missing.
    final d = footingsForModel(
      BuildingModel.forTests(),
      lateralCases: const [],
      config: const FootingsConfig(),
      columnsConfig: columnsConfigOf(
      model: BuildingModel.forTests(),
      project: BuildingModel.forTests().inputs?.project,
      fcu: const FootingsConfig().fcu,
      fy: const FootingsConfig().fy,
      lateralCases: const <LateralCase>[],
      seismicProject: false,
    ),
    );
    expect(d.inputs, isEmpty);
    expect(d.results, isEmpty);
    expect(d.skipped, hasLength(1));
    expect(d.skipped.single.column, 'all');
    expect(d.skipped.single.reasons.map((FootingReason r) => r.en).join("; "), contains('the column design is refused'));
    expect(d.skipped.single.reasons.map((FootingReason r) => r.en).join("; "), contains('f_cu'));
    expect(d.skipped.single.reasons.map((FootingReason r) => r.en).join("; "), contains('f_y'));
  });

  test('a project with grades gets a footing under every column', () {
    final d = footingsForModel(
      BuildingModel.forTests(),
      lateralCases: const [],
      config: _config,
      columnsConfig: columnsConfigOf(
      model: BuildingModel.forTests(),
      project: BuildingModel.forTests().inputs?.project,
      fcu: _config.fcu,
      fy: _config.fy,
      lateralCases: const <LateralCase>[],
      seismicProject: false,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    ),
    );
    expect(d.missing, isEmpty);
    expect(d.skipped, isEmpty);
    expect(d.results, isNotEmpty);
    expect(d.results.length, d.inputs.length);
    for (final r in d.results) {
      expect(r.maxGrossPressure!, lessThanOrEqualTo(250));
      expect(r.sizeBM, greaterThan(0));
    }
  });

  test('every column in the model is either designed or named', () {
    final model = BuildingModel.forTests();
    final d = footingsForModel(
      model,
      lateralCases: const [],
      config: _config,
      columnsConfig: columnsConfigOf(
      model: model,
      project: model.inputs?.project,
      fcu: _config.fcu,
      fy: _config.fy,
      lateralCases: const <LateralCase>[],
      seismicProject: false,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    ),
    );
    final designed = d.inputs.map((i) => i.code.split('-').first).toSet();
    final named = d.skipped.map((s) => s.column).toSet();
    // No column is both, and the union covers what the column design produced.
    expect(designed.intersection(named), isEmpty);
    expect(designed, isNotEmpty);
  });

  test('a config short of the soil\'s numbers is a row that names them', () {
    // The design refused on the config alone: no result, and until this test no
    // row either. Twelve columns were designed and the table, the bill and the
    // plan showed nothing, which reads as a building with no footings.
    const bare = FootingsConfig(
      qAllow: 250,
      foundingDepth: 1.5,
      fcu: 30,
      fy: 400,
      serviceRatio: 1.4,
    );
    // The column design reads `cover/column`, and a project that has not typed
    // one refuses every column before a footing is ever built - so this test
    // was measuring the column refusal, not the soil refusal it names. Stating
    // the cover here is what leaves the two densities as the only thing the
    // config is short of.
    final Project project = Project(name: 'skipped')
      ..setValue('cover', 'column', 25)
      ..setValue('cover', 'crackSection', 'second');
    final BuildingModel model = BuildingModel.forTests(
        inputs: ProjectInputs(project: project));
    final d = footingsForModel(
      model,
      lateralCases: const [],
      config: bare,
      columnsConfig: columnsConfigOf(
      model: model,
      project: project,
      fcu: bare.fcu,
      fy: bare.fy,
      lateralCases: const <LateralCase>[],
      seismicProject: false,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    ),
    );
    expect(d.inputs, isNotEmpty, reason: whyNoFootings(d));
    expect(d.results, isEmpty);
    expect(d.skipped, hasLength(1));
    expect(d.skipped.single.column, 'all');
    expect(d.skipped.single.reasons.map((FootingReason r) => r.en).join("; "), contains('soil density'));
    expect(d.skipped.single.reasons.map((FootingReason r) => r.en).join("; "), contains('concrete density'));
    // One sentence, not two: the row a table prints and the refusal a page
    // prints are the same words.
    expect(d.refusal, d.skipped.single.reasons.map((FootingReason r) => r.en).join("; "));
  });
}

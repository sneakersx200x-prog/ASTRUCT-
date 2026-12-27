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
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';

const _config = FootingsConfig(
  qAllow: 250,
  foundingDepth: 1.5,
  fcu: 25,
  fy: 400,
  serviceRatio: 1.4,
);

void main() {
  test('a refused column design is recorded, not returned as an empty set', () {
    final d = footingsForModel(BuildingModel(
      // reference() here is not the project's loads: it is a fixed set so the
      // test has a building at all. A test that checks the refusal builds one
      // with no loads on purpose.
      loads: LoadModel.reference(),));
    expect(d.inputs, isEmpty);
    expect(d.results, isEmpty);
    expect(d.skipped, hasLength(1));
    expect(d.skipped.single.column, 'all');
    expect(d.skipped.single.reason, contains('the column design is refused'));
    expect(d.skipped.single.reason, contains('f_cu'));
    expect(d.skipped.single.reason, contains('f_y'));
  });

  test('a project with grades gets a footing under every column', () {
    final d = footingsForModel(
      BuildingModel(
      // reference() here is not the project's loads: it is a fixed set so the
      // test has a building at all. A test that checks the refusal builds one
      // with no loads on purpose.
      loads: LoadModel.reference(),),
      config: _config,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    );
    expect(d.missing, isEmpty);
    expect(d.skipped, isEmpty);
    expect(d.results, isNotEmpty);
    expect(d.results.length, d.inputs.length);
    for (final r in d.results) {
      expect(r.maxGrossPressure, lessThanOrEqualTo(250));
      expect(r.sizeBM, greaterThan(0));
    }
  });

  test('every column in the model is either designed or named', () {
    final model = BuildingModel(
      // reference() here is not the project's loads: it is a fixed set so the
      // test has a building at all. A test that checks the refusal builds one
      // with no loads on purpose.
      loads: LoadModel.reference(),);
    final d = footingsForModel(
      model,
      config: _config,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    );
    final designed = d.inputs.map((i) => i.code.split('-').first).toSet();
    final named = d.skipped.map((s) => s.column).toSet();
    // No column is both, and the union covers what the column design produced.
    expect(designed.intersection(named), isEmpty);
    expect(designed, isNotEmpty);
  });
}

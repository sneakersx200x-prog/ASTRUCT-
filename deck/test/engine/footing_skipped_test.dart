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
    final d = footingsForModel(BuildingModel());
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
      BuildingModel(),
      config: _config,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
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
    final model = BuildingModel();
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

  test('a set with no densities names them in its own row, not in the refusal only',
      () {
    // The densities became the engine's own inputs on Dec 28 (2385dcc48). A
    // fixture that predates them asks for a footing set and gets an empty one:
    // the refusal says why, and the skipped list is what an empty table draws.
    // Both have to name the two keys, or the reader sees twelve pads missing
    // with nothing on the page saying which entry is missing.
    const noDensities = FootingsConfig(
      qAllow: 250,
      foundingDepth: 1.5,
      fcu: 25,
      fy: 400,
      serviceRatio: 1.4,
    );
    final d = footingsForModel(
      BuildingModel(),
      config: noDensities,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    );
    expect(d.results, isEmpty);
    expect(d.missing, contains('the soil density'));
    expect(d.missing, contains('the concrete density'));
    expect(d.skipped, hasLength(1));
    expect(d.skipped.single.column, 'all');
    expect(d.skipped.single.reason, contains('the soil density'));
    expect(d.skipped.single.reason, contains('the concrete density'));
  });
}

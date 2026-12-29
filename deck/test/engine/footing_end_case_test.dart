// The footing stands on the column, and on the column the screen designed.
//
// `footingsForModel` designs its columns itself, and it takes the ends they
// stand on as arguments: `topEndCase` / `bottomEndCase`, cl 6-4-5-1. A column
// with no stated ends has no base numbers to take, and the design inside the
// footing engine has no rows for it.
//
// The call sites did not pass them. Measured on his 15 x 12 m plan (5 + 5 + 5
// by 6 + 6, five floors), a project that states end case 1:
//
//   footingsForModel(model, config:)              0 footings, 12 skipped,
//                                                 every column "no design
//                                                 rows: its design was
//                                                 refused or never ran"
//   ...with topEndCase/bottomEndCase: one        12 footings, 0 skipped
//
// So the footings screen had pads (it designs the columns itself, ends and
// all) and the concrete board and the 3D had none - the same building with
// footings on one page and no footings in the bill. The numbers were never
// two answers; one path had no answer at all, and said it was the column's
// fault.
//
// The last two tests read the two call sites, because the parameter is only
// worth anything if it is passed: a guard that has not been tried on a call
// that leaves it out is not a guard.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

const FootingsConfig _footings = FootingsConfig(
qAllow: 250,
  foundingDepth: 1.5,
  fcu: 30,
  fy: 400,
  serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    );

/// His 15 x 12 m plan, five floors, with the column end case in the project's
/// own cell, which is where the screens read it.
BuildingModel _model({int? endCase}) {
  final Project project = Project(name: 'footing ends');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  if (endCase != null) project.setValue('model', 'columnEndCase', endCase);
  return BuildingModel(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

Project _project({int? endCase}) {
  final Project project = Project(name: 'footing ends');
  if (endCase != null) project.setValue('model', 'columnEndCase', endCase);
  return project;
}

/// The `footingsForModel(` call in [source], from its name to the `);` that
/// closes it. The first `);` at the call's own depth is the end: the arguments
/// are named and none of them holds a call that closes at the same depth, so a
/// plain scan is enough and the scan is what the test states.
String footingCallIn(String source) {
  final int start = source.indexOf('footingsForModel(');
  if (start < 0) return '';
  int depth = 0;
  for (int i = start; i < source.length; i++) {
    if (source[i] == '(') depth++;
    if (source[i] == ')') {
      depth--;
      if (depth == 0) return source.substring(start, i + 1);
    }
  }
  return '';
}

void main() {
  test('the project states its column end case, and it is read', () {
    expect(columnEndCaseOf(_project(endCase: 1)), ColumnEndCase.one);
    expect(columnEndCaseOf(_project(endCase: 3)), ColumnEndCase.three);
    expect(columnEndCaseOf(_project()), isNull);
    expect(columnEndCaseOf(null), isNull);
  });

  test('without the ends the footing set is empty, and says which ends', () {
    final BuildingModel m = _model(endCase: 1);
    final FootingsDesign none = footingsForModel(lateralCases: const [], m, config: _footings);
    expect(none.inputs, isEmpty);
    // One sentence for the set, not twelve per column: the reason is the
    // columns' ends and it is the same for every column.
    expect(none.skipped, hasLength(1));
    expect(none.skipped.single.column, 'all');
    expect(none.skipped.single.reason, contains('ends'));
    expect(none.refusal, isNotNull,
        reason: 'the set was empty without saying so: a refusal is a sentence, '
            'and the bill read the silence as a building with no footings');
    expect(none.refusal, contains('6-4-5-1'));
    expect(none.refusal, contains('ends'));
  });

  test('the refusal is the ends and not the soil, and it goes when they do', () {
    // Same soil config both times: the only difference is the ends, so a
    // refusal that changed with the soil would be a different sentence.
    final BuildingModel m = _model(endCase: 1);
    final FootingsDesign none = footingsForModel(lateralCases: const [], m, config: _footings);
    final FootingsDesign some = footingsForModel(lateralCases: const [], 
      m,
      config: _footings,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    );
    expect(none.refusal, isNot(equals(some.refusal)));
    expect(some.refusal, isNull);
    expect(some.missing, isEmpty);
  });

  test('with the ends every column has a footing, on its own section', () {
    final BuildingModel m = _model(endCase: 1);
    final ColumnEndCase? endCase = columnEndCaseOf(_project(endCase: 1));
    final ColumnsDesign columns = modelColumnDesign(
      m,
      const [], ColumnsConfig(
        fcu: 30,
        fy: 400,
        nFloors: 5,
        hGroundM: 3.5,
        hTypicalM: 3.0,
        coverMm: 40,
        beamMaxDepthMm: 500,
        topEndCase: endCase,
        bottomEndCase: endCase,
      ),
    );
    final FootingsDesign pads = footingsForModel(lateralCases: const [], 
      m,
      config: _footings,
      topEndCase: endCase,
      bottomEndCase: endCase,
    );
    expect(pads.skipped, isEmpty);
    expect(pads.inputs, hasLength(12));
    expect(pads.inputs, hasLength(columns.locations.length));

    // The footing's column is the column the design made, by code and by
    // section: a pad under a 300 x 600 column that says 300 x 500 is a pad for
    // a column nobody designed.
    final Map<String, (double, double)> designed = <String, (double, double)>{};
    for (final List<ColumnGroupResult> rows in columns.byLocation) {
      if (rows.isEmpty) continue;
      designed[rows.first.code] = (rows.first.bMm, rows.first.hMm);
    }
    expect(designed, isNotEmpty);
    for (final FootingInput f in pads.inputs) {
      final (double, double)? own = designed[f.code];
      expect(own, isNotNull, reason: '${f.code} is not a column of the design');
      expect(f.columnBMm, own!.$1, reason: '${f.code} b');
      expect(f.columnHMm, own.$2, reason: '${f.code} h');
    }
  });

  test('every call site hands the footings the config it designs with', () {
    // Every call, found by reading the tree and not by a list of paths. The call
    // left results_data.dart when the screen and the report sheet were made to
    // share one run: it lives in ProjectReading now, and a guard pinned to a
    // path goes red on a move and stays green on a call site nobody listed.
    final List<String> sites = <String>[];
    for (final FileSystemEntity e
        in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String source = e.readAsStringSync();
      int from = 0;
      while (true) {
        final int at = source.indexOf('footingsForModel(', from);
        if (at < 0) break;
        from = at + 'footingsForModel('.length;
        // The declaration in the engine is not a call site: it is the one place
        // the parameter may be absent, because it is where it is declared.
        if (source.substring(0, at).trimRight().endsWith('FootingsDesign')) {
          continue;
        }
        final String call = footingCallIn(source.substring(at));
        if (call.isEmpty) continue;
        sites.add('${e.path}: $call');
      }
    }
    // A guard that reads no call site is a guard that passes for the wrong
    // reason: three paths design footings today, and each one is a place a
    // column can be designed on a config nobody chose.
    expect(sites.length, greaterThanOrEqualTo(3),
        reason: 'no call site was found: the guard is reading the wrong tree');
    for (final String site in sites) {
      expect(site, contains('columnsConfig:'),
          reason: 'this call designs footings on a config of its own, not the '
              'columns\' own: $site');
    expect(sites, isNotEmpty,
        reason: 'no file under lib calls footingsForModel at all');
    for (final String site in sites) {
      expect(site, contains('columnsConfig:'),
          reason: '$site designs footings on a config of its own, not the '
              "columns' own");
    }
    }
  });

  test('the scan fails a call that leaves the config out', () {
    // Tried on the call that was there before the fix, so the guard above is a
    // guard and not a string that happens to be in both files.
    const String before = '''
      footings = footingsForModel(
        model,
        config: _footingsConfig(project, grades) ??
            FootingsConfig(
fcu: grades.fcu, fy: grades.fy,
      soilDensity: 18,
      concreteDensity: 25,
    ),
        topEndCase: endCase,
        bottomEndCase: endCase,
      );''';
    final String call = footingCallIn(before);
    expect(call, isNotEmpty);
    expect(call, isNot(contains('columnsConfig:')));
  });
}

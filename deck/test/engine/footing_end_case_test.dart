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
import 'package:astruct/engine/design/misc/frame3_for_model.dart'
    show LateralCase;
import 'package:astruct/engine/design/column/columns_config_of.dart';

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
  // The bracing, which the column design refuses without: unknown is not a
  // licence to design, and a footing on a column that was never designed is
  // a footing with no load. Unbraced is the answer that claims nothing.
  project.setValue('model', 'columnBraceX', 2);
  project.setValue('model', 'columnBraceY', 2);
  if (endCase != null) project.setValue('model', 'columnEndCase', endCase);
  return BuildingModel.forTests(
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
  // The cover, which the column design refuses without: `columnsConfigOf` builds
  // `coverMm = 0` when the project has not written `cover/column`, and that
  // refusal comes before the ends are ever looked at.
  project.setValue('cover', 'column', 25);
  project.setValue('cover', 'beam', 25);
  project.setValue('cover', 'crackSection', 'second');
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
    // The project states no ends, so the config the caller builds from it has
    // none either: the set is refused, and the refusal is the ends.
    final BuildingModel m = _model();
    final FootingsDesign none = footingsForModel(
      m,
      lateralCases: const [],
      config: _footings,
      // The constraint the columns are designed with, stated by the caller:
      // the project states the ends, and the config carries them.
      columnsConfig: columnsConfigOf(
        model: m,
        project: m.inputs?.project,
        fcu: _footings.fcu,
        fy: _footings.fy,
        lateralCases: const <LateralCase>[],
        seismicProject: false,
      ),
    );
    expect(none.inputs, isEmpty);
    // One sentence for the set, not twelve per column: the reason is the
    // columns' ends and it is the same for every column.
    expect(none.skipped, hasLength(1));
    expect(none.skipped.single.column, 'all');
    expect(none.skipped.single.reasons.map((FootingReason r) => r.en).join("; "), contains('ends'));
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
    final BuildingModel unstated = _model();
    final FootingsDesign none = footingsForModel(
      unstated,
      lateralCases: const [],
      config: _footings,
      columnsConfig: columnsConfigOf(
        model: unstated,
        project: unstated.inputs?.project,
        fcu: _footings.fcu,
        fy: _footings.fy,
        lateralCases: const <LateralCase>[],
        seismicProject: false,
      ),
    );
    final FootingsDesign some = footingsForModel(
      m,
      lateralCases: const [],
      config: _footings,
      columnsConfig: columnsConfigOf(
        model: m,
        project: m.inputs?.project,
        fcu: _footings.fcu,
        fy: _footings.fy,
        lateralCases: const <LateralCase>[],
        seismicProject: false,
        topEndCase: ColumnEndCase.one,
        bottomEndCase: ColumnEndCase.one,
      ),
    );
    expect(none.refusal, isNot(equals(some.refusal)));
    expect(some.refusal, isNull);
    expect(some.missing, isEmpty);
  });

  test('with the ends every column has a footing, on its own section', () {
    final BuildingModel m = _model(endCase: 1);
    final ColumnEndCase? endCase = columnEndCaseOf(_project(endCase: 1));
    final ColumnsDesign columns = modelColumnDesignSettled(
      m,
      const [], ColumnsConfig(
    brace: BraceState.unbraced,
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
    final FootingsDesign pads = footingsForModel(
      m,
      lateralCases: const [],
      config: _footings,
      columnsConfig: columnsConfigOf(
        model: m,
        project: m.inputs?.project,
        fcu: _footings.fcu,
        fy: _footings.fy,
        lateralCases: const <LateralCase>[],
        seismicProject: false,
        topEndCase: endCase,
        bottomEndCase: endCase,
      ),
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
    // The call sites are collected from the code, not written here: a list of
    // two files outlived the calls it named, and the call that was left out
    // designed footings on a config of its own for as long as nobody looked.
    final List<String> sites = <String>[];
    for (final FileSystemEntity e
        in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (e.path.endsWith('footing_engine.dart')) continue; // the definition
      if (!e.readAsStringSync().contains('footingsForModel(')) continue;
      sites.add(e.path);
    }
    expect(sites, isNotEmpty, reason: 'no call site found at all');
    final List<String> missing = <String>[];
    for (final String path in sites) {
      final String call = footingCallIn(File(path).readAsStringSync());
      expect(call, isNotEmpty, reason: '$path has no footingsForModel call');
      if (!call.contains('columnsConfig:')) missing.add(path);
    }
    expect(missing, isEmpty,
        reason: 'these call sites design footings on a config of their own, '
            'not the columns\' own: $missing');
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

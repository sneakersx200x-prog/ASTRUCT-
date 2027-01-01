// One footing, one constraint.
//
// The footing engine designs the columns its pads stand on, and it takes that
// design's constraint as one object. It used to be optional, with a fallback
// inside the engine that assembled a config of its own when a caller passed
// none - and the callers that did pass one did not all pass the same one: the
// screens, the 3D and the plate rows built it from the grades alone, while the
// reading built it with the lateral cases and the seismic flag. One footing
// could therefore be designed on two different columns depending on which path
// asked, and a project past the 60 m limit of the period formula was designed
// on gravity on a screen and refused in the reading.
//
// The three tests below are the three ways that can come back:
//   1. a new call site that does not state its constraint - a source gate, red
//      on the head before this change with 32 sites named;
//   2. a constraint nobody stated, quietly designed on defaults;
//   3. two paths building two configs for one building.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart'
    show LateralCase;
import 'package:astruct/engine/results/lateral_cases.dart';

const FootingsConfig _soil = FootingsConfig(
  qAllow: 250,
  foundingDepth: 1.5,
  fcu: 30,
  fy: 400,
  serviceRatio: 1.4,
  soilDensity: 18,
  concreteDensity: 25,
);

/// A five-storey building on a 5 x 6 grid, with the answers a design needs.
BuildingModel _model({bool endsStated = true}) {
  final Project project = Project(name: 'one constraint');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  if (endsStated) project.setValue('model', 'columnEndCase', 1);
  project.setValue('model', 'columnBraceX', 2);
  project.setValue('model', 'columnBraceY', 2);
  // The cover the column is designed with (Table 4-13, read through the
  // project's exposure section) and the section itself (Table 4-11). 25 mm and
  // section 2 are the values the reference building states; absent, the design
  // refuses with «the concrete cover» and the set comes back empty for a reason
  // the test never read.
  project.setValue('cover', 'column', 25);
  project.setValue('cover', 'crackSection', 'second');
  project.setValue('cover', 'beam', 25);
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

Map<String, (double, double)> _sectionsOf(FootingsDesign d) =>
    <String, (double, double)>{
      for (final FootingInput f in d.inputs) f.code: (f.columnBMm, f.columnHMm),
    };

/// The source of every dart file under [dir], with comments and string bodies
/// blanked so a mention in prose is not read as a call.
String _code(String source) {
  final StringBuffer out = StringBuffer();
  var i = 0;
  while (i < source.length) {
    final String c = source[i];
    if (c == '/' && i + 1 < source.length && source[i + 1] == '/') {
      while (i < source.length && source[i] != '\n') {
        out.write(' ');
        i++;
      }
    } else if (c == '/' && i + 1 < source.length && source[i + 1] == '*') {
      i += 2;
      while (i + 1 < source.length &&
          !(source[i] == '*' && source[i + 1] == '/')) {
        out.write(source[i] == '\n' ? '\n' : ' ');
        i++;
      }
      i += 2;
    } else if (c == "'" || c == '"') {
      final String q = c;
      out.write(' ');
      i++;
      while (i < source.length) {
        if (source[i] == r'\') {
          i += 2;
          continue;
        }
        if (source[i] == q) {
          i++;
          break;
        }
        out.write(source[i] == '\n' ? '\n' : ' ');
        i++;
      }
    } else {
      out.write(c);
      i++;
    }
  }
  return out.toString();
}

/// Every `footingsForModel(` call in [source], as (line, argument text).
List<(int, String)> _calls(String source) {
  final String s = _code(source);
  final List<(int, String)> out = <(int, String)>[];
  for (final RegExpMatch m
      in RegExp(r'\bfootingsForModel\s*\(').allMatches(s)) {
    final int start = m.end - 1;
    var depth = 1;
    var i = start + 1;
    while (i < s.length && depth > 0) {
      if (s[i] == '(') depth++;
      if (s[i] == ')') depth--;
      i++;
    }
    final String args = s.substring(start + 1, i - 1);
    // The declaration is not a call: it has no argument list of its own to
    // state a config in, it has the parameter that asks for one.
    if (args.trim().isEmpty) continue;
    if (args.contains('required ColumnsConfig columnsConfig')) continue;
    final int line = '\n'.allMatches(s.substring(0, m.start)).length + 1;
    out.add((line, args));
  }
  return out;
}

void main() {
  test('every call states the constraint it designs the columns with', () {
    // A source gate, not a widget test: the defect this closes was a call site
    // that compiled, ran and designed a different column. Nothing at run time
    // can see a missing argument once it is optional, so the argument is
    // required and this is the test that reads the tree for a caller that got
    // round it - a `??`, a hand-built config, a call added in a hurry.
    final List<String> offenders = <String>[];
    for (final String dir in <String>['lib', 'test']) {
      for (final FileSystemEntity e
          in Directory(dir).listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        final String source = e.readAsStringSync();
        if (!source.contains('footingsForModel')) continue;
        for (final (int line, String args) in _calls(source)) {
          if (!args.contains('columnsConfig:')) {
            offenders.add('${e.path}:$line');
          }
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'these calls design the columns under a footing without saying '
          'which constraint they design them with: ${offenders.join(', ')}',
    );
  });

  test('a constraint nobody stated is refused, not designed on a default', () {
    // The engine used to assemble the missing config itself, from the grades
    // and the ends, so a caller with no project still got a full set of pads
    // sized on a column built out of defaults. The ends are the cheapest of
    // those to state and the one the code names first: a config without them
    // has no base numbers for a footing to take, and the set says so.
    final BuildingModel m = _model(endsStated: false);
    final ColumnsConfig unknown = footingsColumnsConfigOf(
      model: m,
      project: m.inputs?.project,
      fcu: 30,
      fy: 400,
    );
    expect(unknown.topEndCase, isNull);
    final FootingsDesign design = footingsForModel(
      m,
      config: _soil,
      columnsConfig: unknown,
      lateralCases: const <LateralCase>[],
    );
    expect(design.inputs, isEmpty);
    expect(design.skipped, isNotEmpty);
    expect(
      design.skipped.first.reasons.first.key,
      contains('no stated ends'),
      reason: 'the refusal has to name what is missing, not blame the column',
    );

    // The same building with the ends stated designs: the refusal is the
    // constraint's, not the fixture's.
    final BuildingModel stated = _model();
    final FootingsDesign ok = footingsForModel(
      stated,
      config: _soil,
      columnsConfig: footingsColumnsConfigOf(
        model: stated,
        project: stated.inputs?.project,
        fcu: 30,
        fy: 400,
      ),
      lateralCases: const <LateralCase>[],
    );
    expect(ok.inputs, isNotEmpty);
  });

  test('the screen and the reading hand the engine the same constraint', () {
    // The two paths that used to differ. The reading builds its config with the
    // lateral cases and the seismic flag; the screen used to build one from the
    // grades alone. `seismicCaseComputed` is where that showed: null on the
    // screen, false in the reading, for one building.
    final BuildingModel m = _model();
    final Project p = m.inputs!.project!;
    final ColumnsConfig screen = footingsColumnsConfigOf(
      model: m,
      project: p,
      fcu: 30,
      fy: 400,
    );
    final List<LateralCase> cases = lateralCasesOf(p, model: m).cases;
    final ColumnsConfig reading = columnsConfigOf(
      model: m,
      project: p,
      fcu: 30,
      fy: 400,
      seismicProject: false,
      lateralCases: cases,
    );
    expect(screen.seismicCaseComputed, reading.seismicCaseComputed);
    expect(screen.fcu, reading.fcu);
    expect(screen.fy, reading.fy);
    expect(screen.coverMm, reading.coverMm);
    expect(screen.nFloors, reading.nFloors);
    expect(screen.hGroundM, reading.hGroundM);
    expect(screen.hTypicalM, reading.hTypicalM);
    expect(screen.beamMaxDepthMm, reading.beamMaxDepthMm);
    expect(screen.topEndCase, reading.topEndCase);
    expect(screen.bottomEndCase, reading.bottomEndCase);
    expect(screen.missing, reading.missing);

    final FootingsDesign a = footingsForModel(
      m,
      config: _soil,
      columnsConfig: screen,
      lateralCases: cases,
    );
    final FootingsDesign b = footingsForModel(
      m,
      config: _soil,
      columnsConfig: reading,
      lateralCases: cases,
    );
    expect(a.inputs.length, greaterThanOrEqualTo(6));
    expect(_sectionsOf(a), _sectionsOf(b));
  });
}

// A refusal that arrives with a hole in it.
//
// The column design's refusal travels as a key with `{0}` where the missing
// input goes, and the page fills the hole with the value. One printer filled it
// and another did not: the seismic screen wrapped the raw key in its own
// sentence and a reader was shown `not computed: the column design is refused:
// {0}` - a box that says something is missing and not what.
//
// So the slots are held here, on every reason the engine produces and not on
// one of them: whatever the engine hands a page, filling its slots leaves no
// brace behind, and every value it passed in is in the sentence.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart' show LateralCase;
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

String fill(String key, List<String> args) {
  var s = key;
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', args[i]);
  }
  return s;
}

void main() {
  const FootingsConfig config = FootingsConfig(
    qAllow: 250,
    foundingDepth: 1.5,
    fcu: 30,
    fy: 400,
    serviceRatio: 1.4,
    soilDensity: 18,
    concreteDensity: 25,
  );

  BuildingModel model() {
    final project = Project(name: 'refusal slots');
    project.setValue('slab', 'fcu', 30);
    project.setValue('slab', 'fy', 400);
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

  FootingsDesign design() {
    final m = model();
    return footingsForModel(
      m,
      lateralCases: const [],
      config: config,
      columnsConfig: columnsConfigOf(
        model: m,
        project: m.inputs?.project,
        fcu: config.fcu,
        fy: config.fy,
        lateralCases: const <LateralCase>[],
        seismicProject: false,
        topEndCase: ColumnEndCase.one,
        bottomEndCase: ColumnEndCase.one,
      ),
    );
  }

  test('the design refusal fills its slots and leaves no brace', () {
    final d = design();
    expect(d.results, isEmpty, reason: 'this fixture is the refusing one');
    final String? key = d.refusal;
    expect(key, isNotNull);
    final String said = fill(key!, d.refusalArgs);
    expect(said, isNot(contains('{')), reason: said);
    expect(said, isNot(contains('}')), reason: said);
    for (final a in d.refusalArgs) {
      expect(said, contains(a), reason: 'the value "$a" was passed in and is '
          'not in the sentence: $said');
    }
  });

  test('every reason the engine hands a page fills cleanly', () {
    final d = design();
    expect(d.skipped, isNotEmpty);
    final bad = <String>[];
    for (final FootingSkipped s in d.skipped) {
      for (final FootingReason r in s.reasons) {
        final said = fill(r.key, r.args);
        if (said.contains('{') || said.contains('}')) {
          bad.add('${s.column}: $said');
        }
        for (final a in r.args) {
          if (a.isNotEmpty && !said.contains(a)) {
            bad.add('${s.column}: "$a" passed in, not in: $said');
          }
        }
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  test('the 3D hands a page the key as well as the sentence', () {
    // The filled sentence is for the places with no dictionary. A page that has
    // one - every screen does - prints the key through trf, or an Arabic screen
    // shows the engine's English. So the key travels beside it, not instead.
    final d = design();
    expect(d.refusal, isNotNull);
    expect(d.refusalArgs, isNotEmpty,
        reason: 'the refusing fixture names its missing input');
    final said = fill(d.refusal!, d.refusalArgs);
    expect(said, isNot(contains('{')));
    expect(d.refusalSaid, said,
        reason: 'the two are the same sentence, one filled and one not');
  });

  test('no page prints a key with slots through tr instead of trf', () {
    // The guard on the family: a string literal that carries a slot and is
    // handed to `tr` prints the slot. Either the call fills it on the spot
    // (`.replaceAll('{0}', ...)`, which several pages do) or it must go through
    // trf. A `tr` whose literal has a slot and whose expression never fills it
    // is a hole a reader is shown.
    final offenders = <String>[];
    final slot = RegExp(r"tr\('([^']*\{[0-9]+\}[^']*)'\)");
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      for (final m in slot.allMatches(source)) {
        final after = source.substring(m.end, (m.end + 300).clamp(0, source.length));
        if (after.contains('.replaceFirst') || after.contains('.replaceAll')) {
          continue;
        }
        final line = '\n'.allMatches(source.substring(0, m.start)).length + 1;
        offenders.add('${entity.path}:$line: ${m.group(1)}');
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}

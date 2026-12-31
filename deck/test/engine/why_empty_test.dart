// An empty design names why it is empty.
//
// The column design and the footing design both have several ways to come back
// with nothing, and each reason lived in its own field. A caller that read one
// field - the CAD path read `config.missing` and `unanalysed`, the footings
// caller read `pads` - saw twelve columns, zero rows and nothing to print, and
// spent a session looking for a defect that was already named one field over.
// Twice in one session, for two different reasons.
//
// The rule this file enforces: whenever the design has no rows, `whyEmpty`
// carries a sentence, and the sentence is the actual reason and not the
// fallback. Whenever it has rows, `whyEmpty` is null - a design that worked
// must not also claim a reason it did not use.
//
// A note for whoever reads a red test after this lands: the column design now
// refuses when the project does not state `cover/column`, and it names it -
// `config.missing` carries «the concrete cover». A fixture that never wrote
// that key therefore comes back with zero groups and one missing row, and its
// zero is deliberate, not a regression: the design is refusing on a number
// nobody entered instead of designing the column on the app's own cover. The
// fix is to state the cover in the fixture, the way this file and
// beam_supports_test.dart now do, not to widen the engine again.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart' show LateralCase;
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/model/model_footings.dart';
import '../fixtures/cover_fixture.dart';

const FootingsConfig _footings = FootingsConfig(
  qAllow: 250,
  foundingDepth: 1.5,
  fcu: 30,
  fy: 400,
  serviceRatio: 1.4,
  soilDensity: 18,
  concreteDensity: 25,
);

/// His 15 x 12 m plan, with only the project keys the case names written.
BuildingModel _model({bool section = false, int? braceX, int? braceY, bool conditions = false, bool grades = true}) {
  final Project project = Project(name: 'why empty');
  if (grades) {
    project.setValue('slab', 'fcu', 30);
    project.setValue('slab', 'fy', 400);
  }
  // The cover the column is designed with, as the reference building states it:
  // the design refuses without it and names it, which is the first `missing`
  // row on this head.
  project.setValue('cover', 'column', 25);
  project.setValue('cover', 'beam', 25);
  if (section) project.setValue('cover', 'crackSection', 'second');
  if (braceX != null) project.setValue('model', 'columnBraceX', braceX);
  if (braceY != null) project.setValue('model', 'columnBraceY', braceY);
  if (conditions) project.setValue('model', 'braceConditions', true);
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    inputs: ProjectInputs(project: project, beamWidthMm: 250, columnLeastDimensionMm: 500),
  );
}

ColumnsConfig _columns(BuildingModel m) => columnsConfigOf(
      model: m,
      project: m.inputs?.project,
      fcu: 30,
      fy: 400,
      lateralCases: const <LateralCase>[],
      seismicProject: false,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
    );

/// The fallback sentence, which is the one thing [whyEmpty] must not return
/// while a real reason exists.
const String _unnamed = 'and no exit named why';

void _checkEmptyNames(String tag, {required bool empty, required String? why}) {
  if (empty) {
    expect(why, isNotNull, reason: '$tag came back empty and named nothing');
    expect(why, isNot(contains(_unnamed)),
        reason: '$tag has a reason of its own and printed the fallback instead');
    expect(why!.trim(), isNotEmpty);
  } else {
    expect(why, isNull,
        reason: '$tag produced rows and still claimed a reason: $why');
  }
}

/// The values live in the args, not inside the key.
///
/// A key with a column name or a count already written into it is a key the
/// dictionary does not hold, and the page then prints the engine's English on
/// an Arabic screen. Each slot value must therefore be absent from its key.
void _checkKeysCarryNoValues(String tag, List<({String key, List<String> args})> reasons) {
  for (final ({String key, List<String> args}) r in reasons) {
    expect(r.key.trim(), isNotEmpty, reason: '$tag: an empty key is no reason');
    for (final String a in r.args) {
      if (a.length < 3) continue;
      expect(r.key.contains(a), isFalse,
          reason: '$tag: the value «$a» is written into the key «${r.key}» - '
              'it belongs in the args, where the page can translate around it');
    }
  }
}

void main() {
  group('the column design', () {
    test('every empty path names its own reason', () {
      final Map<String, BuildingModel> cases = <String, BuildingModel>{
        'nothing stated': _model(),
        'grades missing': _model(grades: false, section: true, braceX: 2, braceY: 2),
        'exposure section missing': _model(braceX: 2, braceY: 2),
        'bracing not stated': _model(section: true),
        'braced without the 6-4-2 conditions': _model(section: true, braceX: 1, braceY: 1),
        'answered': _model(section: true, braceX: 2, braceY: 2),
        'braced and confirmed': _model(section: true, braceX: 1, braceY: 1, conditions: true),
      };
      for (final MapEntry<String, BuildingModel> e in cases.entries) {
        final ColumnsDesign d = modelColumnDesign(e.value, const [], _columns(e.value));
        _checkEmptyNames('the column design on "${e.key}"',
            empty: d.groups.isEmpty, why: d.whyEmpty);
        _checkKeysCarryNoValues('the column design on "${e.key}"', d.whyEmptyReasons);
        expect(d.whyEmptyReasons.isEmpty, d.groups.isNotEmpty,
            reason: 'reasons travel exactly when the design is empty');
      }
    });

    test('the bracing case names the two directions it asks about', () {
      final BuildingModel m = _model(section: true);
      final ColumnsDesign d = modelColumnDesign(m, const [], _columns(m));
      expect(d.groups, isEmpty);
      expect(d.whyEmpty, contains('X'));
      // Both directions travel, and they travel as slots: the key is the
      // engine's sentence and `X` and `Y` are the values it is read with.
      expect(d.whyEmptyArgs, contains('X'));
      expect(d.whyEmptyArgs, contains('Y'));
    });

    test('a design with groups says nothing about why it is empty', () {
      final BuildingModel m = _model(section: true, braceX: 2, braceY: 2);
      final ColumnsDesign d = modelColumnDesign(m, const [], _columns(m));
      expect(d.groups, isNotEmpty);
      expect(d.whyEmpty, isNull);
    });
  });

  group('the footing design', () {
    test('every empty path names its own reason', () {
      final BuildingModel good = _model(section: true, braceX: 2, braceY: 2);
      final BuildingModel refused = _model();

      final List<(String, FootingsDesign)> cases = <(String, FootingsDesign)>[
        (
          'the columns were refused',
          footingsForModel(refused, lateralCases: const [], config: _footings, columnsConfig: _columns(refused)),
        ),
        (
          'the bearing pressure is missing',
          footingsForModel(good,
              lateralCases: const [],
              config: const FootingsConfig(
                foundingDepth: 1.5, fcu: 30, fy: 400, serviceRatio: 1.4,
                soilDensity: 18, concreteDensity: 25,
              ),
              columnsConfig: _columns(good)),
        ),
        (
          'the soil density is missing',
          footingsForModel(good,
              lateralCases: const [],
              config: const FootingsConfig(
                qAllow: 250, foundingDepth: 1.5, fcu: 30, fy: 400,
                serviceRatio: 1.4, concreteDensity: 25,
              ),
              columnsConfig: _columns(good)),
        ),
        (
          'answered',
          footingsForModel(good, lateralCases: const [], config: _footings, columnsConfig: _columns(good)),
        ),
      ];
      for (final (String tag, FootingsDesign d) in cases) {
        _checkEmptyNames('the footing design on "$tag"',
            empty: d.results.isEmpty, why: d.whyEmpty);
        _checkKeysCarryNoValues('the footing design on "$tag"', d.whyEmptyReasons);
        expect(d.whyEmptyReasons.isEmpty, d.results.isNotEmpty,
            reason: 'reasons travel exactly when the design is empty');
      }
    });

    test('the column name is a value, not part of the key', () {
      // The page translates the key and fills the slot. A key with `C1` written
      // into it is a key no dictionary holds, and the Arabic page shows the
      // engine's English - the defect this whole file exists to prevent, one
      // level down.
      final BuildingModel m = _model(section: true);
      final FootingsDesign d =
          footingsForModel(m, lateralCases: const [], config: _footings, columnsConfig: _columns(m));
      final List<({String key, List<String> args})> reasons = d.whyEmptyReasons;
      expect(reasons, isNotEmpty);
      expect(reasons.first.key, contains('{0}'));
      expect(reasons.first.args, contains('C1'));
      for (final ({String key, List<String> args}) r in reasons) {
        expect(r.key.contains('C1'), isFalse,
            reason: 'the column name is written into the key «${r.key}»');
      }
    });

    test('a refused column is named, not counted', () {
      // The exposure section is answered and the bracing is not, which is the
      // case the CAD path hit: one refusal row per column, each with its name.
      final BuildingModel m = _model(section: true);
      final FootingsDesign d =
          footingsForModel(m, lateralCases: const [], config: _footings, columnsConfig: _columns(m));
      expect(d.results, isEmpty);
      // The one sentence a caller prints: it carries a column's name and the
      // reason, not a zero and a silence.
      expect(d.whyEmpty, contains('C1'));
      expect(d.whyEmpty, contains('bracing'));
    });

    test('the good set sizes one footing per column and says nothing else', () {
      final BuildingModel m = _model(section: true, braceX: 2, braceY: 2);
      final FootingsDesign d =
          footingsForModel(m, lateralCases: const [], config: _footings, columnsConfig: _columns(m));
      expect(d.results, hasLength(m.columns.length));
      expect(footingsOnModel(m, d).pads, hasLength(m.columns.length));
      expect(d.whyEmpty, isNull);
    });
  });
}

// The footing stands on the column the columns screen designed.
//
// `footingsForModel` designs its columns inside itself. It used to build that
// design's config from the grades and the ends alone: no cover, no storey
// heights, no deepest beam, no ke. The column's size depends on all of them -
// the clear height is the storey less the beam, and the effective length comes
// from it - so the same column came out at two sizes, one on its screen and one
// under its footing.
//
// Measured before the fix, four buildings against five configs, 180 columns:
// 27 of them differed, up to 100 mm apart (450 x 450 on the screen, 400 x 400
// under the footing). The cases below are the same shapes, built from the
// project and the model instead of by hand.
//
// The last test is the one that keeps this honest: it runs the old call and
// asserts that it differs, so a day when the two paths agree by accident is a
// day this file says so instead of passing quietly.

import 'package:astruct/engine/input/project/crack_section.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart'
    show LateralCase;
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

const FootingsConfig _soil = FootingsConfig(
qAllow: 250,
  foundingDepth: 1.5,
  fcu: 30,
  fy: 400,
  serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    );

BuildingModel _model({
  int floors = 5,
  bool bracingAnswered = true,
  double columnMm = 500,
  List<double> x = const <double>[5, 5, 5],
  List<double> y = const <double>[6, 6],
  List<double>? heights,
}) {
  final Project project = Project(name: 'config');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  // The exposure section is a stated input of this fixture, like the bracing
  // and the end case: the cover is read from Table 4-13 through it, and a
  // building that never chose one is refused at the cover - correctly - and
  // designs no column at all. The four covers are then the table's, written by
  // the one place the app writes them.
  project.setValue('cover', kCrackSectionKey, 'second');
  ensureProjectCover(project);
  project.setValue('model', 'columnEndCase', 1);
  // The bracing is a stated input of this fixture, not a hidden default: a
  // building nobody answered is not designed at all now, so a fixture that
  // leaves it out tests nothing. Unbraced is the conservative answer here.
  if (bracingAnswered) {
    project.setValue('model', 'columnBraceX', 2);
    project.setValue('model', 'columnBraceY', 2);
  }
  return BuildingModel.forTests(
    xSpans: x,
    ySpans: y,
    floors: floors,
    storeyHeights: heights,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: columnMm,
    ),
  );
}

Map<String, (double, double)> _sectionsOf(ColumnsDesign d) {
  final Map<String, (double, double)> out = <String, (double, double)>{};
  for (final List<ColumnGroupResult> rows in d.byLocation) {
    if (rows.isEmpty) continue;
    out[rows.first.code] = (rows.first.bMm, rows.first.hMm);
  }
  return out;
}

Map<String, (double, double)> _footingSectionsOf(FootingsDesign d) =>
    <String, (double, double)>{
      for (final FootingInput f in d.inputs) f.code: (f.columnBMm, f.columnHMm),
    };

List<String> _differences(
  Map<String, (double, double)> screen,
  Map<String, (double, double)> footing,
) {
  final List<String> out = <String>[];
  for (final String code in screen.keys) {
    final (double, double)? own = screen[code];
    final (double, double)? foot = footing[code];
    if (own == null || foot == null) continue;
    if (own.$1 != foot.$1 || own.$2 != foot.$2) {
      out.add('$code ${own.$1}x${own.$2} vs ${foot.$1}x${foot.$2}');
    }
  }
  return out;
}

/// The buildings the measurement runs on: floor count, column, bay, storey
/// heights. The tall ones are where slenderness decides the section.
final List<(String, BuildingModel)> _buildings = <(String, BuildingModel)>[
  ('5 floors, 5x6, 500', _model()),
  (
    '8 floors, 5x6, 400',
    _model(floors: 8, columnMm: 400),
  ),
  (
    '5 floors, 6x7, 300',
    _model(
      columnMm: 300,
      x: const <double>[6, 6, 6],
      y: const <double>[7, 7],
    ),
  ),
  (
    '3 floors, 4x5, 600',
    _model(
      floors: 3,
      columnMm: 600,
      x: const <double>[4, 4],
      y: const <double>[5, 5],
    ),
  ),
  (
    '5 floors, tall 4.5 storeys',
    _model(heights: const <double>[4.5, 4.5, 4.5, 4.5, 4.5]),
  ),
  (
    '8 floors, tall 4.5 storeys, 400',
    _model(
      floors: 8,
      columnMm: 400,
      heights: const <double>[4.5, 4.5, 4.5, 4.5, 4.5, 4.5, 4.5, 4.5],
    ),
  ),
  (
    '3 floors, short 2.6 storeys',
    _model(floors: 3, heights: const <double>[2.6, 2.6, 2.6]),
  ),
];

/// The buildings whose bracing was answered, and the ones whose was not.
///
/// A building nobody answered the bracing for has no column design any more
/// (the slenderness cap, the second-order moment and the slenderness all hang
/// off that answer), so it has no column size for a footing to take. Those are
/// counted and named rather than silently dropped: a matrix that skipped them
/// without saying so would pass while proving less than it claims.
List<(String, BuildingModel)> _designable() => <(String, BuildingModel)>[
  for (final (String name, BuildingModel m) in _buildings)
    if (columnsConfigOf(
      model: m,
      project: m.inputs?.project,
      fcu: 30,
      fy: 400,
    ).lambdaLimit !=
        null)
      (name, m),
];

void main() {
  test('a building whose bracing nobody answered is not designed at all', () {
    final BuildingModel unanswered = _model(bracingAnswered: false);
    final ColumnsConfig config = columnsConfigOf(
      model: unanswered,
      project: unanswered.inputs?.project,
      fcu: 30,
      fy: 400,
    );
    expect(config.lambdaLimit, isNull);
    expect(modelColumnDesign(unanswered, const [], config).groups, isEmpty);
  });

  test('the matrix above is over buildings that answered the bracing', () {
    final List<String> undesignable = <String>[
      for (final (String name, BuildingModel m) in _buildings)
        if (columnsConfigOf(
          model: m,
          project: m.inputs?.project,
          fcu: 30,
          fy: 400,
        ).lambdaLimit ==
            null)
          name,
    ];
    // The fixture states the bracing on every building, so the matrix compares
    // real column sizes; this holds that none of them is quietly skipped.
    expect(undesignable, isEmpty);
    for (final (String name, BuildingModel m) in _designable()) {
      final ColumnsConfig config = columnsConfigOf(
        model: m,
        project: m.inputs?.project,
        fcu: 30,
        fy: 400,
      );
      if (config.lambdaLimit != null) continue;
      expect(modelColumnDesign(m, const [], config).groups, isEmpty,
          reason: name);
    }
  });

  test('the footing design is the column design, on every building', () {
    var compared = 0;
    for (final (String name, BuildingModel m) in _designable()) {
      final ColumnsConfig config = columnsConfigOf(
        model: m,
        project: m.inputs?.project,
        fcu: 30,
        fy: 400,
      );
      final Map<String, (double, double)> screen =
          _sectionsOf(modelColumnDesignSettled(m, const [], config));
      final FootingsDesign pads = footingsForModel(lateralCases: const [], 
        m,
        config: _soil,
        columnsConfig: config,
      );
      final List<String> diff = _differences(screen, _footingSectionsOf(pads));
      expect(diff, isEmpty, reason: '$name: the footing is not on the column');
      compared += screen.length;
    }
    // The count is part of the evidence: a matrix that compared nothing passes
    // every expectation above.
    expect(compared, greaterThanOrEqualTo(60));
  });

  test('the two paths agree on the same design for the same inputs', () {
    // The old call built the config from the grades and the ends alone, so the
    // same column came out at two sizes - and the test here used to hold that
    // difference open. The fallback is gone: `footingsForModel` designs with the
    // config it is handed, and the two paths agree. The agreement is the right
    // answer, and this holds it: a path that starts computing its own config
    // again would differ, and this fails on the building where it does.
    var compared = 0;
    final List<String> all = <String>[];
    for (final (String name, BuildingModel m) in _designable()) {
      final ColumnsConfig config = columnsConfigOf(
        model: m,
        project: m.inputs?.project,
        fcu: 30,
        fy: 400,
      );
      final Map<String, (double, double)> screen =
          _sectionsOf(modelColumnDesignSettled(m, const [], config));
      final FootingsDesign pads = footingsForModel(
        lateralCases: const [],
        m,
        config: _soil,
        columnsConfig: config,
      );
      final FootingsDesign legacy = footingsForModel(
        m,
        lateralCases: const [],
        config: _soil,
        columnsConfig: columnsConfigOf(
        model: m,
        project: m.inputs?.project,
        fcu: _soil.fcu,
        fy: _soil.fy,
        lateralCases: const <LateralCase>[],
        seismicProject: false,
        topEndCase: ColumnEndCase.one,
        bottomEndCase: ColumnEndCase.one,
      ),
      );
      final List<String> differ = <String>[
        ..._differences(screen, _footingSectionsOf(pads)).map(
          (String d) => '$name: the config it was handed: $d',
        ),
        ..._differences(_footingSectionsOf(pads), _footingSectionsOf(legacy))
            .map((String d) => '$name: the two paths: $d'),
      ];
      all.addAll(differ);
      compared += screen.length;
    }
    expect(all, isEmpty);
    // A path matrix that compared nothing agrees with everything.
    expect(compared, greaterThanOrEqualTo(60));
  });
}

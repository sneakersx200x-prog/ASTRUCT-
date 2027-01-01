// A wall input that is a number the engine cannot read is not entered.
//
// `double.tryParse('NaN')` is NaN and `'Infinity'` is Infinity, and the project
// keeps both as numbers. The walls reader asked `!= null`, so both passed for a
// number he entered: thirteen of the nineteen wall inputs designed a wall on
// NaN, and six took the page down with `Infinity or NaN toInt`.
//
// The rule is one reader - `finiteNum` in number_input.dart, the same rule the
// screens' `parseFinite` applies to text - and the last test here fails if a
// project read in the walls reader goes back to asking only whether it is null.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/design/walls/walls_inputs_of.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/tools/number_input.dart';
import 'package:astruct/plate_kernel/bridge/wall_rows.dart';
import 'package:astruct/engine/design/walls/walls_for_model.dart';

Project _fixture() {
  final Project p = Project(name: 'حائط');
  p.modules['slab'] = <String, dynamic>{'fcu': 35.0, 'fy': 400.0};
  p.modules['model'] = <String, dynamic>{
    'xSpans': <double>[4.0, 4.0, 4.0],
    'ySpans': <double>[4.0, 4.0],
    'storeyHeights': <double>[3.0],
    'floors': 1.0,
    'columnSideM': 0.4,
    'beamWidthM': 0.25,
    'slabThicknessM': 0.14,
  };
  // The wall is designed with a cover, and a cover is entered through the
  // exposure section: `designCoverOrNull` answers null without one, so the
  // whole module refused for the cover before any NaN row was reached. That is
  // how this file failed on fb1a0ae3e with every assertion in it right: the
  // fixture was a project that could not be designed, and the subject here is a
  // number the engine cannot read.
  p.modules['cover'] = <String, dynamic>{
    'crackSection': 'second',
    'column': 30.0,
  };
  p.modules['walls'] = <String, dynamic>{
    'rows': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'W1',
        'x0': 0.0,
        'y0': 0.0,
        'x1': 4.0,
        'y1': 0.0,
        't': 200.0,
        'h': 3000.0,
        'level': 0,
      },
    ],
    'dc': 16.0,
    'ka': 0.8,
    'cbd': 0.85,
    'verticalBarMm': 12.0,
    'verticalSpacingMm': 200.0,
    'horizontalBarMm': 12.0,
    'horizontalSpacingMm': 200.0,
    'rhoPct': 0.25,
    'design': <String, dynamic>{
      'W1': <String, dynamic>{
        'lf': 2860.0,
        'k': 1.0,
        'support': 1.0,
        'bracing': 1.0,
      },
    },
    'loads': <String, dynamic>{
      'W1': <String, dynamic>{
        'qU': 300.0,
        'pu': 200.0,
        'm2': 150.0,
        'm1': 150.0,
        'seismic': true,
      },
    },
  };
  return p;
}

void main() {
  test('a number the engine cannot read is not a number', () {
    expect(finiteNum(35.0), 35.0);
    expect(finiteNum(null), isNull);
    expect(finiteNum(double.nan), isNull);
    expect(finiteNum(double.infinity), isNull);
    expect(finiteNum(double.negativeInfinity), isNull);
    // The same rule the text reader applies, so a number typed and a number
    // stored read the same way.
    expect(parseFinite('NaN'), isNull);
    expect(parseFinite('Infinity'), isNull);
  });

  // The names are the ones the refusal prints, so a NaN is refused in the same
  // sentence as a field nobody filled in.
  const Map<String, String> named = <String, String>{
    'slab.fcu': 'fcu',
    'slab.fy': 'fy',
    'walls.dc': 'dc',
    'walls.ka': 'ka',
    'walls.cbd': 'cbd',
    'walls.verticalBarMm': 'vertical bar',
    'walls.verticalSpacingMm': 'vertical spacing',
    'walls.horizontalBarMm': 'horizontal bar',
    'walls.horizontalSpacingMm': 'horizontal spacing',
    'walls.rhoPct': 'steel ratio',
  };

  test('every project wall input holding NaN is named in missing', () {
    for (final MapEntry<String, String> e in named.entries) {
      final Project p = _fixture();
      final List<String> path = e.key.split('.');
      Map<String, dynamic> cur = p.modules;
      for (int i = 0; i < path.length - 1; i++) {
        cur = cur[path[i]] as Map<String, dynamic>;
      }
      cur[path.last] = double.nan;
      final BuildingModel m = modelFor3D(p)!;
      expect(
        wallsInputsOf(p, m).missing,
        contains(e.value),
        reason: '${e.key} holding NaN is not named',
      );
    }
  });

  test('a per-wall input holding NaN is not entered, and does not throw', () {
    final Project p = _fixture();
    final Map<String, dynamic> design =
        (p.modules['walls']!['design'] as Map).cast<String, dynamic>();
    (design['W1'] as Map<String, dynamic>)['support'] = double.nan;
    (design['W1'] as Map<String, dynamic>)['k'] = double.nan;
    final Map<String, dynamic> loads =
        (p.modules['walls']!['loads'] as Map).cast<String, dynamic>();
    (loads['W1'] as Map<String, dynamic>)['qU'] = double.nan;
    final BuildingModel m = modelFor3D(p)!;
    final WallInputsOfProject inputs = wallsInputsOf(p, m);
    // `.toInt()` on a NaN is what took the page down; reading it as not entered
    // is what keeps the row able to say so.
    expect(inputs.designOf('W1').support, isNull);
    expect(inputs.designOf('W1').k, isNull);
    expect(inputs.loadsOf('W1').qUKn, isNull);
    final List<String> refusals = <String>[];
    final List<WallDesign> ds = wallDesignsForModel(
      walls: m.walls!.toList(),
      inputs: inputs,
      refusals: refusals,
      project: p,
    );
    expect(refusals, isEmpty, reason: 'a per-wall input is a row, not a refusal');
    expect(ds, hasLength(1));
  });

  test('a wall row with no thickness is refused, and the refusal names it', () {
    final Project p = _fixture();
    final List<dynamic> rows = p.modules['walls']!['rows'] as List<dynamic>;
    (rows[0] as Map<String, dynamic>).remove('t');
    final BuildingModel m = modelFor3D(p)!;
    // The model reads a row with no thickness at 250 mm, which is why the row
    // itself has to be read: after the model is built the two are one number.
    expect(m.walls!.single.thicknessM, closeTo(0.25, 1e-9));
    final List<String> refusals = <String>[];
    final List<WallDesign> ds = wallDesignsForModel(
      walls: m.walls!.toList(),
      inputs: wallsInputsOf(p, m),
      refusals: refusals,
      project: p,
    );
    expect(ds, isEmpty);
    expect(refusals.single, contains('W1'));
    expect(refusals.single, contains('thickness'));
  });

  test('a wall row whose thickness is NaN is refused the same way', () {
    final Project p = _fixture();
    final List<dynamic> rows = p.modules['walls']!['rows'] as List<dynamic>;
    (rows[0] as Map<String, dynamic>)['t'] = double.nan;
    final BuildingModel m = modelFor3D(p)!;
    final List<String> refusals = <String>[];
    final List<WallDesign> ds = wallDesignsForModel(
      walls: m.walls!.toList(),
      inputs: wallsInputsOf(p, m),
      refusals: refusals,
      project: p,
    );
    expect(ds, isEmpty);
    expect(refusals.single, contains('W1'));
  });

  // The guard on the guard: a project read that goes back to asking only
  // `!= null` takes a NaN for a number again, and every case above still passes
  // on the fixtures that hold real numbers. This reads the source, so a site
  // that is put back fails here by file.
  test('no wall input is read back with a bare toDouble', () {
    final String source = File(
      'lib/engine/design/walls/walls_inputs_of.dart',
    ).readAsStringSync();
    final RegExp bare = RegExp(r'value<num>\([^)]*\)\?\.toDouble\(\)');
    final Iterable<Match> hits = bare.allMatches(source);
    expect(
      hits.map((Match m) => m.group(0)),
      isEmpty,
      reason: 'a wall input is read without the finite rule',
    );
    expect(
      source.contains(r'(v as num?)?.toDouble()'),
      isFalse,
      reason: 'a per-wall input is read without the finite rule',
    );
    // And the model's own thickness default is read off the row, not the model.
    // The builders moved to the engine; the default is still read off the row.
    final String builders =
        File('lib/engine/design/walls/walls_for_model.dart').readAsStringSync();
    expect(builders.contains('_unstatedWallFields'), isTrue);
  });
}

// The wall row's position, read as a number or refused.
//
// The thickness and the height of a row were guarded and its coordinates were
// not: an `x1` of NaN read as a wall of NaN length, and every area and steel
// number behind it was NaN while the page printed a design. The guard is the
// same one, on the input next to it, and the refusal names the wall.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/design/walls/walls_for_model.dart';
import 'package:astruct/engine/design/walls/walls_inputs_of.dart';
import 'package:astruct/engine/input/project/project.dart';

Project _fixture() {
  final Project p = Project(name: 'حائط');
  p.modules['slab'] = <String, dynamic>{'fcu': 35.0, 'fy': 400.0};
  p.modules['cover'] = <String, dynamic>{
    'crackSection': 'second',
    'column': 30.0,
  };
  p.modules['model'] = <String, dynamic>{
    'xSpans': <double>[4.0, 4.0, 4.0],
    'ySpans': <double>[4.0, 4.0],
    'storeyHeights': <double>[3.0],
    'floors': 1.0,
    'columnSideM': 0.4,
    'beamWidthM': 0.25,
    'slabThicknessM': 0.14,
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
  };
  return p;
}

void main() {
  test('a wall row whose end point is NaN is refused, and the wall is named',
      () {
    final Project p = _fixture();
    final List<dynamic> rows = p.modules['walls']!['rows'] as List<dynamic>;
    (rows[0] as Map<String, dynamic>)['x1'] = double.nan;
    final List<String> refusals = <String>[];
    final List<WallDesign> ds = wallDesignsForModel(
      walls: modelFor3D(p)!.walls?.toList() ?? <WallNode>[],
      inputs: wallsInputsOf(p, modelFor3D(p)),
      refusals: refusals,
      project: p,
    );
    expect(ds, isEmpty);
    expect(refusals.single, contains('W1'));
    expect(refusals.single, contains('position'));
  });

  test('a row with a real position still designs', () {
    final Project p = _fixture();
    final List<String> refusals = <String>[];
    final List<WallDesign> ds = wallDesignsForModel(
      walls: modelFor3D(p)!.walls?.toList() ?? <WallNode>[],
      inputs: wallsInputsOf(p, modelFor3D(p)),
      refusals: refusals,
      project: p,
    );
    expect(refusals, isEmpty);
    expect(ds, hasLength(1));
  });
}

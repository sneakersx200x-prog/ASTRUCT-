import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';

// The project's own word on which crossings carry a column. Before this key the
// model put a column on every crossing and no screen could say "there is none
// here": a column could not be drawn, and one that was taken out came back the
// moment the model was rebuilt.
void main() {
  Project project({List<Map<String, dynamic>>? columns}) => Project(
    name: 'grid',
    modules: <String, Map<String, dynamic>>{
      'model': <String, dynamic>{
        'xSpans': <double>[5, 5, 5],
        'ySpans': <double>[6, 6],
        'floors': 3,
        'storeyHeights': <double>[3.1, 3.1, 3.1],
        'columnSideM': 0.4,
        'beamWidthM': 0.25,
        'slabThicknessM': 0.16,
        if (columns != null) 'columns': columns,
      },
      'loads': <String, dynamic>{
        'gConc': 24.0,
        'finishes': 1.5,
        'plaster': 0.5,
        'partitions': 1.0,
        'extra': 0.5,
        'roofFinishes': 1.5,
        'live': 2.0,
        'roofLive': 1.0,
      },
      'slab': <String, dynamic>{'fcu': 30, 'fy': 420},
    },
  );

  test('a project with no key is written the whole grid when it is opened', () {
    final Project p = project();
    final AppState app = AppState(isAr: true, webFonts: false);
    addTearDown(app.dispose);
    app.openProject(p);

    final Object? raw = p.modules['model']?['columns'];
    expect(raw, isA<List<dynamic>>(),
        reason: 'the old project was not migrated: an absent key would read as '
            'an empty plan on the next build');
    final List<dynamic> cells = raw! as List<dynamic>;
    // 4 X lines x 3 Y lines on this grid.
    expect(cells, hasLength(12));
    expect(app.model!.columns, hasLength(12));
  });

  test('an empty list is a plan with no columns, not a plan nobody has said '
      'anything about', () {
    final Project p = project(columns: <Map<String, dynamic>>[]);
    final AppState app = AppState(isAr: true, webFonts: false);
    addTearDown(app.dispose);
    app.openProject(p);

    expect(app.model!.columns, isEmpty,
        reason: 'the model fell back to every crossing: the absence of a '
            'column cannot be stated');
  });

  test('a crossing the project leaves out has no column, and the one beside it '
      'keeps its own cell', () {
    final Project p = project(
      columns: <Map<String, dynamic>>[
        for (int i = 0; i <= 3; i++)
          for (int j = 0; j <= 2; j++)
            if (!(i == 1 && j == 1)) <String, dynamic>{'i': i, 'j': j},
      ],
    );
    final AppState app = AppState(isAr: true, webFonts: false);
    addTearDown(app.dispose);
    app.openProject(p);

    final BuildingModel m = app.model!;
    expect(m.columns, hasLength(11));
    expect(
      m.columns.any((ColumnNode c) => c.i == 1 && c.j == 1),
      isFalse,
      reason: 'the crossing the project left out still carries a column',
    );
    // The column beside the hole carries more than a corner column: the floor
    // the missing column held has to reach a support.
    final ColumnNode neighbour = m.columns.firstWhere(
      (ColumnNode c) => c.i == 1 && c.j == 0,
    );
    final ColumnNode corner = m.columns.firstWhere(
      (ColumnNode c) => c.i == 0 && c.j == 0,
    );
    expect(neighbour.tributaryM2, greaterThan(corner.tributaryM2));
  });
}
